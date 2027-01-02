import 'dart:math' as math;

import 'json_helpers.dart';

String generateId([String prefix = 'id']) {
  final rand = math.Random();
  return '${prefix}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${rand.nextInt(1000000).toRadixString(36)}';
}

class BellPeriod {
  const BellPeriod(
    this.index,
    this.startHour,
    this.startMinute,
    this.endHour,
    this.endMinute,
  );

  final int index;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;

  int startMinutes() => startHour * 60 + startMinute;
  int endMinutes() => endHour * 60 + endMinute;

  String startLabel() =>
      '${startHour.toString().padLeft(2, '0')}:${startMinute.toString().padLeft(2, '0')}';

  String endLabel() =>
      '${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}';
}

/// 哈工大校本部官方标准作息时间表（12 节，08:00–22:15；下午 13:45 上课，晚间 18:30 上课）。
List<BellPeriod> defaultBenbuGradSchedule() => const [
      BellPeriod(1, 8, 0, 8, 50),
      BellPeriod(2, 8, 55, 9, 45),
      BellPeriod(3, 10, 0, 10, 50),
      BellPeriod(4, 10, 55, 11, 45),
      BellPeriod(5, 13, 45, 14, 35),
      BellPeriod(6, 14, 40, 15, 30),
      BellPeriod(7, 15, 45, 16, 35),
      BellPeriod(8, 16, 40, 17, 30),
      BellPeriod(9, 18, 30, 19, 20),
      BellPeriod(10, 19, 25, 20, 15),
      BellPeriod(11, 20, 30, 21, 20),
      BellPeriod(12, 21, 25, 22, 15),
    ];

final List<BellPeriod> officialPeriods = defaultBenbuGradSchedule();

String startOfPeriod(int period) {
  final p = officialPeriods[(period - 1).clamp(0, officialPeriods.length - 1)];
  return p.startLabel();
}

String endOfPeriod(int period) {
  final p = officialPeriods[(period - 1).clamp(0, officialPeriods.length - 1)];
  return p.endLabel();
}

int minutesOf(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length < 2) return 0;
  return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
}

class HitCalendarInfo {
  String termCode = '';
  String startDateYmd = '';
  int totalWeeks = 18;
  bool exactOfficial = false;
  String calendarLabel = '';
}

class GradTerm {
  String yearCode = '';
  String termCode = '';
  String name = '';
  bool isCurrent = false;

  GradTerm();

  GradTerm.create(this.yearCode, this.termCode, this.name, this.isCurrent);

  String getCode() => '$yearCode$termCode';

  Map<String, dynamic> toJson() => {
        'yearCode': yearCode,
        'termCode': termCode,
        'name': name,
        'isCurrent': isCurrent,
      };

  factory GradTerm.fromJson(Map<String, dynamic> j) => GradTerm.create(
        asString(j['yearCode']),
        asString(j['termCode']),
        asString(j['name']),
        asBool(j['isCurrent']),
      );
}

class GradCourse {
  String id;
  String name;
  String teacher;
  String classroom;
  String courseProperty;

  /// 1=周一 ... 7=周日
  int dayOfWeek;

  /// 起始节次 1..12
  int beginSection;

  /// 连续节数
  int sectionCount;

  /// 上课周次列表
  List<int> weeks;
  int colorIndex;
  bool manual;

  GradCourse({
    String? id,
    this.name = '',
    this.teacher = '',
    this.classroom = '',
    this.courseProperty = '',
    this.dayOfWeek = 1,
    this.beginSection = 1,
    this.sectionCount = 2,
    List<int>? weeks,
    this.colorIndex = 0,
    this.manual = false,
  })  : id = id ?? generateId('course'),
        weeks = weeks ?? <int>[];

  int endSection() => beginSection + sectionCount - 1;

