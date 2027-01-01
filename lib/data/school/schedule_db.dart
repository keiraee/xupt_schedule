import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'school_models.dart';

/// 课表 SQLite 本地库：解析结果落库，进 App 优先读库。
class ScheduleDb {
  ScheduleDb._();

  static final ScheduleDb instance = ScheduleDb._();

  static const _dbName = 'xupt_schedule.db';
  static const _dbVersion = 3;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    final path = p.join(await getDatabasesPath(), _dbName);
    final db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
    _db = db;
    return db;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createExamsTable(db);
    }
    if (oldVersion < 3) {
      await _createGradesTables(db);
    }
  }

  Future<void> _createGradesTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS grade_summary(
        id INTEGER PRIMARY KEY CHECK(id = 1),
        degree_credits TEXT NOT NULL DEFAULT '0.0',
        elective_credits TEXT NOT NULL DEFAULT '0.0',
        earned_credits TEXT NOT NULL DEFAULT '0.0',
        required_credits TEXT NOT NULL DEFAULT '0.0',
        weighted_avg TEXT NOT NULL DEFAULT '0.00',
        proposal_status TEXT NOT NULL DEFAULT '',
        credit_status TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS grades(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course TEXT NOT NULL,
        credits TEXT NOT NULL DEFAULT '',
        term TEXT NOT NULL DEFAULT '',
        score TEXT NOT NULL DEFAULT '',
        score_type TEXT NOT NULL DEFAULT '',
        is_degree INTEGER NOT NULL DEFAULT 0,
        needs_evaluation INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createExamsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exams(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_code TEXT NOT NULL DEFAULT '',
        course TEXT NOT NULL,
        exam_date TEXT NOT NULL,
        exam_time TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE meta(
        id INTEGER PRIMARY KEY CHECK(id = 1),
        student_id TEXT NOT NULL DEFAULT '',
        student_name TEXT NOT NULL DEFAULT '',
        term_code TEXT NOT NULL DEFAULT '',
        term_label TEXT NOT NULL DEFAULT '',
        saved_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE terms(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL,
        label TEXT NOT NULL,
        selected INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE events(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course TEXT NOT NULL,
        teacher TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        class_name TEXT NOT NULL DEFAULT '',
        weekday TEXT NOT NULL,
        weekday_index INTEGER NOT NULL,
        period TEXT NOT NULL,
        week_start INTEGER NOT NULL,
        week_end INTEGER NOT NULL,
        week_pattern TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE unscheduled(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course TEXT NOT NULL,
        time TEXT NOT NULL DEFAULT '',
        teacher TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        class_name TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE flags(
        key TEXT PRIMARY KEY,
        value INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await _createExamsTable(db);
    await _createGradesTables(db);
  }

  /// 整表替换写入课表（事务）。
  Future<void> saveSchedule(ScheduleData data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('terms');
      await txn.delete('events');
      await txn.delete('unscheduled');
      await txn.delete('exams');
      await txn.delete('meta');

      await txn.insert('meta', {
        'id': 1,
        'student_id': data.studentId,
        'student_name': data.studentName,
        'term_code': data.termCode,
        'term_label': data.termLabel,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      });

      final batch = txn.batch();
      for (final t in data.terms) {
        batch.insert('terms', {
          'code': t.code,
          'label': t.label,
          'selected': t.selected ? 1 : 0,
        });
      }
      for (final e in data.events) {
        batch.insert('events', {
          'course': e.course,
          'teacher': e.teacher,
          'location': e.location,
          'class_name': e.className,
          'weekday': e.weekday,
          'weekday_index': e.weekdayIndex,
          'period': e.period,
          'week_start': e.weekStart,
          'week_end': e.weekEnd,
          'week_pattern': e.weekPattern,
        });
      }
      for (final u in data.unscheduled) {
        batch.insert('unscheduled', {
          'course': u.course,
          'time': u.time,
          'teacher': u.teacher,
          'location': u.location,
          'class_name': u.className,
        });
      }
      for (final e in data.exams) {
        batch.insert('exams', {
          'course_code': e.courseCode,
          'course': e.course,
          'exam_date': e.date,
          'exam_time': e.time,
          'location': e.location,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  /// 读取最近一次同步时间戳（毫秒）。
  Future<DateTime?> loadSavedAt() async {
    final db = await database;
    final rows = await db.query('meta', columns: ['saved_at'], limit: 1);
    if (rows.isEmpty) return null;
    final ms = rows.first['saved_at'] as int? ?? 0;
    if (ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<ScheduleData?> loadSchedule() async {
    final db = await database;
    final metaRows = await db.query('meta', limit: 1);
    if (metaRows.isEmpty) return null;
    final meta = metaRows.first;

    final termRows = await db.query('terms', orderBy: 'id ASC');
    final eventRows = await db.query('events', orderBy: 'id ASC');
    final unscheduledRows = await db.query('unscheduled', orderBy: 'id ASC');
    final examRows = await db.query('exams', orderBy: 'id ASC');

    return ScheduleData(
      studentId: meta['student_id'] as String? ?? '',
      studentName: meta['student_name'] as String? ?? '',
      termCode: meta['term_code'] as String? ?? '',
      termLabel: meta['term_label'] as String? ?? '',
      terms: termRows
          .map(
            (r) => TermOption(
              code: r['code'] as String? ?? '',
              label: r['label'] as String? ?? '',
              selected: (r['selected'] as int? ?? 0) == 1,
            ),
          )
          .toList(),
      events: eventRows
          .map(
            (r) => ScheduleEvent(
              course: r['course'] as String? ?? '',
              teacher: r['teacher'] as String? ?? '',
              location: r['location'] as String? ?? '',
              className: r['class_name'] as String? ?? '',
              weekday: r['weekday'] as String? ?? '',
              weekdayIndex: r['weekday_index'] as int? ?? 0,
              period: r['period'] as String? ?? '',
              weekStart: r['week_start'] as int? ?? 0,
              weekEnd: r['week_end'] as int? ?? 0,
              weekPattern: r['week_pattern'] as String? ?? '',
            ),
          )
          .toList(),
      unscheduled: unscheduledRows
          .map(
            (r) => UnscheduledItem(
              course: r['course'] as String? ?? '',
              time: r['time'] as String? ?? '',
              teacher: r['teacher'] as String? ?? '',
              location: r['location'] as String? ?? '',
              className: r['class_name'] as String? ?? '',
            ),
          )
          .toList(),
      exams: examRows
          .map(
            (r) => ExamItem(
              courseCode: r['course_code'] as String? ?? '',
              course: r['course'] as String? ?? '',
              date: r['exam_date'] as String? ?? '',
              time: r['exam_time'] as String? ?? '',
              location: r['location'] as String? ?? '',
            ),
          )
          .toList(),
    );
  }

  Future<void> clearSchedule() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('terms');
      await txn.delete('events');
      await txn.delete('unscheduled');
      await txn.delete('exams');
      await txn.delete('grades');
      await txn.delete('grade_summary');
      await txn.delete('meta');
    });
  }

  Future<void> saveGrades(GradeData data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('grades');
      await txn.delete('grade_summary');
      await txn.insert('grade_summary', {
        'id': 1,
        'degree_credits': data.summary.degreeCredits,
        'elective_credits': data.summary.electiveCredits,
        'earned_credits': data.summary.earnedCredits,
        'required_credits': data.summary.requiredCredits,
        'weighted_avg': data.summary.weightedAvg,
        'proposal_status': data.summary.proposalStatus,
        'credit_status': data.summary.creditStatus,
      });
      final batch = txn.batch();
      for (final g in data.items) {
        batch.insert('grades', {
          'course': g.course,
          'credits': g.credits,
          'term': g.term,
          'score': g.score,
          'score_type': g.scoreType,
          'is_degree': g.isDegree ? 1 : 0,
          'needs_evaluation': g.needsEvaluation ? 1 : 0,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  Future<GradeData?> loadGrades() async {
    final db = await database;
    final summaryRows = await db.query('grade_summary', limit: 1);
    if (summaryRows.isEmpty) return null;
    final s = summaryRows.first;
    final gradeRows = await db.query('grades', orderBy: 'id ASC');
    return GradeData(
      summary: GradeSummary(
        degreeCredits: s['degree_credits'] as String? ?? '0.0',
        electiveCredits: s['elective_credits'] as String? ?? '0.0',
        earnedCredits: s['earned_credits'] as String? ?? '0.0',
        requiredCredits: s['required_credits'] as String? ?? '0.0',
        weightedAvg: s['weighted_avg'] as String? ?? '0.00',
        proposalStatus: s['proposal_status'] as String? ?? '',
        creditStatus: s['credit_status'] as String? ?? '',
      ),
      items: gradeRows
          .map(
            (r) => GradeItem(
              course: r['course'] as String? ?? '',
              credits: r['credits'] as String? ?? '',
              term: r['term'] as String? ?? '',
              score: r['score'] as String? ?? '',
              scoreType: r['score_type'] as String? ?? '',
              isDegree: (r['is_degree'] as int? ?? 0) == 1,
              needsEvaluation: (r['needs_evaluation'] as int? ?? 0) == 1,
            ),
          )
          .toList(),
    );
  }

  Future<void> markForceRefresh() async {
    final db = await database;
    await db.insert(
      'flags',
      {'key': 'force_refresh', 'value': 1},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<bool> consumeForceRefresh() async {
    final db = await database;
    final rows = await db.query(
      'flags',
      where: 'key = ?',
      whereArgs: ['force_refresh'],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    await db.delete('flags', where: 'key = ?', whereArgs: ['force_refresh']);
    return (rows.first['value'] as int? ?? 0) != 0;
  }
}
