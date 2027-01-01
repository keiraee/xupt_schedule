import 'package:get/get.dart';

import '../../app/startup_dialogs.dart';
import '../../data/school/schedule_db.dart';
import '../../data/school/school_client.dart';
import '../auth/auth_controller.dart';
import '../auth/login_page.dart';

class GradesController extends GetxController {
  GradesController(this.session);

  final SchoolSession session;

  final data = Rxn<GradeData>();
  final loading = false.obs;
  final error = ''.obs;
  final sessionExpired = false.obs;
  /// 0 = 全部, 1 = 学位课, 2 = 选修课
  final filter = 0.obs;

  final _db = ScheduleDb.instance;

  @override
  void onInit() {
    super.onInit();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final cached = await _db.loadGrades();
      if (cached != null) {
        data.value = cached;
        return;
      }
    } catch (_) {}
    await refreshGrades(promptOnError: false);
  }

  List<GradeItem> get filteredItems {
    final all = data.value?.items ?? const <GradeItem>[];
    final mode = filter.value;
    final list = mode == 1
        ? all.where((e) => e.isDegree).toList()
        : mode == 2
            ? all.where((e) => !e.isDegree).toList()
            : List<GradeItem>.from(all);
    // 尽量按学期倒序排列
    list.sort((a, b) => b.term.compareTo(a.term));
    return list;
  }

  Future<void> refreshGrades({bool promptOnError = true}) async {
    if (loading.value) return;
    loading.value = true;
    error.value = '';
    sessionExpired.value = false;
    SchoolException? schoolErr;
    Object? unknownErr;
    try {
      final client = session.requireClient();
      final parsed = await client.fetchGrades(
        studentIdHint: session.studentId.value,
      );
      data.value = parsed;
      await _db.saveGrades(parsed);
      await session.persistCookies();
      return;
    } on SchoolException catch (err) {
      schoolErr = err;
      if (err.isSessionExpired) {
        sessionExpired.value = true;
        error.value = err.message;
      } else {
        error.value = data.value == null ? err.message : '';
      }
    } catch (err) {
      unknownErr = err;
      error.value = data.value == null ? '$err' : '';
    } finally {
      loading.value = false;
    }

    if (!promptOnError) return;
    if (schoolErr != null) {
      if (schoolErr.isSessionExpired) {
        await showSessionExpiredDialog(
          Get.context,
          onRelogin: goLogin,
        );
      } else {
        await showFetchFailedDialog(
          Get.context,
          message: schoolErr.message,
          onRetry: () => refreshGrades(promptOnError: true),
        );
      }
    } else if (unknownErr != null) {
      await showFetchFailedDialog(
        Get.context,
        message: '$unknownErr',
        onRetry: () => refreshGrades(promptOnError: true),
      );
    }
  }

  Future<void> goLogin() async {
    await session.invalidate();
    Get.offAllNamed(LoginPage.routeName);
  }
}
