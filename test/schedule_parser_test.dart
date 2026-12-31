import 'package:flutter_test/flutter_test.dart';
import 'package:xupt_schedule_app/core/schedule_utils.dart';
import 'package:xupt_schedule_app/data/school/schedule_parser.dart';

const _html = '''
<form action="./kbcx_xs.aspx?xh=2610321101">
  <select id="MainWork_drpxq" name="ctl00\$MainWork\$drpxq">
    <option value="55" selected="selected">2026-2027（一）</option>
  </select>
  <table id="MainWork_DataGrid1">
    <tbody>
      <tr><td>&nbsp;</td><td>节次</td><td>星期一</td><td>星期二</td><td>星期三</td><td>星期四</td><td>星期五</td><td>星期六</td><td>星期日</td></tr>
      <tr><td rowspan="5">上午</td><td>1</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr><td>2</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr>
        <td>3</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
        <td rowspan="2">课程:工程优化方法及应用（工程）<br>班级:工程优化方法及应用（工程）6<br>(雁塔B502)<br>3-18周:连续周  星期四 3-4节<br>主讲教师:常甜甜<br><br></td>
        <td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
      </tr>
      <tr><td>4</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr><td>中午1</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr>
        <td rowspan="5">下午</td><td>中午2</td>
        <td rowspan="3">课程:工程伦理（混合）<br>班级:工程伦理（混合）6<br>(雁塔B502)<br>12-12周:连续周  星期一 中午2-6节<br>主讲教师:郭瑞<br><br>课程:工程伦理（混合）<br>班级:工程伦理（混合）6<br>(雁塔B502)<br>4-4周:连续周  星期一 中午2-6节<br>主讲教师:郭瑞<br><br>课程:工程伦理（混合）<br>班级:工程伦理（混合）6<br>(雁塔B502)<br>8-8周:连续周  星期一 中午2-6节<br>主讲教师:郭瑞<br><br></td>
        <td>&nbsp;</td>
        <td rowspan="3">课程:新时代中国特色社会主义理论与实践研究<br>班级:新时代中国特色社会主义理论与实践研究10<br>(雁塔B502)<br>3-18周:双周  星期三 中午2-6节<br>主讲教师:王应春<br><br></td>
        <td rowspan="3">课程:高级计算机系统结构<br>班级:高级计算机系统结构<br>(雁塔A605)<br>3-18周:连续周  星期四 中午2-6节<br>主讲教师:翟社平<br><br></td>
        <td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
      </tr>
      <tr>
        <td>5</td><td>&nbsp;</td>
        <td rowspan="2">课程:创新创业系列讲座（案例、校企）<br>班级:创新创业系列讲座（案例、校企）2<br>(雁塔B401)<br>3-18周:双周  星期五 5-6节<br>主讲教师:屈军锁<br><br></td>
        <td>&nbsp;</td>
        <td rowspan="4">课程:AI全栈开发实验（实践、校企）<br>班级:AI全栈开发实验（实践、校企）<br>()<br>4-4周:连续周  星期日 5-8节<br>主讲教师:李培<br><br>课程:AI全栈开发实验（实践、校企）<br>班级:AI全栈开发实验（实践、校企）<br>()<br>6-12周:连续周  星期日 5-8节<br>主讲教师:李培<br><br></td>
      </tr>
      <tr><td>6</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr>
        <td>7</td>
        <td rowspan="2">课程:英语口语<br>班级:英语口语8<br>(雁塔A302)<br>3-18周:连续周  星期一 7-8节<br>主讲教师:DARIA<br><br></td>
        <td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
      </tr>
      <tr><td>8</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr>
        <td rowspan="3">晚上</td><td>9</td>
        <td rowspan="3">课程:计算机科学中的数理逻辑<br>班级:计算机科学中的数理逻辑<br>(雁塔图书馆五楼)<br>12-18周:连续周  星期一 9-11节<br>主讲教师:贾晖<br><br>课程:计算机科学中的数理逻辑<br>班级:计算机科学中的数理逻辑<br>(雁塔图书馆五楼)<br>3-4周:连续周  星期一 9-11节<br>主讲教师:陈彦萍<br><br>课程:计算机科学中的数理逻辑<br>班级:计算机科学中的数理逻辑<br>(雁塔图书馆五楼)<br>5-11周:连续周  星期一 9-11节<br>主讲教师:闫青丽<br><br></td>
        <td rowspan="3">课程:人工智能<br>班级:人工智能2<br>(雁塔A301)<br>3-18周:连续周  星期二 9-11节<br>主讲教师:李培<br><br></td>
        <td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
      </tr>
      <tr><td>10</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
      <tr><td>11</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
    </tbody>
  </table>
  <table id="MainWork_Datagrid2">
    <tbody>
      <tr><td>班级名称</td><td>课程名称</td><td>主讲教师</td><td>上课地点</td><td>上课时段</td></tr>
      <tr><td>学术活动</td><td>学术活动</td><td>&nbsp;</td><td>&nbsp;</td><td>尚未进行排课</td></tr>
    </tbody>
  </table>
</form>
''';

