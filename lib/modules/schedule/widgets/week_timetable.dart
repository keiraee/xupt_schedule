import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/constants.dart';
import '../../../core/schedule_utils.dart';
import '../../../data/school/school_client.dart';

/// 仅在紧凑网格卡片内移除尾部课程类型标签（如「（工程）」「（案例、校企）」），
/// 保留「（上）」「（一）」「（A）」等分卷标识；详情弹窗仍显示完整名称。
String compactCourseName(String raw) {
  final cleaned = raw
      .replaceFirst(
        RegExp(
          r'[（(](?:[^）)]{2,}|混合|工程|案例|实践|校企|在线|翻转|双语|慕课|通识)[）)]\s*$',
        ),
        '',
      )
      .trim();
  return cleaned.isEmpty ? raw : cleaned;
}

/// 周课表（支持周一至周五与周一至周日两种模式；按可用高度等比例缩放以完整展示全部节次）。
class WeekTimetable extends StatelessWidget {
  const WeekTimetable({
    super.key,
    required this.dates,
    required this.eventsForDate,
    this.examsForDate,
    this.fitHeight,
  });

  final List<DateTime> dates;
  final List<ScheduleEvent> Function(DateTime date) eventsForDate;
  final List<ExamItem> Function(DateTime date)? examsForDate;
  /// 可用显示高度（传值后按 13 节课等比例压缩/拉伸，尽量一屏完整显示无需上下滑动）。
  final double? fitHeight;

  @override
  Widget build(BuildContext context) {
    final compact = dates.length > AppConstants.weekdayCount;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: RepaintBoundary(
        child: _Grid(
          dates: dates,
          eventsForDate: eventsForDate,
          examsForDate: examsForDate,
          compact: compact,
          fitHeight: fitHeight,
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.dates,
    required this.eventsForDate,
    this.examsForDate,
    required this.compact,
    this.fitHeight,
  });

  final List<DateTime> dates;
  final List<ScheduleEvent> Function(DateTime date) eventsForDate;
  final List<ExamItem> Function(DateTime date)? examsForDate;
  final bool compact;
  final double? fitHeight;

  double get headerH => compact ? 36.0 : 40.0;
  double get breakH => compact ? 16.0 : 18.0;
  double get periodW => compact ? 36.0 : 44.0;

  double get rowH {
    final h = fitHeight;
    if (h != null) {
      // 扣除外框上下 2px 描边
      final chromeH =
          headerH + AppConstants.sectionBreaks.length * breakH + 2.0;
      if (h > chromeH) {
        return ((h - chromeH) / AppConstants.periods.length).clamp(40.0, 96.0);
      }
    }
    return compact ? 58.0 : 68.0;
  }

  double get scale {
    final vScale = (rowH / 64.0).clamp(0.76, 1.10);
    final hScale = compact ? 0.90 : 1.0;
    return vScale < hScale ? vScale : hScale;
  }

  double _periodTop(int p, double rH) {
    var y = headerH;
    for (var i = 0; i <= p; i++) {
      if (AppConstants.sectionBreaks.containsKey(i)) {
        y += breakH;
      }
      if (i < p) y += rH;
    }
    return y;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final dayCount = dates.length;
    final rH = rowH;
    final s = scale;
    // 按周一次性分桶，避免在表头与 LayoutBuilder 中重复过滤排序
    final dailyEvents = List<List<ScheduleEvent>>.generate(
      dayCount,
      (d) => eventsForDate(dates[d]),
      growable: false,
    );
    final dailyExams = List<List<ExamItem>>.generate(
      dayCount,
      (d) => examsForDate?.call(dates[d]) ?? const <ExamItem>[],
      growable: false,
    );

    final rows = <Widget>[
      SizedBox(
        height: headerH,
        child: Row(
          children: [
            _PeriodHeadCell(width: periodW, scale: s),
            for (var i = 0; i < dayCount; i++)
              Expanded(
                child: _DayHead(
                  date: dates[i],
                  label: '周${AppConstants.weekdays[dates[i].weekday - 1]}',
                  isToday: sameDate(dates[i], today),
                  hasExam: dailyExams[i].isNotEmpty,
                  scale: s,
                ),
              ),
          ],
        ),
      ),
    ];

    for (var p = 0; p < AppConstants.periods.length; p++) {
      final section = AppConstants.sectionBreaks[p];
      if (section != null) {
        rows.add(
          Container(
            height: breakH,
            color: AppTheme.soft,
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.only(left: compact ? 8 : 10),
            child: Text(
              section,
              style: TextStyle(
                fontSize: 10.5 * s,
                fontWeight: FontWeight.w700,
                color: AppTheme.faint,
                letterSpacing: 1.2,
                height: 1.0,
              ),
            ),
          ),
        );
      }
      rows.add(
        _PeriodRow(
          p: p,
          dates: dates,
          today: today,
          rowH: rH,
          periodW: periodW,
          scale: s,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final dayW = (constraints.maxWidth - periodW) / dayCount;
        final inset = compact ? 1.5 : 2.0;
        final cards = <Widget>[];
        final examCards = <Widget>[];
        for (var d = 0; d < dayCount; d++) {
          final events = dailyEvents[d];
          final groups = <int, List<ScheduleEvent>>{};
          for (final event in events) {
            final start = periodRange(event.period).start;
            groups.putIfAbsent(start, () => []).add(event);
          }
          for (final started in groups.values) {
            for (var i = 0; i < started.length; i++) {
              final event = started[i];
              final range = periodRange(event.period);
              final splitW = dayW / started.length;
              final top = _periodTop(range.start, rH);
              final height = _periodTop(range.end, rH) + rH - top;
              cards.add(
                Positioned(
                  left: periodW + d * dayW + i * splitW + inset,
                  top: top + inset,
                  width: splitW - inset * 2,
                  height: height - inset * 2,
                  child: _CourseCard(
                    event: event,
                    isToday: sameDate(dates[d], today),
                    scale: s,
                    cardHeight: height - inset * 2,
                  ),
                ),
              );
            }
          }

          final exams = dailyExams[d];
          final examGroups = <int, List<ExamItem>>{};
          for (final exam in exams) {
            final start = periodRangeForClockTime(exam.time).start;
            examGroups.putIfAbsent(start, () => []).add(exam);
          }
          for (final started in examGroups.values) {
            for (var i = 0; i < started.length; i++) {
              final exam = started[i];
              final range = periodRangeForClockTime(exam.time);
              final splitW = dayW / started.length;
              final top = _periodTop(range.start, rH);
              final height = _periodTop(range.end, rH) + rH - top;
              examCards.add(
                Positioned(
                  left: periodW + d * dayW + i * splitW + inset,
                  top: top + inset,
                  width: splitW - inset * 2,
                  height: height - inset * 2,
                  child: _ExamCard(
                    exam: exam,
                    scale: s,
                    cardHeight: height - inset * 2,
                  ),
                ),
              );
            }
          }
        }

        final todayIndex = dates.indexWhere((d) => sameDate(d, today));

        return Stack(
          children: [
            Column(mainAxisSize: MainAxisSize.min, children: rows),
            ...cards,
            ...examCards,
            if (todayIndex >= 0)
              _CurrentTimeLine(
                left: periodW + todayIndex * dayW,
                width: dayW,
                rowH: rH,
                periodTop: (idx) => _periodTop(idx, rH),
              ),
          ],
        );
      },
    );
  }
}

class _PeriodHeadCell extends StatelessWidget {
  const _PeriodHeadCell({required this.width, required this.scale});

  final double width;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        border: Border(
          right: BorderSide(color: AppTheme.line),
          bottom: BorderSide(color: AppTheme.lineStrong),
        ),
      ),
      child: Text(
        '节次',
        style: TextStyle(fontSize: 10.5 * scale, color: AppTheme.muted),
      ),
    );
  }
}

