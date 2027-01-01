class SchoolException implements Exception {
  SchoolException(this.message, {this.code = 'school_error'});

  final String message;
  final String code;

  bool get isSessionExpired => code == 'session_expired';

  @override
  String toString() => message;
}

class MfaRequiredException implements Exception {
  MfaRequiredException({
    required this.username,
    required this.methods,
    required this.message,
  });

  final String username;
  final List<AuthMethod> methods;
  final String message;

  @override
  String toString() => message;
}

class AuthMethod {
  const AuthMethod({required this.authType, required this.label});

  final String authType;
  final String label;
}

class LoginResult {
  LoginResult({required this.studentId, required this.studentName});

  final String studentId;
  final String studentName;
}

class TermOption {
  TermOption({required this.code, required this.label, this.selected = false});

  final String code;
  final String label;
  final bool selected;

  Map<String, dynamic> toJson() => {
        'code': code,
        'label': label,
        'selected': selected,
      };

  factory TermOption.fromJson(Map<String, dynamic> json) => TermOption(
        code: json['code']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        selected: json['selected'] == true,
      );
}

class ScheduleEvent {
  ScheduleEvent({
    required this.course,
    this.teacher = '',
    this.location = '',
    this.className = '',
    required this.weekday,
    required this.weekdayIndex,
    required this.period,
    required this.weekStart,
    required this.weekEnd,
    required this.weekPattern,
  });

  final String course;
  final String teacher;
  final String location;
  final String className;
  final String weekday;
  final int weekdayIndex;
  final String period;
  final int weekStart;
  final int weekEnd;
  final String weekPattern;

  Map<String, dynamic> toJson() => {
        'course': course,
        'teacher': teacher,
        'location': location,
        'class_name': className,
        'weekday': weekday,
        'weekday_index': weekdayIndex,
        'period': period,
        'week_start': weekStart,
        'week_end': weekEnd,
        'week_pattern': weekPattern,
      };

  factory ScheduleEvent.fromJson(Map<String, dynamic> json) => ScheduleEvent(
        course: json['course']?.toString() ?? '',
        teacher: json['teacher']?.toString() ?? '',
        location: json['location']?.toString() ?? '',
        className: json['class_name']?.toString() ?? '',
        weekday: json['weekday']?.toString() ?? '',
        weekdayIndex: int.tryParse('${json['weekday_index']}') ?? 0,
        period: json['period']?.toString() ?? '',
        weekStart: int.tryParse('${json['week_start']}') ?? 0,
        weekEnd: int.tryParse('${json['week_end']}') ?? 0,
        weekPattern: json['week_pattern']?.toString() ?? '',
      );
}

class UnscheduledItem {
  UnscheduledItem({
    required this.course,
    required this.time,
    this.teacher = '',
    this.location = '',
    this.className = '',
  });

  final String course;
  final String time;
  final String teacher;
  final String location;
  final String className;

  Map<String, dynamic> toJson() => {
        'course': course,
        'time': time,
        'teacher': teacher,
        'location': location,
        'class_name': className,
      };

  factory UnscheduledItem.fromJson(Map<String, dynamic> json) =>
      UnscheduledItem(
        course: json['course']?.toString() ?? '',
        time: json['time']?.toString() ?? '',
        teacher: json['teacher']?.toString() ?? '',
        location: json['location']?.toString() ?? '',
        className: json['class_name']?.toString() ?? '',
      );
}

class ExamItem {
  ExamItem({
    required this.courseCode,
    required this.course,
    required this.date,
    required this.time,
    this.location = '',
  });

  final String courseCode;
  final String course;
  final String date;
  final String time;
  final String location;

  DateTime? get dateTime {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date.trim());
    if (match == null) return null;
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      12,
    );
  }

  Map<String, dynamic> toJson() => {
        'course_code': courseCode,
        'course': course,
        'date': date,
        'time': time,
        'location': location,
      };

  factory ExamItem.fromJson(Map<String, dynamic> json) => ExamItem(
        courseCode: json['course_code']?.toString() ?? '',
        course: json['course']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
        time: json['time']?.toString() ?? '',
        location: json['location']?.toString() ?? '',
      );
}

class ScheduleData {
  ScheduleData({
    this.studentId = '',
    this.studentName = '',
    this.termCode = '',
    this.termLabel = '',
    this.terms = const [],
    this.events = const [],
    this.unscheduled = const [],
    this.exams = const [],
  });

