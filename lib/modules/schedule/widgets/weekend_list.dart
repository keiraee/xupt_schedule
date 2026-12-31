import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/constants.dart';
import '../../../core/schedule_utils.dart';
import '../../../data/school/school_client.dart';

class WeekendList extends StatelessWidget {
  const WeekendList({
    super.key,
    required this.events,
    this.exams = const [],
  });

  final List<ScheduleEvent> events;
  final List<ExamItem> exams;

  @override
  Widget build(BuildContext context) {
    final total = exams.length + events.length;
    if (total == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.line)),
            ),
            child: Row(
              children: [
                const Icon(Icons.weekend_outlined,
                    size: 14, color: AppTheme.muted),
                const SizedBox(width: 7),
                Text(
                  '周末安排（$total）',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ),
          ),
          for (var i = 0; i < exams.length; i++)
            _WeekendExamTile(
              exam: exams[i],
              showTopBorder: i > 0,
            ),
          for (var i = 0; i < events.length; i++)
            _WeekendCourseTile(
              event: events[i],
              showTopBorder: exams.isNotEmpty || i > 0,
            ),
        ],
      ),
    );
  }
}

class _WeekendExamTile extends StatelessWidget {
  const _WeekendExamTile({
    required this.exam,
    required this.showTopBorder,
  });

  final ExamItem exam;
  final bool showTopBorder;

  static const _accent = Color(0xFFD92D20);

  @override
  Widget build(BuildContext context) {
    final dt = exam.dateTime;
    final weekday =
        dt != null ? '周${AppConstants.weekdays[dt.weekday - 1]}' : exam.date;

    return InkWell(
      onTap: () => _showDetail(context, weekday),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: showTopBorder
            ? const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.line)),
              )
            : null,
        child: Row(
          children: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: _accent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '考',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam.course,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: Color(0xFF7A271A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      weekday,
                      if (exam.time.isNotEmpty) exam.time,
                      if (exam.location.isNotEmpty) exam.location,
                    ].join(' · '),
                    style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppTheme.faint),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, String weekday) {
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
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _accent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '考试',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      exam.course,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _DetailLine(label: '日期', value: '${exam.date} · $weekday'),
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

class _WeekendCourseTile extends StatelessWidget {
  const _WeekendCourseTile({
    required this.event,
    required this.showTopBorder,
  });

  final ScheduleEvent event;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) {
    final time = periodTimeRange(
      period: event.period,
      periodTimes: AppConstants.defaultTimes,
    );
    final weeks = weekRule(
      weekStart: event.weekStart,
      weekEnd: event.weekEnd,
      weekPattern: event.weekPattern,
    );

    return InkWell(
      onTap: () => _showDetail(context, time, weeks),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: showTopBorder
            ? const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.line)),
              )
            : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.course,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '周${event.weekday}',
                      time,
                      if (event.location.isNotEmpty) event.location,
                      if (event.teacher.isNotEmpty) event.teacher,
                    ].join(' · '),
                    style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppTheme.faint),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, String time, String weeks) {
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
