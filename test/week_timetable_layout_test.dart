import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xupt_schedule_app/core/schedule_utils.dart';
import 'package:xupt_schedule_app/data/school/school_models.dart';
import 'package:xupt_schedule_app/modules/schedule/widgets/week_timetable.dart';

void main() {
  final monday = DateTime(2026, 10, 19, 12); // 第 8 周（含周日课）
  final dates7 = List.generate(7, (i) => addDays(monday, i));
  final sampleEvents = [
    ScheduleEvent(
      course: '工程伦理（混合）',
      teacher: '郭瑞',
      location: '雁塔B502',
      weekday: '一',
      weekdayIndex: 1,
      period: '中午2-6',
      weekStart: 8,
      weekEnd: 8,
      weekPattern: '连续周',
    ),
    ScheduleEvent(
      course: 'AI全栈开发实验（实践、校企）',
      teacher: '李培',
      location: '',
      weekday: '日',
      weekdayIndex: 7,
      period: '5-8',
      weekStart: 6,
      weekEnd: 12,
      weekPattern: '连续周',
    ),
    ScheduleEvent(
      course: '工程优化方法及应用（工程）',
      teacher: '常甜甜',
      location: '雁塔B502',
      weekday: '四',
      weekdayIndex: 4,
      period: '3-4',
      weekStart: 3,
      weekEnd: 18,
      weekPattern: '连续周',
    ),
    ScheduleEvent(
      course: '单节测试课',
      teacher: '张老师',
      location: '雁塔A101',
      weekday: '二',
      weekdayIndex: 2,
      period: '1',
      weekStart: 1,
      weekEnd: 20,
      weekPattern: '连续周',
    ),
  ];

  for (final size in [
    const Size(360, 640), // 小屏手机（低于下限，应安全滚动不溢出）
    const Size(390, 844), // 常规手机（一屏完整显示）
    const Size(412, 915), // 大屏手机（一屏完整显示）
    const Size(711, 1138), // SM X710 平板竖屏
  ]) {
    testWidgets('7-day WeekTimetable renders cleanly at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fitHeight = size.height - 215.0; // 模拟状态栏+周导航+底部导航+上下间距
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeekTimetable(
                dates: dates7,
                fitHeight: fitHeight,
                eventsForDate: (d) =>
                    sampleEvents.where((e) => e.weekdayIndex == d.weekday).toList(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 无 overflow / 渲染异常
      expect(tester.takeException(), isNull);

      final tableSize = tester.getSize(find.byType(WeekTimetable));
      // 验证周日课程存在（网格内精简尾部课程类型括号）
      expect(find.text('周日'), findsOneWidget);
      expect(find.text('AI全栈开发实验'), findsOneWidget);
      // 常规手机及以上应一屏完整容纳（表格高度 <= fitHeight）
      if (size.height >= 844) {
        expect(tableSize.height, lessThanOrEqualTo(fitHeight + 1.0));
      } else {
        // 小屏手机触及 40dp 最小行高保护，允许纵向滚动而不压扁
        expect(tableSize.height, greaterThan(fitHeight));
      }
    });
  }

  testWidgets('renders exam cards and day dots cleanly on exam week',
      (tester) async {
    const size = Size(390, 844);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final w19Monday = DateTime(2027, 1, 4, 12);
    final w19Dates = List.generate(7, (i) => addDays(w19Monday, i));
    final exams = [
      ExamItem(
        courseCode: 'S22030009',
        course: '人工智能',
        date: '2027-01-05',
        time: '10:30-12:30',
        location: '雁塔A602',
      ),
      ExamItem(
        courseCode: 'S25990016',
        course: '工程优化方法及应用（工程）',
        date: '2027-01-05',
        time: '15:00-17:00',
        location: '雁塔B301',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekTimetable(
            dates: w19Dates,
            fitHeight: size.height - 215.0,
            eventsForDate: (_) => const [],
            examsForDate: (d) =>
                exams.where((e) => e.dateTime != null && sameDate(e.dateTime!, d)).toList(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('考'), findsNWidgets(2));
    expect(find.text('10:30-12:30'), findsOneWidget);
    expect(find.text('15:00-17:00'), findsOneWidget);
    expect(find.text('雁塔A602'), findsOneWidget);
    expect(find.text('雁塔B301'), findsOneWidget);
  });

  test('compactCourseName trims type tags while keeping part indicators', () {
    expect(compactCourseName('工程优化方法及应用（工程）'), '工程优化方法及应用');
    expect(compactCourseName('创新创业系列讲座（案例、校企）'), '创新创业系列讲座');
    expect(compactCourseName('AI全栈开发实验（实践、校企）'), 'AI全栈开发实验');
    expect(compactCourseName('工程伦理（混合）'), '工程伦理');
    expect(compactCourseName('高等数学（上）'), '高等数学（上）');
    expect(compactCourseName('大学英语（A）'), '大学英语（A）');
  });
}
