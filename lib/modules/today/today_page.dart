import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/constants.dart';
import '../../core/schedule_utils.dart';
import '../../data/school/school_client.dart';
import '../schedule/schedule_controller.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key, this.onGoSchedule});

  static const routeName = '/today';

  /// 点击"查看完整课表"时回调，由 ShellPage 传入切换 tab 的逻辑。
  final VoidCallback? onGoSchedule;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with WidgetsBindingObserver {
  DateTime _lastDay = startOfDay(DateTime.now());
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final today = startOfDay(DateTime.now());
      if (!sameDate(today, _lastDay) && mounted) {
        setState(() => _lastDay = today);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ScheduleController>();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F1),
      body: SafeArea(
        child: Obx(() {
          final now = DateTime.now();
          final today = startOfDay(now);
          _lastDay = today;
          final weekdayIndex = now.weekday; // 1=Mon .. 7=Sun
          final scheduleData = controller.data.value;
          final statusText = controller.status.value;
          final error = controller.isError.value;
          final week = controller.currentWeek;
          // 触发依赖
          controller.selectedDate.value;

          final events = controller.eventsForDate(today);
          final exams = controller.examsForDate(today);
          final isWeekend = weekdayIndex > 5;
          final totalItems = exams.length + events.length;
          final nowMins = now.hour * 60 + now.minute;
          final nextExam = controller.nextUpcomingExam(today);
          final tomorrow = addDays(today, 1);
          final tomorrowExams = controller.examsForDate(tomorrow);
          final tomorrowEvents = controller.eventsForDate(tomorrow);
          final hasTomorrow =
              tomorrowExams.isNotEmpty || tomorrowEvents.isNotEmpty;

          return Column(
            children: [
              // ── 顶部日期卡片 ──
              _DateHeader(
                date: now,
                weekdayIndex: weekdayIndex,
                week: week,
                courseCount: events.length,
                examCount: exams.length,
                isWeekend: isWeekend,
              ),
              // ── 课程、考前倒计时与明日预告 ──
              Expanded(
                child: scheduleData == null
                    ? _Placeholder(
                        error: error,
                        onReload: () => controller.sync(),
                      )
                    : RefreshIndicator(
                        color: AppTheme.ink,
                        onRefresh: controller.refreshSchedule,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          children: [
                            if (nextExam != null)
                              _UpcomingExamCard(
                                exam: nextExam,
                                today: today,
                                onTap: () {
                                  final dt = nextExam.dateTime;
                                  if (dt == null) return;
                                  HapticFeedback.selectionClick();
                                  controller.jumpToDate(dt);
                                  widget.onGoSchedule?.call();
                                },
                              ),
                            if (totalItems == 0)
                              _EmptyState(
                                isWeekend: isWeekend,
                                compact: nextExam != null || hasTomorrow,
                                onGoSchedule: widget.onGoSchedule,
                              )
                            else ...[
                              for (final exam in exams)
                                _TodayExamCard(
                                  exam: exam,
                                  nowMinutes: nowMins,
                                ),
                              for (var i = 0; i < events.length; i++)
                                _TodayCourseCard(
                                  event: events[i],
                                  index: i,
                                  nowMinutes: nowMins,
                                ),
                            ],
                            if (hasTomorrow) ...[
                              const SizedBox(height: 6),
                              _TomorrowPreviewCard(
                                tomorrow: tomorrow,
                                exams: tomorrowExams,
                                events: tomorrowEvents,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  controller.jumpToDate(tomorrow);
                                  widget.onGoSchedule?.call();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
              if (error && statusText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    statusText,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.danger,
                    ),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// 日期头部
// ═══════════════════════════════════════════════════════

class _DateHeader extends StatelessWidget {
  const _DateHeader({
    required this.date,
    required this.weekdayIndex,
    required this.week,
    required this.courseCount,
    required this.examCount,
    required this.isWeekend,
  });

  final DateTime date;
  final int weekdayIndex;
  final int? week;
  final int courseCount;
  final int examCount;
  final bool isWeekend;

  @override
  Widget build(BuildContext context) {
    final weekdayNames = ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekday = weekdayNames[weekdayIndex];
    final monthNames = [
      '', '一月', '二月', '三月', '四月', '五月', '六月',
      '七月', '八月', '九月', '十月', '十一月', '十二月',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.line, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // 左侧大日期
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${date.day}',
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.ink,
                  height: 1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${monthNames[date.month]} · $weekday',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
          const Spacer(),
          // 右侧信息
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (week != null && week! >= 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.ink,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '第 $week 周',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                examCount > 0 && courseCount > 0
                    ? '$examCount 场考试 · $courseCount 节课'
                    : examCount > 0
                        ? '$examCount 场考试'
                        : courseCount > 0
                            ? '$courseCount 节课'
                            : (isWeekend ? '今天是周末' : '0 节课'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: examCount > 0
                      ? const Color(0xFFD92D20)
                      : courseCount > 0
                          ? AppTheme.ink
                          : AppTheme.faint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// 课程卡片
// ═══════════════════════════════════════════════════════

String? _liveStatusLabel(
  ({int start, int end})? clockRange,
  int nowMinutes,
) {
  if (clockRange == null) return null;
  if (nowMinutes >= clockRange.start && nowMinutes <= clockRange.end) {
    return '进行中';
  }
  final diff = clockRange.start - nowMinutes;
  if (diff > 0 && diff <= 60) {
    return '$diff 分钟后';
  }
  return null;
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.label, this.isExam = false});

  final String label;
  final bool isExam;

  @override
  Widget build(BuildContext context) {
    final active = label == '进行中';
    final bg = isExam
        ? const Color(0xFFD92D20)
        : (active ? AppTheme.ink : AppTheme.soft2);
    final fg = (isExam || active) ? Colors.white : AppTheme.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
          height: 1.2,
        ),
      ),
    );
  }
}

class _UpcomingExamCard extends StatelessWidget {
  const _UpcomingExamCard({
    required this.exam,
    required this.today,
    required this.onTap,
  });

  final ExamItem exam;
  final DateTime today;
  final VoidCallback onTap;

  static const _accent = Color(0xFFD92D20);

  @override
  Widget build(BuildContext context) {
    final dt = exam.dateTime;
    final days = dt != null ? startOfDay(dt).difference(today).inDays : 0;
    final weekdayStr =
        dt != null ? '周${AppConstants.weekdays[dt.weekday - 1]}' : '';
    final dateStr = dt != null ? '${dt.month}月${dt.day}日 $weekdayStr' : exam.date;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: _accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$days',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.05,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Text(
                        '天后',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '最近考试 · 点击查看考试周',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        exam.course,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF7A271A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          dateStr,
                          if (exam.time.isNotEmpty) exam.time,
                          if (exam.location.isNotEmpty) exam.location,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF9B3D36),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: _accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TomorrowPreviewCard extends StatelessWidget {
  const _TomorrowPreviewCard({
    required this.tomorrow,
    required this.exams,
    required this.events,
    required this.onTap,
  });

  final DateTime tomorrow;
  final List<ExamItem> exams;
  final List<ScheduleEvent> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final weekday = AppConstants.weekdays[tomorrow.weekday - 1];
    final total = exams.length + events.length;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_twilight_outlined,
                      size: 15, color: AppTheme.muted),
                  const SizedBox(width: 6),
                  Text(
                    '明日预告 · 周$weekday（$total 项）',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right,
                      size: 16, color: AppTheme.faint),
                ],
              ),
              const SizedBox(height: 8),
              for (final exam in exams)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD92D20),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          '考',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          exam.course,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7A271A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        exam.time,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.muted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              for (final event in events)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          event.period.startsWith('中午')
                              ? '午${event.period.substring(2)}'
                              : '${event.period}节',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.muted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          event.course,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      if (event.location.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          event.location,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.faint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayExamCard extends StatelessWidget {
  const _TodayExamCard({required this.exam, required this.nowMinutes});

  final ExamItem exam;
  final int nowMinutes;

  static const _accent = Color(0xFFD92D20);
  static const _bg = Color(0xFFFFEAEA);

  @override
  Widget build(BuildContext context) {
    final liveLabel = _liveStatusLabel(parseClockRange(exam.time), nowMinutes);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: () => _showDetail(context),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: _accent,
                width: liveLabel == '进行中' ? 1.6 : 1.0,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 68,
                    decoration: const BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(13),
                        bottomLeft: Radius.circular(13),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: _accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            '考试',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          exam.time,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: _accent,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  exam.course,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF7A271A),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              if (liveLabel != null) ...[
                                const SizedBox(width: 8),
                                _LiveBadge(label: liveLabel, isExam: true),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (exam.location.isNotEmpty)
                            _InfoRow(
                              icon: Icons.place_outlined,
                              text: exam.location,
                            ),
                          if (exam.courseCode.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            _InfoRow(
                              icon: Icons.tag,
                              text: exam.courseCode,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final dt = exam.dateTime;
    final weekdayStr =
        dt != null ? ' · 周${AppConstants.weekdays[dt.weekday - 1]}' : '';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                exam.course,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              _DetailLine(label: '日期', value: '${exam.date}$weekdayStr'),
              if (exam.time.isNotEmpty)
                _DetailLine(label: '时间', value: exam.time),
              if (exam.location.isNotEmpty)
                _DetailLine(label: '地点', value: exam.location),
              if (exam.courseCode.isNotEmpty)
                _DetailLine(label: '编号', value: exam.courseCode),
            ],
          ),
        );
      },
    );
  }
}

class _TodayCourseCard extends StatelessWidget {
  const _TodayCourseCard({
    required this.event,
    required this.index,
    required this.nowMinutes,
  });

  final ScheduleEvent event;
  final int index;
  final int nowMinutes;

  static const _palette = <Color>[
    Color(0xFFDCEBFF),
    Color(0xFFD9F2E3),
    Color(0xFFFFE8C8),
    Color(0xFFEBD9FC),
    Color(0xFFCFF3F7),
    Color(0xFFFFD6E0),
    Color(0xFFE4F5C8),
  ];

  @override
  Widget build(BuildContext context) {
    final range = periodRange(event.period);
    final liveLabel =
        _liveStatusLabel(periodClockRange(event.period), nowMinutes);
    final isActive = liveLabel == '进行中';
    final timeLabel = periodTimeRange(
      period: event.period,
      periodTimes: AppConstants.defaultTimes,
    );
    final bg = _palette[event.course.hashCode.abs() % _palette.length];
    final periodLabel = range.start == range.end
        ? '第${AppConstants.periods[range.start]}节'
        : '${AppConstants.periods[range.start]}-${AppConstants.periods[range.end]}节';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: () => _showDetail(context),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: isActive ? AppTheme.ink : AppTheme.line,
                width: isActive ? 1.4 : 1.0,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 左侧色条 + 节次
                  Container(
                    width: 56,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        bottomLeft: Radius.circular(14),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          periodLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeLabel.split('·').last.trim(),
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppTheme.muted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  // 右侧内容
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  event.course,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              if (liveLabel != null) ...[
                                const SizedBox(width: 8),
                                _LiveBadge(label: liveLabel),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (event.location.isNotEmpty)
                            _InfoRow(
                              icon: Icons.place_outlined,
                              text: event.location,
                            ),
                          if (event.teacher.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            _InfoRow(
                              icon: Icons.person_outline,
                              text: event.teacher,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final time = periodTimeRange(
      period: event.period,
      periodTimes: AppConstants.defaultTimes,
    );
    final weeks = weekRule(
      weekStart: event.weekStart,
      weekEnd: event.weekEnd,
      weekPattern: event.weekPattern,
    );

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.course,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              _DetailLine(label: '时间', value: '周${event.weekday} · $time'),
              _DetailLine(label: '周次', value: weeks),
              if (event.location.isNotEmpty)
                _DetailLine(label: '地点', value: event.location),
              if (event.teacher.isNotEmpty)
                _DetailLine(label: '教师', value: event.teacher),
              if (event.className.isNotEmpty)
                _DetailLine(label: '班级', value: event.className),
            ],
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.faint),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.muted,
              height: 1.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// 空状态
// ═══════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.isWeekend,
    this.compact = false,
    this.onGoSchedule,
  });

  final bool isWeekend;
  final bool compact;
  final VoidCallback? onGoSchedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: compact ? 28 : 64,
      ),
      margin: compact ? const EdgeInsets.only(bottom: 12) : EdgeInsets.zero,
      decoration: compact
          ? BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.line),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isWeekend ? Icons.weekend_outlined : Icons.free_breakfast_outlined,
            size: compact ? 38 : 52,
            color: AppTheme.lineStrong,
          ),
          SizedBox(height: compact ? 10 : 16),
          Text(
            isWeekend ? '今天是周末，好好休息' : '今天没有课',
            style: TextStyle(
              fontSize: compact ? 15 : 17,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isWeekend ? '可以去总课表看看本周安排' : '享受自由的一天吧',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.muted,
            ),
          ),
          if (onGoSchedule != null) ...[
            SizedBox(height: compact ? 14 : 20),
            GhostButton(
              label: '查看完整课表',
              onTap: () => onGoSchedule?.call(),
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// 加载占位
// ═══════════════════════════════════════════════════════

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.error, required this.onReload});

  final bool error;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    if (error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 40, color: AppTheme.faint),
              const SizedBox(height: 12),
              const Text(
                '课表还没加载出来',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onReload,
                child: const Text('重新加载'),
              ),
            ],
          ),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}