class _DayHead extends StatelessWidget {
  const _DayHead({
    required this.date,
    required this.label,
    required this.isToday,
    required this.hasExam,
    required this.scale,
  });

  final DateTime date;
  final String label;
  final bool isToday;
  final bool hasExam;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday ? AppTheme.ink : Colors.white,
        border: const Border(
          right: BorderSide(color: AppTheme.line),
          bottom: BorderSide(color: AppTheme.lineStrong),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12 * scale,
                  fontWeight: FontWeight.w700,
                  color: isToday ? Colors.white : AppTheme.ink,
                  height: 1.1,
                ),
              ),
              if (hasExam) ...[
                const SizedBox(width: 2),
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD92D20),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
          Text(
            '${date.month}/${date.day}',
            style: TextStyle(
              fontSize: 9.5 * scale,
              color: isToday ? Colors.white70 : AppTheme.muted,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodRow extends StatelessWidget {
  const _PeriodRow({
    required this.p,
    required this.dates,
    required this.today,
    required this.rowH,
    required this.periodW,
    required this.scale,
  });

  final int p;
  final List<DateTime> dates;
  final DateTime today;
  final double rowH;
  final double periodW;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final period = AppConstants.periods[p];
    final time = AppConstants.defaultTimes[period] ?? '';
    final parts = time.split('-');

    return SizedBox(
      height: rowH,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: periodW,
            decoration: const BoxDecoration(
              color: AppTheme.soft,
              border: Border(
                right: BorderSide(color: AppTheme.line),
                bottom: BorderSide(color: AppTheme.line),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  period.startsWith('中午') ? '午${period.substring(2)}' : period,
                  style: TextStyle(
                    fontSize: 12 * scale,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    height: 1.1,
                  ),
                ),
                if (parts.isNotEmpty)
                  Text(
                    parts.first,
                    style: TextStyle(
                      fontSize: 8.5 * scale,
                      color: AppTheme.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1.1,
                    ),
                  ),
                if (parts.length > 1)
                  Text(
                    parts.last,
                    style: TextStyle(
                      fontSize: 8.5 * scale,
                      color: AppTheme.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1.1,
                    ),
                  ),
              ],
            ),
          ),
          for (var d = 0; d < dates.length; d++)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: sameDate(dates[d], today)
                      ? AppTheme.today
                      : Colors.white,
                  border: const Border(
                    right: BorderSide(color: AppTheme.line),
                    bottom: BorderSide(color: AppTheme.line),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.event,
    required this.isToday,
    required this.scale,
    required this.cardHeight,
  });

  final ScheduleEvent event;
  final bool isToday;
  final double scale;
  final double cardHeight;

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
    final r = periodRange(event.period);
    final bg = _palette[event.course.hashCode.abs() % _palette.length];
    final lines = r.rowspan >= 3 ? 5 : (r.rowspan >= 2 ? 3 : 2);
    final tight = cardHeight < 54;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () => _showDetail(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: isToday
                ? const Border.fromBorderSide(
                    BorderSide(color: AppTheme.ink, width: 0.8),
                  )
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 4 * scale,
              vertical: (tight ? 2 : 3.5) * scale,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  compactCourseName(event.course),
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.2 * scale,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                    height: 1.18,
                  ),
                ),
                if (event.location.isNotEmpty) ...[
                  SizedBox(height: 1.5 * scale),
                  Text(
                    event.location,
                    maxLines: tight ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10 * scale,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                      height: 1.15,
                    ),
                  ),
                ],
                if (event.teacher.isNotEmpty && !tight) ...[
                  SizedBox(height: 1.5 * scale),
                  Text(
                    event.teacher,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.8 * scale,
                      color: AppTheme.muted,
                      height: 1.15,
                    ),
                  ),
                ],
              ],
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

