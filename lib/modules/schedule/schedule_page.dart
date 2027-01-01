import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import 'schedule_controller.dart';
import 'widgets/unscheduled_list.dart';
import 'widgets/week_timetable.dart';
import 'widgets/weekend_list.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  static const routeName = '/schedule';

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ScheduleController>();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F1),
      body: SafeArea(
        child: Obx(() {
          final scheduleData = controller.data.value;
          final error = controller.isError.value;
          final statusText = controller.status.value;
          final week = controller.week;
          final weekHeading = controller.weekHeading;
          final weekRange = controller.weekRangeLabel;
          final weekOptions = controller.weekOptions;
          final maxWeek = controller.maxWeek;
          final dayDates = controller.visibleDates;
          final showWeekend = controller.showWeekend;
          final weekendEvents = controller.weekendEvents;
          final weekendExams = controller.weekendExams;
          final weekExamCount = controller.weekExamCount;
          final loading = controller.loading.value;
          final canPrev = controller.canGoPrevWeek;
          final canNext = controller.canGoNextWeek;
          // 显式触发周/周末/数据变更监听
          controller.selectedMonday.value;
          controller.weekendPref.value;

          void prevWeek() {
            if (controller.goPrevWeek()) {
              HapticFeedback.selectionClick();
            }
          }

          void nextWeek() {
            if (controller.goNextWeek()) {
              HapticFeedback.selectionClick();
            }
          }

          void backToday() {
            HapticFeedback.selectionClick();
            controller.backToToday();
          }

          return Column(
            children: [
              // 单行紧凑周导航（去掉重复的「第 N 周」标题，省出约 46dp 垂直空间）
              Container(
                padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: AppTheme.line, width: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    _WeekNav(
                      weekHeading: weekHeading,
                      weekRangeLabel: weekRange,
                      week: week,
                      weekExamCount: weekExamCount,
                      weekOptions: weekOptions,
                      maxWeek: maxWeek,
                      loading: loading,
                      canPrev: canPrev,
                      canNext: canNext,
                      onPrev: prevWeek,
                      onNext: nextWeek,
                      onJump: (w) {
                        HapticFeedback.selectionClick();
                        controller.jumpToWeek(w);
                      },
                      onToday: backToday,
                      onRefresh: controller.refreshSchedule,
                    ),
                    if (error && statusText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            statusText,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.danger,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // 课表主体（支持左右滑动切周）
              Expanded(
                child: scheduleData == null
                    ? _BodyPlaceholder(
                        error: error,
                        onReload: () => controller.sync(),
                      )
                    : GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v > 280) {
                            prevWeek();
                          } else if (v < -280) {
                            nextWeek();
                          }
                        },
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            const vPadTop = 6.0;
                            const vPadBottom = 6.0;
                            final fitHeight =
                                constraints.maxHeight - vPadTop - vPadBottom;
                            return RefreshIndicator(
                              color: AppTheme.ink,
                              onRefresh: controller.refreshSchedule,
                              child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(
                                  showWeekend ? 6 : 10,
                                  vPadTop,
                                  showWeekend ? 6 : 10,
                                  vPadBottom,
                                ),
                                children: [
                                  WeekTimetable(
                                    dates: dayDates,
                                    eventsForDate: controller.eventsForDate,
                                    examsForDate: controller.examsForDate,
                                    fitHeight: fitHeight,
                                  ),
                                  if (!showWeekend &&
                                      (weekendEvents.isNotEmpty ||
                                          weekendExams.isNotEmpty)) ...[
                                    const SizedBox(height: 12),
                                    WeekendList(
                                      events: weekendEvents,
                                      exams: weekendExams,
                                    ),
                                  ],
                                  if (scheduleData.unscheduled.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    UnscheduledList(
                                        items: scheduleData.unscheduled),
                                  ],
                                ],
                              ),
                            );
                          },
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

// ── 周导航 ──

class _WeekNav extends StatelessWidget {
  const _WeekNav({
    required this.weekHeading,
    required this.weekRangeLabel,
    required this.week,
    required this.weekExamCount,
    required this.weekOptions,
    required this.maxWeek,
    required this.loading,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onJump,
    required this.onToday,
    required this.onRefresh,
  });

  final String weekHeading;
  final String weekRangeLabel;
  final int? week;
  final int weekExamCount;
  final List<Map<String, String>> weekOptions;
  final int maxWeek;
  final bool loading;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<int> onJump;
  final VoidCallback onToday;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final canJump = weekOptions.isNotEmpty;
    return Row(
      children: [
        IconButton(
          onPressed: canPrev ? onPrev : null,
          tooltip: '上一周',
          icon: const Icon(Icons.chevron_left, size: 22),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
        ),
        Expanded(
          child: InkWell(
            onTap: !canJump
                ? null
                : () async {
                    final current = week;
                    final next = await showPaperOptions<int>(
                      context: context,
                      title: '跳到指定周',
                      selected: current != null &&
                              current >= 1 &&
                              current <= maxWeek
                          ? current
                          : null,
                      options: [
                        for (final option in weekOptions)
                          PaperOption(
                            value: int.parse(option['value']!),
                            label: option['label']!,
                          ),
                      ],
                    );
                    if (next != null) onJump(next);
                  },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          weekHeading,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                            height: 1.15,
                          ),
                        ),
                      ),
                      if (canJump)
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppTheme.muted,
                        ),
                      if (weekExamCount > 0) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5.5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD92D20),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            weekExamCount > 1 ? '考 $weekExamCount' : '考',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    weekRangeLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.muted,
                      fontFeatures: [FontFeature.tabularFigures()],
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: canNext ? onNext : null,
          tooltip: '下一周',
          icon: const Icon(Icons.chevron_right, size: 22),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
        ),
        const SizedBox(width: 4),
        GhostButton(label: '今天', onTap: onToday),
        const SizedBox(width: 6),
        _RefreshButton(loading: loading, onTap: onRefresh),
      ],
    );
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(999),
        child: Tooltip(
          message: '刷新课表',
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.lineStrong),
            ),
            child: loading
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.ink,
                    ),
                  )
                : const Icon(
                    Icons.refresh,
                    size: 18,
                    color: AppTheme.ink,
                  ),
          ),
        ),
      ),
    );
  }
}

// ── 加载占位 ──

class _BodyPlaceholder extends StatelessWidget {
  const _BodyPlaceholder({required this.error, required this.onReload});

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
