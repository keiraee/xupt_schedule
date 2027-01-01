import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;

import 'school_models.dart';

final _scheduleRe = RegExp(
  r'第?(\d+)(?:-(\d+))?周\s*[:：]\s*(连续周|单周|双周)(?:重复)?\s+星期([一二三四五六日天])\s+(.+?)节',
);

const _weekdays = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '日': 7};

class _Cell {
  _Cell(this.text, this.rowspan, this.colspan);

  String text;
  int rowspan;
  int colspan;
}

class _TableParser {
  List<List<_Cell>> grid1 = [];
  List<List<_Cell>> grid2 = [];
  List<TermOption> terms = [];
  Map<String, String> hidden = {};
  String formAction = '';
  String termSelectName = '';
}

_TableParser _readPage(String html) {
  final doc = html_parser.parse(html);
  final result = _TableParser();

  final form = doc.querySelector('form');
  if (form != null) {
    result.formAction = form.attributes['action'] ?? '';
  }
  for (final input in doc.querySelectorAll('input[type=hidden]')) {
    final name = input.attributes['name'];
    if (name != null && name.isNotEmpty) {
      result.hidden[name] = input.attributes['value'] ?? '';
    }
  }

  final termSelect = doc.querySelector('#MainWork_drpxq');
  if (termSelect != null) {
    result.termSelectName = termSelect.attributes['name'] ?? '';
    for (final option in termSelect.querySelectorAll('option')) {
      result.terms.add(TermOption(
        code: option.attributes['value'] ?? '',
        label: option.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
        selected: option.attributes.containsKey('selected'),
      ));
    }
  }

  result.grid1 = _readTable(doc.getElementById('MainWork_DataGrid1'));
  result.grid2 = _readTable(doc.getElementById('MainWork_Datagrid2'));
  return result;
}

List<List<_Cell>> _readTable(dom.Element? table) {
  if (table == null) return [];
  final rows = <List<_Cell>>[];

  Iterable<dom.Element> rowNodes() {
    final tbody = table.children.cast<dom.Element?>().firstWhere(
          (el) => (el?.localName ?? '').toLowerCase() == 'tbody',
          orElse: () => null,
        );
    if (tbody != null) {
      return tbody.children.where((el) => (el.localName ?? '').toLowerCase() == 'tr');
    }
    return table.children.where((el) => (el.localName ?? '').toLowerCase() == 'tr');
  }

  for (final tr in rowNodes()) {
    final cells = <_Cell>[];
    for (final cell in tr.children) {
      final tag = cell.localName?.toLowerCase() ?? '';
      if (tag != 'td' && tag != 'th') continue;
      cells.add(_Cell(
        _cellText(cell),
        int.tryParse(cell.attributes['rowspan'] ?? '1') ?? 1,
        int.tryParse(cell.attributes['colspan'] ?? '1') ?? 1,
      ));
    }
    if (cells.isNotEmpty) rows.add(cells);
  }
  return rows;
}

String _cellText(dom.Element cell) {
  final buffer = StringBuffer();
  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.text);
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName?.toLowerCase() ?? '';
    if (tag == 'br') {
      buffer.write('\n');
      return;
    }
    for (final child in node.nodes) {
      walk(child);
    }
  }

  walk(cell);
  return buffer.toString().replaceAll('\xa0', ' ').trim();
}

List<List<(int, _Cell)>> _positionRows(List<List<_Cell>> rows) {
  final positioned = <List<(int, _Cell)>>[];
  final occupiedUntil = <int, int>{};
  for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
    var column = 0;
    final current = <(int, _Cell)>[];
    for (final cell in rows[rowIndex]) {
      while ((occupiedUntil[column] ?? 0) > rowIndex) {
        column += 1;
      }
      current.add((column, cell));
      if (cell.rowspan > 1) {
        for (var offset = 0; offset < cell.colspan; offset++) {
          occupiedUntil[column + offset] = rowIndex + cell.rowspan;
        }
      }
      column += cell.colspan;
    }
    positioned.add(current);
  }
  return positioned;
}

String _lookup(List<String> block, String prefix) {
  for (final line in block) {
    if (line.startsWith(prefix)) {
      return line.substring(prefix.length).trim();
    }
  }
  return '';
}

