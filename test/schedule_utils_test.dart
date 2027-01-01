import 'package:flutter_test/flutter_test.dart';
import 'package:xupt_schedule_app/core/schedule_utils.dart';

void main() {
  test('中午2-6 spans afternoon rows without wrapping to 中午1', () {
    final range = periodRange('中午2-6');
    expect(range.startKey, '中午2');
    expect(range.endKey, '6');
    expect(range.rowspan, 3);
  });

  test('9-11 is three evening periods', () {
    final range = periodRange('9-11');
    expect(range.startKey, '9');
    expect(range.endKey, '11');
    expect(range.rowspan, 3);
  });

  test('2026 fall term starts on 2026-08-31', () {
    final start = defaultTermStart('2026-2027（一）');
    expect(start, isNotNull);
    expect(start!.year, 2026);
    expect(start.month, 8);
    expect(start.day, 31);
    expect(start.weekday, DateTime.monday);
    expect(academicWeek(DateTime(2026, 9, 13, 12), start), 2);
    expect(academicWeek(DateTime(2026, 12, 31, 12), start), 18);
  });

  test('periodRange handles non-hyphen separators', () {
    for (final raw in ['3、4', '3,4', '3，4', '3–4', '3—4', '3~4']) {
      final range = periodRange(raw);
      expect(range.startKey, '3', reason: raw);
      expect(range.endKey, '4', reason: raw);
      expect(range.rowspan, 2, reason: raw);
    }
  });

  test('periodRangeForClockTime maps exam times accurately', () {
    final morning = periodRangeForClockTime('10:30-12:30');
    expect(morning.startKey, '3');
    expect(morning.endKey, '中午1');
    expect(morning.rowspan, 3);

    final afternoon = periodRangeForClockTime('15:00-17:00');
    expect(afternoon.startKey, '5');
    expect(afternoon.endKey, '7');
    expect(afternoon.rowspan, 3);
  });

  test('parseClockRange and periodClockRange return minute bounds', () {
    expect(parseClockRange('10:30-12:30'), (start: 630, end: 750));
    expect(parseClockRange('invalid'), isNull);
    final p12 = periodClockRange('1-2');
    expect(p12, (start: 480, end: 585)); // 08:00-09:45
  });

  test('currentPeriodPosition interpolates inside and outside schedule', () {
    expect(currentPeriodPosition(DateTime(2027, 1, 2, 7, 30)), isNull);
    expect(currentPeriodPosition(DateTime(2027, 1, 2, 22, 0)), isNull);
    final midFirst = currentPeriodPosition(DateTime(2027, 1, 2, 8, 25));
    expect(midFirst, isNotNull);
    expect(midFirst!, closeTo(0.5, 0.01));
    final duringBreak = currentPeriodPosition(DateTime(2027, 1, 2, 10, 0));
    expect(duringBreak, 2.0);
  });
}