  String weeksText() {
    if (weeks.isEmpty) return '';
    final sorted = [...weeks]..sort();
    final parts = <String>[];
    var start = sorted.first;
    var prev = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] == prev + 1) {
        prev = sorted[i];
      } else {
        parts.add(start == prev ? '$start' : '$start-$prev');
        start = sorted[i];
        prev = sorted[i];
      }
    }
    parts.add(start == prev ? '$start' : '$start-$prev');
    return '${parts.join(',')}周';
  }

  GradCourse copyWith({
    String? id,
    String? name,
    String? teacher,
    String? classroom,
    String? courseProperty,
    int? dayOfWeek,
    int? beginSection,
    int? sectionCount,
    List<int>? weeks,
    int? colorIndex,
    bool? manual,
  }) {
    return GradCourse(
      id: id ?? this.id,
      name: name ?? this.name,
      teacher: teacher ?? this.teacher,
      classroom: classroom ?? this.classroom,
      courseProperty: courseProperty ?? this.courseProperty,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      beginSection: beginSection ?? this.beginSection,
      sectionCount: sectionCount ?? this.sectionCount,
      weeks: weeks ?? [...this.weeks],
      colorIndex: colorIndex ?? this.colorIndex,
      manual: manual ?? this.manual,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'teacher': teacher,
        'classroom': classroom,
        'courseProperty': courseProperty,
        'dayOfWeek': dayOfWeek,
        'beginSection': beginSection,
        'sectionCount': sectionCount,
        'weeks': weeks,
        'colorIndex': colorIndex,
        'manual': manual,
      };

  factory GradCourse.fromJson(Map<String, dynamic> j) => GradCourse(
        id: asString(j['id']).isEmpty ? generateId('course') : asString(j['id']),
        name: asString(j['name']),
        teacher: asString(j['teacher']),
        classroom: asString(j['classroom']),
        courseProperty: asString(j['courseProperty']),
        dayOfWeek: asInt(j['dayOfWeek'], 1).clamp(1, 7),
        beginSection: asInt(j['beginSection'], 1).clamp(1, 12),
        sectionCount: asInt(j['sectionCount'], 2).clamp(1, 12),
        weeks: asIntList(j['weeks']),
        colorIndex: asInt(j['colorIndex'], 0),
        manual: asBool(j['manual']),
      );
}

class GradTimetable {
  String id;
  String name;
  String termCode;

  /// 第一教学周周一 00:00:00 的时间戳（毫秒）
  int startTimeMs;
  int totalWeeks;
  List<GradCourse> courses;
  int updatedAt;

