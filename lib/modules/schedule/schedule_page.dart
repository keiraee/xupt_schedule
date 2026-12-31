import 'package:flutter/material.dart';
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
          // 触发依赖
          controller.selectedDate.value;
          controller.selectedMonday.value;
          controller.weekendPref.value;
          controller.data.value;

          return Column(
            children: [
              // 周导航 + 状态
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                      onPrev: controller.goPrevWeek,
                      onNext: controller.goNextWeek,
                      onJump: controller.jumpToWeek,
                      onToday: controller.backToToday,
                      onRefresh: controller.refreshSchedule,
                    ),
                    if (error && statusText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          statusText,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // 课表主体
              Expanded(
                child: scheduleData == null
                    ? _BodyPlaceholder(
                        error: error,
                        onReload: () => controller.sync(),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          const vPadTop = 8.0;
                          const vPadBottom = 8.0;
                          final fitHeight =
                              constraints.maxHeight - vPadTop - vPadBottom;
                          return ListView(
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
                          );
                        },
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
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<int> onJump;
  final VoidCallback onToday;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 左箭头 · 周标题 · 右箭头
        Row(
          children: [
            IconButton(
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left, size: 22),
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        weekHeading,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (weekExamCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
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
                  const SizedBox(height: 1),
                  Text(
                    weekRangeLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right, size: 22),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 4),
        // 跳周选择器 + 今天按钮
        Row(
          children: [
            Expanded(
              child: PaperSelect(
                text: () {
                  final current = week;
                  return current != null && current >= 1
                      ? '第 $current 周'
                      : '跳周';
                }(),
                enabled: weekOptions.isNotEmpty,
                onTap: weekOptions.isEmpty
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
              ),
            ),
            const SizedBox(width: 6),
            GhostButton(label: '今天', onTap: onToday),
            const SizedBox(width: 6),
            _RefreshButton(loading: loading, onTap: onRefresh),
          ],
        ),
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