  String studentId;
  String studentName;
  String termCode;
  String termLabel;
  List<TermOption> terms;
  List<ScheduleEvent> events;
  List<UnscheduledItem> unscheduled;
  List<ExamItem> exams;

  String get selectedTermCode {
    if (termCode.isNotEmpty) return termCode;
    for (final term in terms) {
      if (term.selected) return term.code;
    }
    return '';
  }

  String get selectedTermLabel {
    if (termLabel.isNotEmpty) return termLabel;
    final code = selectedTermCode;
    for (final term in terms) {
      if (term.code == code) return term.label;
    }
    return '';
  }

  int get maxWeek {
    var max = 20;
    for (final event in events) {
      if (event.weekEnd > max) max = event.weekEnd;
    }
    return max;
  }

  Map<String, dynamic> toJson() => {
        'student_id': studentId,
        'student_name': studentName,
        'term_code': termCode,
        'term_label': termLabel,
        'terms': terms.map((t) => t.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
        'unscheduled': unscheduled.map((u) => u.toJson()).toList(),
        'exams': exams.map((e) => e.toJson()).toList(),
      };

  factory ScheduleData.fromJson(Map<String, dynamic> json) => ScheduleData(
        studentId: json['student_id']?.toString() ?? '',
        studentName: json['student_name']?.toString() ?? '',
        termCode: json['term_code']?.toString() ?? '',
        termLabel: json['term_label']?.toString() ?? '',
        terms: ((json['terms'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => TermOption.fromJson(e.cast<String, dynamic>()))
            .toList(),
        events: ((json['events'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ScheduleEvent.fromJson(e.cast<String, dynamic>()))
            .toList(),
        unscheduled: ((json['unscheduled'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => UnscheduledItem.fromJson(e.cast<String, dynamic>()))
            .toList(),
        exams: ((json['exams'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ExamItem.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );
}

class WebformsState {
  WebformsState({
    this.hidden = const {},
    this.terms = const [],
    this.termSelectName = '',
  });

  final Map<String, String> hidden;
  final List<TermOption> terms;
  final String termSelectName;

  TermOption? get selectedTerm {
    for (final term in terms) {
      if (term.selected) return term;
    }
    return null;
  }
}

class GradeItem {
  const GradeItem({
    required this.course,
    this.credits = '',
    this.term = '',
    this.score = '',
    this.scoreType = '',
    this.isDegree = false,
    this.needsEvaluation = false,
  });

  final String course;
  final String credits;
  final String term;
  final String score;
  final String scoreType;
  final bool isDegree;
  final bool needsEvaluation;

  double? get numericScore => double.tryParse(score.trim());
  bool get isFailed {
    final v = numericScore;
    return v != null && v < 60;
  }

  Map<String, dynamic> toJson() => {
        'course': course,
        'credits': credits,
        'term': term,
        'score': score,
        'score_type': scoreType,
        'is_degree': isDegree,
        'needs_evaluation': needsEvaluation,
      };

  factory GradeItem.fromJson(Map<String, dynamic> json) => GradeItem(
        course: json['course']?.toString() ?? '',
        credits: json['credits']?.toString() ?? '',
        term: json['term']?.toString() ?? '',
        score: json['score']?.toString() ?? '',
        scoreType: json['score_type']?.toString() ?? '',
        isDegree: json['is_degree'] == true,
        needsEvaluation: json['needs_evaluation'] == true,
      );
}

class GradeSummary {
  const GradeSummary({
    this.degreeCredits = '0.0',
    this.electiveCredits = '0.0',
    this.earnedCredits = '0.0',
    this.requiredCredits = '0.0',
    this.weightedAvg = '0.00',
    this.proposalStatus = '',
    this.creditStatus = '',
  });

  final String degreeCredits;
  final String electiveCredits;
  final String earnedCredits;
  final String requiredCredits;
  final String weightedAvg;
  final String proposalStatus;
  final String creditStatus;

  double get earnedValue => double.tryParse(earnedCredits.trim()) ?? 0.0;
  double get requiredValue => double.tryParse(requiredCredits.trim()) ?? 0.0;
  double get progress {
    if (requiredValue <= 0) return 0.0;
    return (earnedValue / requiredValue).clamp(0.0, 1.0);
  }
}

class GradeData {
  const GradeData({
    this.summary = const GradeSummary(),
    this.items = const [],
  });

  final GradeSummary summary;
  final List<GradeItem> items;
}