class _ExamCard extends StatelessWidget {
  const _ExamCard({
    required this.exam,
    required this.scale,
    required this.cardHeight,
  });

  final ExamItem exam;
  final double scale;
  final double cardHeight;

  static const _accent = Color(0xFFD92D20);
  static const _bg = Color(0xFFFFEAEA);

  @override
  Widget build(BuildContext context) {
    final tight = cardHeight < 64;
    return Material(
      color: _bg,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: () => _showDetail(context),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _accent, width: 1.0),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: 4 * scale,
            vertical: (tight ? 2 : 3.5) * scale,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 3.5 * scale,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '考',
                  style: TextStyle(
                    fontSize: 8.5 * scale,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
              ),
              SizedBox(height: 2 * scale),
              Text(
                compactCourseName(exam.course),
                maxLines: tight ? 2 : 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.6 * scale,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF7A271A),
                  height: 1.16,
                ),
              ),
              if (exam.time.isNotEmpty) ...[
                SizedBox(height: 1.5 * scale),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    exam.time,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 9.2 * scale,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1.15,
                    ),
                  ),
                ),
              ],
              if (exam.location.isNotEmpty && !tight) ...[
                SizedBox(height: 1.5 * scale),
                Text(
                  exam.location,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5 * scale,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7A271A),
                    height: 1.15,
                  ),
                ),
              ],
            ],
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

class _CurrentTimeLine extends StatefulWidget {
  const _CurrentTimeLine({
    required this.left,
    required this.width,
    required this.rowH,
    required this.periodTop,
  });

  final double left;
  final double width;
  final double rowH;
  final double Function(int index) periodTop;

  @override
  State<_CurrentTimeLine> createState() => _CurrentTimeLineState();
}

class _CurrentTimeLineState extends State<_CurrentTimeLine> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pos = currentPeriodPosition(_now);
    if (pos == null) return const SizedBox.shrink();
    final idx = pos.floor().clamp(0, AppConstants.periods.length - 1);
    final frac = (pos - idx).clamp(0.0, 1.0);
    final top = widget.periodTop(idx) + frac * widget.rowH;

    return Positioned(
      left: widget.left - 3,
      top: top - 3,
      width: widget.width + 3,
      height: 6,
      child: IgnorePointer(
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFD92D20),
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Container(
                height: 1.5,
                color: const Color(0xFFD92D20),
              ),
            ),
          ],
        ),
      ),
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
