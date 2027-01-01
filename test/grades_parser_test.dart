import 'package:flutter_test/flutter_test.dart';
import 'package:xupt_schedule_app/data/school/schedule_parser.dart';

void main() {
  test('parses real empty grade page and summary spans', () {
    const html = '''
<form action="./xskccjcx.aspx?xh=2610321101">
  <table id="MainWork_dgData">
    <tbody>
      <tr><td>课程</td><td>课程学分</td><td>选修学期</td><td>成绩</td><td>成绩属性</td></tr>
      <tr><td colspan="5">没查询到相关内容</td></tr>
    </tbody>
  </table>
  <table id="MainWork_Datagrid1">
    <tbody>
      <tr><td>课程</td><td>课程学分</td><td>选修学期</td><td>成绩</td><td>成绩属性</td></tr>
      <tr><td colspan="5">没查询到相关内容</td></tr>
    </tbody>
  </table>
  <span id="MainWork_lblxwxf">0.0</span>
  <span id="MainWork_lblxxxf">0.0</span>
  <span id="MainWork_lblyxxf">0.0</span>
  <span id="MainWork_lblyxxf1">34.50</span>
  <span id="MainWork_lbljqcj">0.00</span>
  <span id="MainWork_lblkt">未开题</span>
  <span id="MainWork_lblzt">学分未修完，还差 34.50 学分．</span>
</form>
''';
    final data = parseGradesHtml(html);
    expect(data.items, isEmpty);
    expect(data.summary.degreeCredits, '0.0');
    expect(data.summary.electiveCredits, '0.0');
    expect(data.summary.earnedCredits, '0.0');
    expect(data.summary.requiredCredits, '34.50');
    expect(data.summary.weightedAvg, '0.00');
    expect(data.summary.proposalStatus, '未开题');
    expect(data.summary.creditStatus, contains('34.50'));
    expect(data.summary.progress, 0.0);
  });

  test('parses degree/elective grades, failed score, and red evaluation row', () {
    const html = '''
<form action="./xskccjcx.aspx?xh=2610321101">
  <table id="MainWork_dgData">
    <tbody>
      <tr><td>课程</td><td>课程学分</td><td>选修学期</td><td>成绩</td><td>成绩属性</td></tr>
      <tr><td>人工智能</td><td>3.0</td><td>2026-2027（一）</td><td>92</td><td>正常</td></tr>
      <tr style="color:red;"><td>高级计算机系统结构</td><td>3.0</td><td>2026-2027（一）</td><td></td><td>正常</td></tr>
    </tbody>
  </table>
  <table id="MainWork_Datagrid1">
    <tbody>
      <tr><td>课程</td><td>课程学分</td><td>选修学期</td><td>成绩</td><td>成绩属性</td></tr>
      <tr><td>英语口语</td><td>2.0</td><td>2026-2027（一）</td><td>55</td><td>正常</td></tr>
    </tbody>
  </table>
  <span id="MainWork_lblxwxf">3.0</span>
  <span id="MainWork_lblxxxf">2.0</span>
  <span id="MainWork_lblyxxf">5.0</span>
  <span id="MainWork_lblyxxf1">34.50</span>
  <span id="MainWork_lbljqcj">92.00</span>
  <span id="MainWork_lblkt">未开题</span>
  <span id="MainWork_lblzt">学分未修完，还差 29.50 学分．</span>
</form>
''';
    final data = parseGradesHtml(html);
    expect(data.items, hasLength(3));

    final ai = data.items[0];
    expect(ai.isDegree, isTrue);
    expect(ai.needsEvaluation, isFalse);
    expect(ai.isFailed, isFalse);
    expect(ai.numericScore, 92);

    final arch = data.items[1];
    expect(arch.isDegree, isTrue);
    expect(arch.needsEvaluation, isTrue);

    final oral = data.items[2];
    expect(oral.isDegree, isFalse);
    expect(oral.isFailed, isTrue);

    expect(data.summary.weightedAvg, '92.00');
    expect(data.summary.progress, closeTo(5.0 / 34.5, 0.001));
  });
}
