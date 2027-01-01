import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/startup_dialogs.dart';
import '../../core/constants.dart';
import '../../core/schedule_utils.dart';
import '../../data/school/schedule_db.dart';
import '../../data/school/school_client.dart';
import '../auth/auth_controller.dart';
import '../auth/login_page.dart';

class ScheduleController extends GetxController {
  ScheduleController(this.session);

  final SchoolSession session;

  final data = Rxn<ScheduleData>();
  final selectedMonday = startOfWeek(DateTime.now()).obs;
  final selectedDate = startOfDay(DateTime.now()).obs;
  final status = '正在同步课表…'.obs;
  final isError = false.obs;
  final termCode = ''.obs;
  final loading = false.obs;
  final lastSyncedAt = Rxn<DateTime>();
  /// null 表示跟随自动检测（课表含周末课则默认开启），true/false 表示用户手动设置。
  final weekendPref = RxnBool();

  final _db = ScheduleDb.instance;

  @override
  void onInit() {
    super.onInit();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      weekendPref.value = prefs.getBool(AppConstants.prefsShowWeekend);
    } catch (_) {}

    try {
      final cached = await _db.loadSchedule();
      final savedAt = await _db.loadSavedAt();
      final force = await _db.consumeForceRefresh();

      if (cached != null && !force) {
        data.value = cached;
        lastSyncedAt.value = savedAt;
        if (cached.studentId.isNotEmpty) {
          session.studentId.value = cached.studentId;
        }
        if (cached.studentName.isNotEmpty) {
          session.studentName.value = cached.studentName;
        }
        status.value = '已读本地库 · ${cached.events.length} 条课程';
        isError.value = false;
        return;
      }

      if (cached != null && force) {
        data.value = cached;
        status.value = '正在刷新课表…';
      }
    } catch (err) {
      status.value = '读本地库失败：$err';
    }
    await sync();
  }

  DateTime get monday => startOfWeek(selectedMonday.value);

  List<DateTime> get dates =>
      List.generate(7, (index) => addDays(monday, index));

  bool get hasWeekendCourses {
    final hasClass = (data.value?.events ?? const <ScheduleEvent>[])
        .any((e) => e.weekdayIndex >= 6);
    if (hasClass) return true;
    return (data.value?.exams ?? const <ExamItem>[]).any((e) {
      final dt = e.dateTime;
      return dt != null && dt.weekday >= 6;
    });
  }

  bool get showWeekend => weekendPref.value ?? hasWeekendCourses;

  int get visibleDayCount => showWeekend ? 7 : AppConstants.weekdayCount;

  List<DateTime> get visibleDates =>
      List.generate(visibleDayCount, (index) => addDays(monday, index));

  Future<void> setShowWeekend(bool value) async {
    weekendPref.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.prefsShowWeekend, value);
    } catch (_) {}
  }

  List<ScheduleEvent> get weekendEvents {
    final items = <ScheduleEvent>[];
    for (final date in dates.skip(AppConstants.weekdayCount)) {
      items.addAll(eventsForDate(date));
    }
    return items;
  }

  List<ExamItem> get weekendExams {
    final items = <ExamItem>[];
    for (final date in dates.skip(AppConstants.weekdayCount)) {
      items.addAll(examsForDate(date));
    }
    return items;
  }

  String get termLabel => data.value?.selectedTermLabel ?? '';

  String get selectedTermCode {
    if (termCode.value.isNotEmpty) return termCode.value;
    return data.value?.selectedTermCode ?? '';
  }

  DateTime? get termStart => defaultTermStart(termLabel);

  int? get week => academicWeek(monday, termStart);

  int? get currentWeek => academicWeek(startOfDay(DateTime.now()), termStart);

  bool get isCurrentWeek => sameDate(monday, startOfWeek(DateTime.now()));

  int get maxWeek {
    var max = data.value?.maxWeek ?? 20;
    final start = termStart;
    if (start != null) {
      for (final exam in data.value?.exams ?? const <ExamItem>[]) {
        final dt = exam.dateTime;
        if (dt == null) continue;
        final w = academicWeek(dt, start);
        if (w != null && w > max) max = w;
      }
    }
    return max;
  }

  String get weekHeading {
    final current = week;
    if (current != null && current >= 1) return '第 $current 周';
    return isCurrentWeek ? '本周' : '所选周';
  }

  String get weekRangeLabel {
    return '${formatShortDate(monday)} — ${formatShortDate(addDays(monday, visibleDayCount - 1))}';
  }

  bool get canGoPrevWeek {
    final w = week;
    if (w == null) return true;
    return w > 1;
  }

  bool get canGoNextWeek {
    final w = week;
    if (w == null) return true;
    return w < maxWeek;
  }

  bool goPrevWeek() {
    if (!canGoPrevWeek) return false;
    final nextMonday = addDays(monday, -7);
    selectedMonday.value = nextMonday;
    selectedDate.value = nextMonday;
    return true;
  }

  bool goNextWeek() {
    if (!canGoNextWeek) return false;
    final nextMonday = addDays(monday, 7);
    selectedMonday.value = nextMonday;
    selectedDate.value = nextMonday;
    return true;
  }

  /// 获取从指定日期起（不含当天）最近一场即将到来的考试。
  ExamItem? nextUpcomingExam(DateTime fromDay) {
    final today = startOfDay(fromDay);
    ExamItem? best;
    DateTime? bestDate;
    for (final exam in data.value?.exams ?? const <ExamItem>[]) {
      final dt = exam.dateTime;
      if (dt == null) continue;
      final examDay = startOfDay(dt);
      if (!examDay.isAfter(today)) continue;
      if (bestDate == null ||
          examDay.isBefore(bestDate) ||
          (sameDate(examDay, bestDate) &&
              exam.time.compareTo(best!.time) < 0)) {
        best = exam;
        bestDate = examDay;
      }
    }
    return best;
  }

  void jumpToDate(DateTime date) {
    final targetMonday = startOfWeek(date);
    selectedMonday.value = targetMonday;
    selectedDate.value = startOfDay(date);
  }

  void backToToday() {
    final now = startOfWeek(DateTime.now());
    selectedMonday.value = now;
    selectedDate.value = startOfDay(DateTime.now());
  }

  void jumpToWeek(int next) {
    final start = termStart;
    if (start == null) return;
    final target = addDays(start, (next - 1) * 7);
    selectedMonday.value = target;
    selectedDate.value = target;
  }

  bool eventRunsOn(ScheduleEvent event, DateTime date) {
    final currentWeek = academicWeek(date, termStart);
    if (currentWeek == null ||
        date.weekday != event.weekdayIndex ||
        currentWeek < event.weekStart ||
        currentWeek > event.weekEnd) {
      return false;
    }
    if (event.weekPattern == '单周' && currentWeek.isEven) return false;
    if (event.weekPattern == '双周' && currentWeek.isOdd) return false;
    return true;
  }

  List<ExamItem> examsForDate(DateTime date) {
    final items = data.value?.exams ?? const <ExamItem>[];
    final list = items.where((exam) {
      final dt = exam.dateTime;
      return dt != null && sameDate(dt, date);
    }).toList();
    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  int examCountForDates(List<DateTime> targetDates) {
    var count = 0;
    for (final d in targetDates) {
      count += examsForDate(d).length;
    }
    return count;
  }

  int get weekExamCount => examCountForDates(dates);

  bool get weekHasExams => weekExamCount > 0;

  List<ScheduleEvent> eventsForDate(DateTime date) {
    final items = data.value?.events ?? const <ScheduleEvent>[];
    final list = items.where((event) => eventRunsOn(event, date)).toList();
    list.sort((a, b) {
      final ra = periodRange(a.period);
      final rb = periodRange(b.period);
      return ra.start.compareTo(rb.start);
    });
    return list;
  }

  Future<bool> sync([String? nextTerm]) async {
    final term = nextTerm ?? termCode.value;
    loading.value = true;
    status.value = '正在同步课表…';
    isError.value = false;
    SchoolException? schoolErr;
    Object? unknownErr;
    try {
      final client = session.requireClient();
      final parsed = await client.fetchSchedule(
        termCode: term,
        studentIdHint: session.studentId.value,
      );
      data.value = parsed;
      if (parsed.studentId.isNotEmpty) {
        session.studentId.value = parsed.studentId;
      }
      if (parsed.studentName.isNotEmpty) {
        session.studentName.value = parsed.studentName;
      }
      await _db.saveSchedule(parsed);
      lastSyncedAt.value = DateTime.now();
      await session.persistCookies();
      status.value = '已更新 · ${parsed.events.length} 条课程安排（已写入本地库）';
      return true;
    } on SchoolException catch (err) {
      schoolErr = err;
      status.value = err.message;
      isError.value = data.value == null;
    } catch (err) {
      unknownErr = err;
      status.value = '$err';
      isError.value = data.value == null;
    } finally {
      loading.value = false;
    }

    if (schoolErr != null) {
      if (schoolErr.isSessionExpired) {
        await showSessionExpiredDialog(
          Get.context,
          onRelogin: () => _forceLogout(clearCookies: true),
        );
      } else if (data.value != null) {
        await showFetchFailedDialog(
          Get.context,
          message: schoolErr.message,
          onRetry: () => sync(nextTerm),
        );
      }
      return false;
    }

    if (unknownErr != null && data.value != null) {
      await showFetchFailedDialog(
        Get.context,
        message: '$unknownErr',
        onRetry: () => sync(nextTerm),
      );
    }
    return false;
  }

  Future<void> refreshSchedule() async {
    if (loading.value) return;
    await sync(selectedTermCode);
  }

  Future<void> changeTerm(String code) async {
    final previous = termCode.value;
    termCode.value = code;
    final ok = await sync(code);
    if (!ok) termCode.value = previous;
  }

  Future<void> logout() async {
    await session.logout();
    await _forceLogout(clearCookies: false);
  }

  Future<void> _forceLogout({required bool clearCookies}) async {
    if (clearCookies) await session.invalidate();
    Get.offAllNamed(LoginPage.routeName);
  }

  List<Map<String, String>> get weekOptions {
    final start = termStart;
    if (start == null) return const [];
    final formatter = DateFormat('M/d');
    return List.generate(maxWeek, (index) {
      final weekNumber = index + 1;
      final rangeStart = addDays(start, index * 7);
      final rangeEnd = addDays(rangeStart, 6);
      final weekDates = List.generate(7, (i) => addDays(rangeStart, i));
      final examCount = examCountForDates(weekDates);
      final suffix = examCount > 0 ? ' · 考($examCount)' : '';
      return {
        'value': '$weekNumber',
        'label':
            '第 $weekNumber 周 · ${formatter.format(rangeStart)}—${formatter.format(rangeEnd)}$suffix',
      };
    });
  }
}
