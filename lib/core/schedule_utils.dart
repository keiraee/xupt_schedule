import '../core/constants.dart';

class PeriodRange {
  const PeriodRange({
    required this.start,
    required this.end,
    required this.rowspan,
    required this.startKey,
    required this.endKey,
  });

  final int start;
  final int end;
  final int rowspan;
  final String startKey;
  final String endKey;
}

DateTime startOfDay(DateTime value) {
  return DateTime(value.year, value.month, value.day, 12);
}

DateTime startOfWeek(DateTime value) {
  final date = startOfDay(value);
  return date.subtract(Duration(days: (date.weekday - 1)));
}

bool sameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime addDays(DateTime value, int days) {
  return startOfDay(value).add(Duration(days: days));
}

String formatShortDate(DateTime date) {
  return '${date.month}月${date.day}日';
}

String normalizeTermLabel(String? label) {
  var text = (label ?? '').replaceAll(RegExp(r'\s'), '');
  text = text.replaceAll('(', '（').replaceAll(')', '）');
  return text;
}

DateTime? defaultTermStart(String? termLabel) {
  final normalized = normalizeTermLabel(termLabel);
  if (normalized.isEmpty) return null;
  final known = AppConstants.knownTermStarts[normalized];
  if (known != null) {
    final parts = known.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      12,
    );
  }

  final match = RegExp(r'(\d{4})-(\d{4}).*（([一二])）').firstMatch(normalized);
  if (match == null) return null;

  if (match.group(3) == '一') {
    final anchor = DateTime(int.parse(match.group(1)!), 9, 1, 12);
    return anchor.subtract(Duration(days: (anchor.weekday - 1)));
  }

  final anchor = DateTime(int.parse(match.group(2)!), 3, 1, 12);
  final offset = (DateTime.monday + 7 - anchor.weekday) % 7;
  return addDays(anchor, offset);
}

int? academicWeek(DateTime date, DateTime? termStart) {
  if (termStart == null) return null;
  final diff = startOfDay(date).difference(startOfDay(termStart)).inDays;
  return (diff ~/ 7) + 1;
}

String periodLabel(String key) {
  if (key.startsWith('中午')) {
    return '中午第${key.substring(2)}节';
  }
  return '第$key节';
}