void main() {
  test('parses real 14-event school grid including weekend and multi-teacher blocks', () {
    final data = parseScheduleHtml(_html);
    expect(data.studentId, '2610321101');
    expect(data.termCode, '55');
    expect(data.termLabel, '2026-2027（一）');
    expect(data.events, hasLength(14));
    expect(data.unscheduled, hasLength(1));

    final summary = data.events
        .map((e) => '${e.course}|${e.weekStart}-${e.weekEnd}|${e.weekPattern}|周${e.weekday}${e.period}|${e.teacher}')
        .toList();
    expect(summary, [
      '工程伦理（混合）|4-4|连续周|周一中午2-6|郭瑞',
      '工程伦理（混合）|8-8|连续周|周一中午2-6|郭瑞',
      '工程伦理（混合）|12-12|连续周|周一中午2-6|郭瑞',
      '英语口语|3-18|连续周|周一7-8|DARIA',
      '计算机科学中的数理逻辑|3-4|连续周|周一9-11|陈彦萍',
      '计算机科学中的数理逻辑|5-11|连续周|周一9-11|闫青丽',
      '计算机科学中的数理逻辑|12-18|连续周|周一9-11|贾晖',
      '人工智能|3-18|连续周|周二9-11|李培',
      '新时代中国特色社会主义理论与实践研究|3-18|双周|周三中午2-6|王应春',
      '工程优化方法及应用（工程）|3-18|连续周|周四3-4|常甜甜',
      '高级计算机系统结构|3-18|连续周|周四中午2-6|翟社平',
      '创新创业系列讲座（案例、校企）|3-18|双周|周五5-6|屈军锁',
      'AI全栈开发实验（实践、校企）|4-4|连续周|周日5-8|李培',
      'AI全栈开发实验（实践、校企）|6-12|连续周|周日5-8|李培',
    ]);

    final ai = data.events.where((e) => e.course.startsWith('AI')).toList();
    expect(ai, hasLength(2));
    expect(ai.every((e) => e.location.isEmpty && e.weekdayIndex == 7), isTrue);

    final ethicRange = periodRange('中午2-6');
    expect(ethicRange.startKey, '中午2');
    expect(ethicRange.endKey, '6');
    expect(ethicRange.rowspan, 3);
  });

  test('supports variant week formats, full-width location, and multiple schedule lines per block', () {
    const html = '''
<form action="./kbcx_xs.aspx?xh=2610321101">
  <table id="MainWork_DataGrid1">
    <tbody>
      <tr><td>&nbsp;</td><td>节次</td><td>一</td><td>二</td><td>三</td><td>四</td><td>五</td><td>六</td><td>日</td></tr>
      <tr>
        <td rowspan="2">上午</td><td>1</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td>
        <td rowspan="2">课程:测试课<br>班级:测试班<br>（雁塔A101）<br>第5周：连续周重复 星期天 1-2节<br>7-8周:单周重复 星期六 3-4节<br>主讲教师:张老师</td>
      </tr>
      <tr><td>2</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td><td>&nbsp;</td></tr>
    </tbody>
  </table>
</form>
''';
    final data = parseScheduleHtml(html);
    expect(data.events, hasLength(2));
    final sat = data.events.firstWhere((e) => e.weekdayIndex == 6);
    expect(sat.weekStart, 7);
    expect(sat.weekEnd, 8);
    expect(sat.weekPattern, '单周');
    expect(sat.location, '雁塔A101');
    final sun = data.events.firstWhere((e) => e.weekdayIndex == 7);
    expect(sun.weekday, '日');
    expect(sun.weekStart, 5);
    expect(sun.weekEnd, 5);
    expect(sun.weekPattern, '连续周');
    expect(sun.location, '雁塔A101');
  });

  test('parses real 5-item exam table from xskskccx.aspx', () {
    const examHtml = '''
<form action="./xskskccx.aspx?xh=2610321101">
  <select name="ctl00\$MainWork\$drpXq" id="MainWork_drpXq">
    <option value="">--请选择--</option>
    <option value="55" selected="selected">2026-2027（一）</option>
    <option value="54">2025-2026（二）</option>
  </select>
  <table id="MainWork_dgData">
    <tbody>
      <tr><td>学号</td><td>课程编号</td><td>课程名称</td><td>考试日期</td><td>考试时间</td><td>考试地点</td></tr>
      <tr><td>2610321101</td><td>S25990016</td><td>工程优化方法及应用（工程）</td><td>2027-01-05</td><td>15:00-17:00</td><td>雁塔B301</td></tr>
      <tr><td>2610321101</td><td>S22030009</td><td>人工智能</td><td>2027-01-05</td><td>10:30-12:30</td><td>雁塔A602</td></tr>
      <tr><td>2610321101</td><td>S22030001</td><td>计算机科学中的数理逻辑</td><td>2027-01-06</td><td>10:30-12:30</td><td>雁塔B501</td></tr>
      <tr><td>2610321101</td><td>S22990058</td><td>新时代中国特色社会主义理论与实践研究</td><td>2027-01-06</td><td>15:00-17:00</td><td>雁塔B502</td></tr>
      <tr><td>2610321101</td><td>S22030003</td><td>高级计算机系统结构</td><td>2027-01-08</td><td>15:00-17:00</td><td>雁塔B401</td></tr>
    </tbody>
  </table>
</form>
''';
    final exams = parseExamsHtml(examHtml);
    expect(exams, hasLength(5));
    expect(exams.first.course, '人工智能');
    expect(exams.first.date, '2027-01-05');
    expect(exams.first.time, '10:30-12:30');
    expect(exams.first.location, '雁塔A602');
    expect(exams.last.course, '高级计算机系统结构');
    expect(exams.last.date, '2027-01-08');
    expect(exams.last.courseCode, 'S22030003');

    final state = extractExamWebformsState(examHtml);
    expect(state.selectedTerm?.code, '55');
    expect(state.terms, hasLength(2));
  });
}