  GradTimetable({
    String? id,
    this.name = '',
    this.termCode = '',
    this.startTimeMs = 0,
    this.totalWeeks = 20,
    List<GradCourse>? courses,
    int? updatedAt,
  })  : id = id ?? generateId('tt'),
        courses = courses ?? <GradCourse>[],
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'termCode': termCode,
        'startTimeMs': startTimeMs,
        'totalWeeks': totalWeeks,
        'courses': courses.map((c) => c.toJson()).toList(),
        'updatedAt': updatedAt,
      };

  factory GradTimetable.fromJson(Map<String, dynamic> j) => GradTimetable(
        id: asString(j['id']).isEmpty ? generateId('tt') : asString(j['id']),
        name: asString(j['name']),
        termCode: asString(j['termCode']),
        startTimeMs: asInt(j['startTimeMs']),
        totalWeeks: asInt(j['totalWeeks'], 20),
        courses: (j['courses'] is List)
            ? (j['courses'] as List)
                .map((e) => GradCourse.fromJson(asMap(e)))
                .toList()
            : <GradCourse>[],
        updatedAt: asInt(j['updatedAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class TimetableHistoryEntry {
  String id;
  String timetableId;
  String timetableName;
  String action;
  int savedAt;
  GradTimetable snapshot;

  TimetableHistoryEntry({
    String? id,
    this.timetableId = '',
    this.timetableName = '',
    this.action = '自动快照',
    int? savedAt,
    required this.snapshot,
  })  : id = id ?? generateId('tth'),
        savedAt = savedAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'timetableId': timetableId,
        'timetableName': timetableName,
        'action': action,
        'savedAt': savedAt,
        'snapshot': snapshot.toJson(),
      };

  factory TimetableHistoryEntry.fromJson(Map<String, dynamic> j) =>
      TimetableHistoryEntry(
        id: asString(j['id']).isEmpty ? generateId('tth') : asString(j['id']),
        timetableId: asString(j['timetableId']),
        timetableName: asString(j['timetableName']),
        action: asString(j['action'], '自动快照'),
        savedAt: asInt(j['savedAt'], DateTime.now().millisecondsSinceEpoch),
        snapshot: GradTimetable.fromJson(asMap(j['snapshot'])),
      );
}

class GradGradeItem {
  String courseName = '';
  String courseCode = '';
  String termName = '';
  double credit = 0;
  String scoreText = '';
  double numericScore = -1;
  String courseProperty = '';

  GradGradeItem();

  Map<String, dynamic> toJson() => {
        'courseName': courseName,
        'courseCode': courseCode,
        'termName': termName,
        'credit': credit,
        'scoreText': scoreText,
        'numericScore': numericScore,
        'courseProperty': courseProperty,
      };

  factory GradGradeItem.fromJson(Map<String, dynamic> j) => GradGradeItem()
    ..courseName = asString(j['courseName'])
    ..courseCode = asString(j['courseCode'])
    ..termName = asString(j['termName'])
    ..credit = asDouble(j['credit'])
    ..scoreText = asString(j['scoreText'])
    ..numericScore = asDouble(j['numericScore'], -1)
    ..courseProperty = asString(j['courseProperty']);
}

class GradGradeResult {
  List<GradGradeItem> items = [];
  bool includesAllTerms = false;
  int fetchedAt = DateTime.now().millisecondsSinceEpoch;

  GradGradeResult();

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'includesAllTerms': includesAllTerms,
        'fetchedAt': fetchedAt,
      };

  factory GradGradeResult.fromJson(Map<String, dynamic> j) {
    final r = GradGradeResult()
      ..includesAllTerms = asBool(j['includesAllTerms'])
      ..fetchedAt = asInt(j['fetchedAt']);
    if (j['items'] is List) {
      r.items = (j['items'] as List)
          .map((e) => GradGradeItem.fromJson(asMap(e)))
          .toList();
    }
    return r;
  }
}

class GradExamItem {
  String id;
  String courseName;
  String dateText;
  String timeText;
  String location;
  String seat;
  String note;
  int timestampMs;

  GradExamItem({
    String? id,
    this.courseName = '',
    this.dateText = '',
    this.timeText = '',
    this.location = '',
    this.seat = '',
    this.note = '',
    this.timestampMs = 0,
  }) : id = id ?? generateId('exam');

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseName': courseName,
        'dateText': dateText,
        'timeText': timeText,
        'location': location,
        'seat': seat,
        'note': note,
        'timestampMs': timestampMs,
      };

  factory GradExamItem.fromJson(Map<String, dynamic> j) => GradExamItem(
        id: asString(j['id']).isEmpty ? generateId('exam') : asString(j['id']),
        courseName: asString(j['courseName']),
        dateText: asString(j['dateText']),
        timeText: asString(j['timeText']),
        location: asString(j['location']),
        seat: asString(j['seat']),
        note: asString(j['note']),
        timestampMs: asInt(j['timestampMs']),
      );
}

class GradTaskItem {
  String id;
  String title;

  /// 科研 / 组会 / 论文 / 作业 / 考试
  String category;
  String dueText;
  String note;
  bool completed;
  int createdAt;