PeriodRange periodRange(String period) {
  final parts = period
      .split(RegExp(r'[-–—~、,，]'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  final startKey = parts.isNotEmpty ? parts.first : '1';
  final endKey = parts.isNotEmpty ? parts.last : startKey;
  var start = AppConstants.periods.indexOf(startKey);
  var end = AppConstants.periods.indexOf(endKey);
  if (start < 0) start = 0;
  if (end < 0) end = start;
  if (end < start) end = start;
  return PeriodRange(
    start: start,
    end: end,
    rowspan: end - start + 1,
    startKey: startKey,
    endKey: endKey,
  );
}

String weekRule({
  required int weekStart,
  required int weekEnd,
  required String weekPattern,
}) {
  final range = weekStart == weekEnd ? '$weekStart' : '$weekStart–$weekEnd';
  return '第 $range 周 · $weekPattern';
}

String periodTimeRange({
  required String period,
  required Map<String, String> periodTimes,
}) {
  final range = periodRange(period);
  final times = periodTimes.isNotEmpty ? periodTimes : AppConstants.defaultTimes;
  final first = times[range.startKey] ?? AppConstants.defaultTimes[range.startKey] ?? '';
  final last = times[range.endKey] ?? AppConstants.defaultTimes[range.endKey] ?? first;
  final start = first.split('-').first;
  final end = last.split('-').last;
  final label = range.start == range.end
      ? periodLabel(range.startKey)
      : '${periodLabel(range.startKey)}–${periodLabel(range.endKey)}';
  return '$label · $start–$end';
}

int? _parseMinutes(String hhmm) {
  final match = RegExp(r'(\d{1,2})[:：](\d{2})').firstMatch(hhmm.trim());
  if (match == null) return null;
  return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
}

/// 将考试时间（如 "10:30-12:30"、"15:00-17:00"）映射到课表节次范围。
PeriodRange periodRangeForClockTime(String time) {
  final parts = time
      .split(RegExp(r'[-–—~]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  final examStart = parts.isNotEmpty ? _parseMinutes(parts.first) : null;
  final examEnd = parts.length > 1
      ? _parseMinutes(parts.last)
      : (examStart != null ? examStart + 120 : null);
  if (examStart == null || examEnd == null || examEnd <= examStart) {
    return PeriodRange(
      start: 0,
      end: 1,
      rowspan: 2,
      startKey: AppConstants.periods[0],
      endKey: AppConstants.periods[1],
    );
  }

  int? first;
  int? last;
  for (var i = 0; i < AppConstants.periods.length; i++) {
    final key = AppConstants.periods[i];
    final slot = AppConstants.defaultTimes[key] ?? '';
    final slotParts = slot.split('-');
    if (slotParts.length != 2) continue;
    final slotStart = _parseMinutes(slotParts[0]);
    final slotEnd = _parseMinutes(slotParts[1]);
    if (slotStart == null || slotEnd == null) continue;
    if (slotEnd > examStart && slotStart < examEnd) {
      first ??= i;
      last = i;
    }
  }

  if (first == null || last == null) {
    // 若落在两节间隙或表外，找最接近的节次
    var closest = 0;
    var bestDiff = 1 << 30;
    for (var i = 0; i < AppConstants.periods.length; i++) {
      final slot = AppConstants.defaultTimes[AppConstants.periods[i]] ?? '';
      final slotStart = _parseMinutes(slot.split('-').first);
      if (slotStart == null) continue;
      final diff = (slotStart - examStart).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        closest = i;
      }
    }
    first = closest;
    last = (closest + 1).clamp(0, AppConstants.periods.length - 1);
  }

  return PeriodRange(
    start: first,
    end: last,
    rowspan: last - first + 1,
    startKey: AppConstants.periods[first],
    endKey: AppConstants.periods[last],
  );
}

/// 解析「HH:mm-HH:mm」为一天中的分钟区间（start, end）。
({int start, int end})? parseClockRange(String time) {
  final parts = time
      .split(RegExp(r'[-–—~]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.length < 2) return null;
  final start = _parseMinutes(parts.first);
  final end = _parseMinutes(parts.last);
  if (start == null || end == null || end <= start) return null;
  return (start: start, end: end);
}

/// 解析课程节次对应的钟点分钟区间（start, end）。
({int start, int end})? periodClockRange(String period) {
  final range = periodRange(period);
  final firstSlot = AppConstants.defaultTimes[range.startKey] ?? '';
  final lastSlot = AppConstants.defaultTimes[range.endKey] ?? '';
  final start = _parseMinutes(firstSlot.split('-').first);
  final end = _parseMinutes(lastSlot.split('-').last);
  if (start == null || end == null || end <= start) return null;
  return (start: start, end: end);
}

/// 根据当前时间返回课表节次索引（0..12），支持节内线性插值与课间位置。
/// 返回 null 表示当前时间不在 08:00–21:40 课表范围内。
double? currentPeriodPosition(DateTime now) {
  final mins = now.hour * 60 + now.minute;
  int? firstStart;
  int? lastEnd;
  for (var i = 0; i < AppConstants.periods.length; i++) {
    final slot = AppConstants.defaultTimes[AppConstants.periods[i]] ?? '';
    final range = parseClockRange(slot);
    if (range == null) continue;
    firstStart ??= range.start;
    lastEnd = range.end;
    if (mins < range.start) {
      return i == 0 ? null : i.toDouble();
    }
    if (mins <= range.end) {
      final frac = (mins - range.start) / (range.end - range.start);
      return i + frac;
    }
  }
  if (firstStart != null && lastEnd != null && mins > lastEnd) return null;
  return null;
}