List<ScheduleEvent> _courseEvents(String text, int column) {
  final lines = text
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
  final starts = <int>[
    for (var i = 0; i < lines.length; i++)
      if (lines[i].startsWith('课程:')) i
  ];
  final events = <ScheduleEvent>[];
  for (var i = 0; i < starts.length; i++) {
    final start = starts[i];
    final end = i + 1 < starts.length ? starts[i + 1] : lines.length;
    final block = lines.sublist(start, end);
    final scheduleMatches = block
        .map((line) => _scheduleRe.firstMatch(line))
        .whereType<RegExpMatch>()
        .toList();
    if (scheduleMatches.isEmpty) continue;
    var location = '';
    for (final line in block) {
      final isHalf = line.startsWith('(') && line.endsWith(')');
      final isFull = line.startsWith('（') && line.endsWith('）');
      if ((isHalf || isFull) && line.length > 2) {
        location = line.substring(1, line.length - 1).trim();
        break;
      }
    }
    final course = _lookup(block, '课程:');
    final className = _lookup(block, '班级:');
    final teacher = _lookup(block, '主讲教师:');
    for (final match in scheduleMatches) {
      final rawWeekday = match.group(4)!;
      final weekday = rawWeekday == '天' ? '日' : rawWeekday;
      final weekStart = int.parse(match.group(1)!);
      final weekEnd = int.parse(match.group(2) ?? match.group(1)!);
      events.add(ScheduleEvent(
        course: course,
        className: className,
        location: location,
        teacher: teacher,
        weekday: weekday,
        weekdayIndex: _weekdays[weekday] ?? 0,
        period: (match.group(5) ?? '').trim(),
        weekStart: weekStart,
        weekEnd: weekEnd,
        weekPattern: match.group(3)!,
      ));
    }
  }
  return events;
}

int _periodOrder(String period) {
  final first = period.split('-').first.trim();
  if (first == '中午1') return 5;
  if (first == '中午2') return 6;
  final n = int.tryParse(first);
  if (n == null) return 99;
  return n <= 4 ? n : n + 2;
}

ScheduleData parseScheduleHtml(String html) {
  final page = _readPage(html);
  if (page.grid1.isEmpty) {
    throw SchoolException('没有找到课表表格；页面可能是登录页，或登录会话已经失效。',
        code: 'session_expired');
  }

  final events = <ScheduleEvent>[];
  final positioned = _positionRows(page.grid1);
  for (var i = 1; i < positioned.length; i++) {
    for (final (column, cell) in positioned[i]) {
      if (column >= 2 && column <= 8 && cell.text.contains('课程:')) {
        events.addAll(_courseEvents(cell.text, column));
      }
    }
  }
  events.sort((a, b) {
    final c = a.weekdayIndex.compareTo(b.weekdayIndex);
    if (c != 0) return c;
    final p = _periodOrder(a.period).compareTo(_periodOrder(b.period));
    if (p != 0) return p;
    return a.weekStart.compareTo(b.weekStart);
  });

  final unscheduled = <UnscheduledItem>[];
  for (var i = 1; i < page.grid2.length; i++) {
    final values = page.grid2[i].map((cell) => cell.text.trim()).toList();
    if (values.every((value) => value.isEmpty)) continue;
    while (values.length < 5) {
      values.add('');
    }
    unscheduled.add(UnscheduledItem(
      className: values[0],
      course: values[1],
      teacher: values[2],
      location: values[3],
      time: values[4],
    ));
  }

  TermOption? selected;
  for (final term in page.terms) {
    if (term.selected) selected = term;
  }
  final studentMatch =
      RegExp(r'[?&]xh=(\d+)').firstMatch(page.formAction.replaceAll('&amp;', '&'));

  return ScheduleData(
    studentId: studentMatch?.group(1) ?? '',
    studentName: '',
    termCode: selected?.code ?? '',
    termLabel: selected?.label ?? '',
    terms: page.terms,
    events: events,
    unscheduled: unscheduled,
  );
}

WebformsState extractWebformsState(String html) {
  final page = _readPage(html);
  return WebformsState(
    hidden: page.hidden,
    terms: page.terms,
    termSelectName: page.termSelectName,
  );
}

WebformsState extractExamWebformsState(String html) {
  final doc = html_parser.parse(html);
  final hidden = <String, String>{};
  for (final input in doc.querySelectorAll('input[type=hidden]')) {
    final name = input.attributes['name'];
    if (name != null && name.isNotEmpty) {
      hidden[name] = input.attributes['value'] ?? '';
    }
  }
  final terms = <TermOption>[];
  var selectName = '';
  final select = doc.querySelector('#MainWork_drpXq');
  if (select != null) {
    selectName = select.attributes['name'] ?? '';
    for (final option in select.querySelectorAll('option')) {
      final code = option.attributes['value'] ?? '';
      if (code.isEmpty) continue;
      terms.add(TermOption(
        code: code,
        label: option.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
        selected: option.attributes.containsKey('selected'),
      ));
    }
  }
  return WebformsState(
    hidden: hidden,
    terms: terms,
    termSelectName: selectName,
  );
}