  GradTaskItem({
    String? id,
    this.title = '',
    this.category = '科研',
    this.dueText = '',
    this.note = '',
    this.completed = false,
    int? createdAt,
  })  : id = id ?? generateId('task'),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'dueText': dueText,
        'note': note,
        'completed': completed,
        'createdAt': createdAt,
      };

  factory GradTaskItem.fromJson(Map<String, dynamic> j) => GradTaskItem(
        id: asString(j['id']).isEmpty ? generateId('task') : asString(j['id']),
        title: asString(j['title']),
        category: asString(j['category'], '科研').isEmpty
            ? '科研'
            : asString(j['category'], '科研'),
        dueText: asString(j['dueText']),
        note: asString(j['note']),
        completed: asBool(j['completed']),
        createdAt: asInt(j['createdAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class GradSession {
  bool demoMode;
  String studentId;
  String studentName;
  Map<String, String> yjsglCookies;
  Map<String, String> gcourseCookies;
  int loginTimeMs;
  int gcourseSyncedAtMs;
  bool expired;
  String expiredReason;

  GradSession({
    this.demoMode = false,
    this.studentId = '',
    this.studentName = '',
    Map<String, String>? yjsglCookies,
    Map<String, String>? gcourseCookies,
    this.loginTimeMs = 0,
    this.gcourseSyncedAtMs = 0,
    this.expired = false,
    this.expiredReason = '',
  })  : yjsglCookies = yjsglCookies ?? <String, String>{},
        gcourseCookies = gcourseCookies ?? <String, String>{};

  bool isLoggedIn() => demoMode || yjsglCookies.isNotEmpty;

  bool hasGcourseSession() {
    if (demoMode) return true;
    return (gcourseCookies['JSESSIONID'] ?? '').trim().isNotEmpty;
  }

  static String buildCookieHeader(Map<String, String> cookies) {
    final parts = <String>[];
    cookies.forEach((key, value) {
      if (key.trim().isNotEmpty && value.trim().isNotEmpty) {
        parts.add('${key.trim()}=${value.trim()}');
      }
    });
    return parts.join('; ');
  }

  static Map<String, String> copyMap(Map<String, String> src) =>
      Map<String, String>.from(src);

  Map<String, dynamic> toJson() => {
        'demoMode': demoMode,
        'studentId': studentId,
        'studentName': studentName,
        'yjsglCookies': yjsglCookies.entries
            .map((e) => {'k': e.key, 'v': e.value})
            .toList(),
        'gcourseCookies': gcourseCookies.entries
            .map((e) => {'k': e.key, 'v': e.value})
            .toList(),
        'loginTimeMs': loginTimeMs,
        'gcourseSyncedAtMs': gcourseSyncedAtMs,
        'expired': expired,
        'expiredReason': expiredReason,
      };

  static Map<String, String> _pairsToMap(Object? raw) {
    final out = <String, String>{};
    if (raw is! List) return out;
    for (final item in raw) {
      final m = asMap(item);
      final k = asString(m['k']);
      final v = asString(m['v']);
      if (k.isNotEmpty && v.isNotEmpty) out[k] = v;
    }
    return out;
  }

  factory GradSession.fromJson(Map<String, dynamic> j) => GradSession(
        demoMode: asBool(j['demoMode']),
        studentId: asString(j['studentId']),
        studentName: asString(j['studentName']),
        yjsglCookies: _pairsToMap(j['yjsglCookies']),
        gcourseCookies: _pairsToMap(j['gcourseCookies']),
        loginTimeMs: asInt(j['loginTimeMs']),
        gcourseSyncedAtMs: asInt(j['gcourseSyncedAtMs']),
        expired: asBool(j['expired']),
        expiredReason: asString(j['expiredReason']),
      );
}

class GradNoticeItem {
  GradNoticeItem({
    this.title = '',
    this.url = '',
    this.source = '',
    this.date = '',
  });

  String title;
  String url;
  String source;
  String date;
}

class GradPortalItem {
  const GradPortalItem(this.title, this.subtitle, this.url, this.group);

  final String title;
  final String subtitle;
  final String url;
  final String group;
}

class GradCreditBreakdownItem {
  const GradCreditBreakdownItem({
    required this.label,
    required this.credits,
    required this.courses,
    required this.colorValue,
  });

  final String label;
  final double credits;
  final int courses;
  final int colorValue;
}

class GradAppearanceConfig {
  /// 'system' 跟随系统 | 'light' 白天模式 | 'dark' 夜间模式
  String themeMode;
  bool liquidGlass;

  /// 'capsule' 胶囊玻璃 | 'classic' 经典网格
  String timetableStyle;

  /// 'pastel' 柔和玻璃 | 'vivid' 经典饱和
  String paletteStyle;
  bool showRoom;
  bool showTeacher;
  bool fadePastCourses;
  int colorSeed;

  /// 毕业学分目标（硕士默认 32，博士 14/18，直博 38）
  double creditGoal;

  /// 自定义称呼（最多 24 字符）
  String nickname;

  /// 色彩方案：'tinted' | 'soft' | 'monochrome'
  String colorStyle;

  GradAppearanceConfig({
    this.themeMode = 'system',
    this.liquidGlass = true,
    this.timetableStyle = 'capsule',
    this.paletteStyle = 'pastel',
    this.showRoom = true,
    this.showTeacher = false,
    this.fadePastCourses = false,
    this.colorSeed = 0,
    this.creditGoal = 32,
    this.nickname = '',
    this.colorStyle = 'tinted',
  });

  GradAppearanceConfig copyWith({
    String? themeMode,
    bool? liquidGlass,
    String? timetableStyle,
    String? paletteStyle,
    bool? showRoom,
    bool? showTeacher,
    bool? fadePastCourses,
    int? colorSeed,
    double? creditGoal,
    String? nickname,
    String? colorStyle,
  }) {
    return GradAppearanceConfig(
      themeMode: themeMode ?? this.themeMode,
      liquidGlass: liquidGlass ?? this.liquidGlass,
      timetableStyle: timetableStyle ?? this.timetableStyle,
      paletteStyle: paletteStyle ?? this.paletteStyle,
      showRoom: showRoom ?? this.showRoom,
      showTeacher: showTeacher ?? this.showTeacher,
      fadePastCourses: fadePastCourses ?? this.fadePastCourses,
      colorSeed: colorSeed ?? this.colorSeed,
      creditGoal: creditGoal ?? this.creditGoal,
      nickname: nickname ?? this.nickname,
      colorStyle: colorStyle ?? this.colorStyle,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode,
        'liquidGlass': liquidGlass,
        'timetableStyle': timetableStyle,
        'paletteStyle': paletteStyle,
        'showRoom': showRoom,
        'showTeacher': showTeacher,
        'fadePastCourses': fadePastCourses,
        'colorSeed': colorSeed,
        'creditGoal': creditGoal,
        'nickname': nickname,
        'colorStyle': colorStyle,
      };

  factory GradAppearanceConfig.fromJson(Map<String, dynamic> j) {
    final cfg = GradAppearanceConfig();
    final tm = asString(j['themeMode']).trim();
    if (tm == 'system' || tm == 'light' || tm == 'dark') cfg.themeMode = tm;
    if (j['liquidGlass'] is bool) cfg.liquidGlass = j['liquidGlass'] == true;
    final st = asString(j['timetableStyle']).trim();
    if (st == 'capsule' || st == 'classic') cfg.timetableStyle = st;
    final pal = asString(j['paletteStyle']).trim();
    if (pal == 'pastel' || pal == 'vivid') cfg.paletteStyle = pal;
    if (j['showRoom'] is bool) cfg.showRoom = j['showRoom'] == true;
    if (j['showTeacher'] is bool) cfg.showTeacher = j['showTeacher'] == true;
    if (j['fadePastCourses'] is bool) cfg.fadePastCourses = j['fadePastCourses'] == true;
    cfg.colorSeed = asInt(j['colorSeed'], 0);
    final cg = asDouble(j['creditGoal'], 32);
    if (cg >= 1 && cg <= 200) cfg.creditGoal = cg;
    final nick = asString(j['nickname']).trim();
    cfg.nickname = nick.length > 24 ? nick.substring(0, 24) : nick;
    final cs = asString(j['colorStyle']).trim();
    if (cs == 'tinted' || cs == 'soft' || cs == 'monochrome' || cs == 'vivid') cfg.colorStyle = cs;
    return cfg;
  }
}