List<ExamItem> parseExamsHtml(String html) {
  final doc = html_parser.parse(html);
  final rows = _readTable(doc.getElementById('MainWork_dgData'));
  if (rows.length <= 1) return const [];

  final dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  final exams = <ExamItem>[];
  for (var i = 1; i < rows.length; i++) {
    final values = rows[i]
        .map((c) => c.text.replaceAll(RegExp(r'\s+'), ' ').trim())
        .toList();
    if (values.length < 6) continue;
    final courseCode = values[1];
    final course = values[2];
    final date = values[3];
    final time = values[4];
    final location = values[5];
    if (course.isEmpty || !dateRe.hasMatch(date)) continue;
    exams.add(ExamItem(
      courseCode: courseCode,
      course: course,
      date: date,
      time: time,
      location: location,
    ));
  }

  exams.sort((a, b) {
    final d = a.date.compareTo(b.date);
    if (d != 0) return d;
    return a.time.compareTo(b.time);
  });
  return exams;
}

bool _isRedElement(dom.Element el) {
  final style = (el.attributes['style'] ?? '').toLowerCase();
  final colorAttr = (el.attributes['color'] ?? '').toLowerCase();
  if (RegExp(r'color\s*:\s*(red|#f00\b|#ff0000\b|rgb\(\s*255\s*,\s*0\s*,\s*0\s*\))')
          .hasMatch(style) ||
      colorAttr == 'red' ||
      colorAttr == '#ff0000' ||
      colorAttr == '#f00') {
    return true;
  }
  for (final child in el.children) {
    if (_isRedElement(child)) return true;
  }
  return false;
}

List<GradeItem> _readGradeTable(dom.Element? table, {required bool isDegree}) {
  if (table == null) return const [];
  final tbody = table.children.cast<dom.Element?>().firstWhere(
        (el) => (el?.localName ?? '').toLowerCase() == 'tbody',
        orElse: () => null,
      );
  final trs = (tbody ?? table)
      .children
      .where((el) => (el.localName ?? '').toLowerCase() == 'tr')
      .toList();
  if (trs.length <= 1) return const [];

  final items = <GradeItem>[];
  for (var i = 1; i < trs.length; i++) {
    final tr = trs[i];
    final cells = tr.children
        .where((el) =>
            (el.localName?.toLowerCase() == 'td') ||
            (el.localName?.toLowerCase() == 'th'))
        .toList();
    if (cells.length < 5) continue;
    final values = cells
        .map((c) => _cellText(c).replaceAll(RegExp(r'\s+'), ' ').trim())
        .toList();
    final course = values[0];
    if (course.isEmpty || course.contains('没查询到相关内容')) continue;
    final needsEval = _isRedElement(tr);
    items.add(GradeItem(
      course: course,
      credits: values[1],
      term: values[2],
      score: values[3],
      scoreType: values[4],
      isDegree: isDegree,
      needsEvaluation: needsEval,
    ));
  }
  return items;
}

String _spanText(dom.Document doc, String id, [String fallback = '']) {
  final text = doc.getElementById(id)?.text ?? '';
  final cleaned = text.replaceAll('\xa0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

GradeData parseGradesHtml(String html) {
  final doc = html_parser.parse(html);
  final degreeTable = doc.getElementById('MainWork_dgData');
  final electiveTable = doc.getElementById('MainWork_Datagrid1');
  if (degreeTable == null && electiveTable == null) {
    throw SchoolException('没有找到成绩表格；页面可能是登录页，或登录会话已经失效。',
        code: 'session_expired');
  }

  final items = <GradeItem>[
    ..._readGradeTable(degreeTable, isDegree: true),
    ..._readGradeTable(electiveTable, isDegree: false),
  ];

  final summary = GradeSummary(
    degreeCredits: _spanText(doc, 'MainWork_lblxwxf', '0.0'),
    electiveCredits: _spanText(doc, 'MainWork_lblxxxf', '0.0'),
    earnedCredits: _spanText(doc, 'MainWork_lblyxxf', '0.0'),
    requiredCredits: _spanText(doc, 'MainWork_lblyxxf1', '0.0'),
    weightedAvg: _spanText(doc, 'MainWork_lbljqcj', '0.00'),
    proposalStatus: _spanText(doc, 'MainWork_lblkt'),
    creditStatus: _spanText(doc, 'MainWork_lblzt'),
  );

  return GradeData(summary: summary, items: items);
}
