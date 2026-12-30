import '../data/models.dart';

const weekdayShort = ['一', '二', '三', '四', '五', '六', '日'];
const weekdayFull = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
const dayMs = 24 * 60 * 60 * 1000;

class TodayCourseSlot {
  TodayCourseSlot({
    required this.course,
    required this.startLabel,
    required this.endLabel,
    required this.startMs,
    required this.endMs,
    required this.status,
  });

  final GradCourse course;
  final String startLabel;
  final String endLabel;
  final int startMs;
  final int endMs;

  /// 'past' | 'ongoing' | 'upcoming'
  final String status;
}

class CourseProgressInfo {
  CourseProgressInfo({
    this.current = 0,
    this.total = 1,
    this.percent = 0,
    this.label = '0/0',
  });

  final int current;
  final int total;
  final int percent;
  final String label;
}

CourseProgressInfo courseProgressOf(GradCourse course, int currentWeek) {
  if (course.weeks.isEmpty) {
    return CourseProgressInfo(current: 0, total: 1, percent: 0, label: '0/0');
  }
  final sorted = [...course.weeks]..sort();
  var done = 0;
  for (final w in sorted) {
    if (w <= currentWeek) done++;
  }
  return CourseProgressInfo(
    current: done,
    total: sorted.length,
    percent: ((done / sorted.length) * 100).round(),
    label: '$done/${sorted.length}',
  );
}

class GradTimeUtils {
  static int mondayMsOf(int timestampMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final day = DateTime(d.year, d.month, d.day);
    final offset = day.weekday - 1; // Dart: 1=Mon...7=Sun
    return day.subtract(Duration(days: offset)).millisecondsSinceEpoch;
  }

  static int dayOfWeek([int? timestampMs]) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs ?? DateTime.now().millisecondsSinceEpoch);
    return d.weekday; // 1..7
  }

  static int currentWeek(GradTimetable? timetable, [int? nowMs]) {
    if (timetable == null || timetable.startTimeMs <= 0) return 1;
    final startMonday = DateTime.fromMillisecondsSinceEpoch(mondayMsOf(timetable.startTimeMs));
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final todayStart = DateTime(now.year, now.month, now.day);
    final diffDays = (todayStart.millisecondsSinceEpoch - startMonday.millisecondsSinceEpoch) ~/ dayMs;
    if (diffDays < 0) return 0;
    return (diffDays ~/ 7) + 1;
  }

  static DateTime dateOf(int startTimeMs, int week, int dayOfWeek) {
    final base = DateTime.fromMillisecondsSinceEpoch(mondayMsOf(startTimeMs));
    return base.add(Duration(days: (week - 1) * 7 + (dayOfWeek - 1)));
  }

  static String formatDateYMD(int timestampMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String formatDateCn(int timestampMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${d.month}月${d.day}日';
  }

  static String formatFullDateCn(int timestampMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${d.year}年${d.month}月${d.day}日';
  }

  static String formatCountdown(int diffMs) {
    if (diffMs <= 0) return '即将开始';
    final totalMinutes = (diffMs / 60000).ceil();
    if (totalMinutes < 60) return '$totalMinutes 分钟后';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins > 0 ? '$hours 小时 $mins 分后' : '$hours 小时后';
  }

  /// 哈工大官方校历表（本部第一教学周周一 + 标准教学周数）与智能推算兜底。
  static HitCalendarInfo resolveHitCalendar(String termCode) {
    final clean = termCode.trim().replaceFirst(RegExp(r'^DEMO:', caseSensitive: false), '');
    final info = HitCalendarInfo()..termCode = clean;

    const officialStarts = <String, String>{
      '2024-20251': '2024-09-02',
      '2024-20252': '2025-02-24',
      '2024-20253': '2025-06-30',
      '2025-20261': '2025-09-01',
      '2025-20262': '2026-03-09',
      '2025-20263': '2026-07-13',
      '2026-20271': '2026-08-31',
      '2026-20272': '2027-03-01',
      '2026-20273': '2027-07-05',
      '2027-20281': '2027-08-30',
      '2027-20282': '2028-02-28',
      '2027-20283': '2028-07-03',
    };
    const officialWeeks = <String, int>{
      '2024-20251': 19,
      '2024-20252': 18,
      '2024-20253': 4,
      '2025-20261': 19,
      '2025-20262': 18,
      '2025-20263': 4,
      '2026-20271': 19,
      '2026-20272': 18,
      '2026-20273': 4,
      '2027-20281': 19,
      '2027-20282': 18,
      '2027-20283': 4,
    };

    final exactYmd = officialStarts[clean];
    if (exactYmd != null) {
      info.startDateYmd = exactYmd;
      info.totalWeeks = officialWeeks[clean] ?? 18;
      info.exactOfficial = true;
      info.calendarLabel =
          '已对齐哈工大官方校历（第一周周一 $exactYmd · 共 ${info.totalWeeks} 教学周）';
      return info;
    }

    final match = RegExp(r'^(\d{4})-(\d{4})([1-4])$').firstMatch(clean);
    if (match == null) {
      final fallbackMs = mondayMsOf(DateTime.now().millisecondsSinceEpoch);
      info.startDateYmd = formatDateYMD(fallbackMs);
      info.totalWeeks = 18;
      info.exactOfficial = false;
      info.calendarLabel = '按当前周推算（可手动按哈工大校历校准）';
      return info;
    }

    final startYear = int.parse(match.group(1)!);
    final endYear = int.parse(match.group(2)!);
    final term = int.parse(match.group(3)!);
    late int approxMondayMs;
    if (term == 1) {
      final sep1 = DateTime(startYear, 9, 1);
      final dow = sep1.weekday;
      if (dow <= 4) {
        approxMondayMs = mondayMsOf(sep1.millisecondsSinceEpoch);
      } else {
        approxMondayMs = mondayMsOf(sep1.millisecondsSinceEpoch) + 7 * dayMs;
      }
      info.totalWeeks = 19;
    } else if (term == 2) {
      final mar1 = DateTime(endYear, 3, 1);
      final dow = mar1.weekday;
      approxMondayMs = dow == 1
          ? mondayMsOf(mar1.millisecondsSinceEpoch)
          : mondayMsOf(mar1.millisecondsSinceEpoch) + 7 * dayMs;
      info.totalWeeks = 18;
    } else if (term == 3) {
      final jul6 = DateTime(endYear, 7, 6);
      approxMondayMs = mondayMsOf(jul6.millisecondsSinceEpoch);
      info.totalWeeks = 4;
    } else {
      approxMondayMs = mondayMsOf(DateTime(endYear, 1, 10).millisecondsSinceEpoch);
      info.totalWeeks = 4;
    }
    info.startDateYmd = formatDateYMD(approxMondayMs);
    info.exactOfficial = false;
    info.calendarLabel = '按哈工大历年校历规律推算（第一周周一 ${info.startDateYmd}，可手动微调）';
    return info;
  }

  static int defaultTermStartMs(String termCode) {
    final info = resolveHitCalendar(termCode);
    final parts = info.startDateYmd.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]) ?? DateTime.now().year;
      final m = (int.tryParse(parts[1]) ?? 1) - 1;
      final d = int.tryParse(parts[2]) ?? 1;
      return mondayMsOf(DateTime(y, m + 1, d).millisecondsSinceEpoch);
    }
    return mondayMsOf(DateTime.now().millisecondsSinceEpoch);
  }

  static int defaultTermTotalWeeks(String termCode) =>
      resolveHitCalendar(termCode).totalWeeks;

  static String currentPeriodBanner([int? nowMs]) {
    final d = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final mins = d.hour * 60 + d.minute;
    const periods = [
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
    for (var i = 0; i < periods.length; i++) {
      final p = periods[i];
      if (mins >= p.startMinutes() && mins <= p.endMinutes()) {
        final phase = p.index <= 4 ? '上午' : (p.index <= 8 ? '下午' : '晚间');
        return '$phase第 ${p.index} 节进行中（${p.startLabel()}-${p.endLabel()}）';
      }
      if (i + 1 < periods.length && mins > p.endMinutes() && mins < periods[i + 1].startMinutes()) {
        final nextP = periods[i + 1];
        if (p.index == 4) return '午间休息 · 下午第 5 节 13:45 上课';
        if (p.index == 8) return '傍晚休息 · 晚间第 9 节 18:30 上课';
        return '课间休息 · 下一节 ${nextP.startLabel()}（第 ${nextP.index} 节）';
      }
    }
    if (mins < periods[0].startMinutes()) {
      return '早间 · 上午第 1 节 08:00 上课';
    }
    return '晚间第 12 节已结束（22:15 下课）';
  }

  static List<TodayCourseSlot> todaySlots(GradTimetable? timetable, [int? nowMs]) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (timetable == null) return [];
    final week = currentWeek(timetable, now);
    if (week <= 0) return [];
    final dow = dayOfWeek(now);
    final todayDate = DateTime.fromMillisecondsSinceEpoch(now);
    final slots = <TodayCourseSlot>[];
    for (final c in timetable.courses) {
      if (c.dayOfWeek != dow || !c.weeks.contains(week)) continue;
      final beginIdx = (c.beginSection - 1).clamp(0, 11);
      final endIdx = (c.endSection() - 1).clamp(beginIdx, 11);
      final pStart = officialPeriods[beginIdx];
      final pEnd = officialPeriods[endIdx];
      final sDate = DateTime(todayDate.year, todayDate.month, todayDate.day, pStart.startHour, pStart.startMinute);
      final eDate = DateTime(todayDate.year, todayDate.month, todayDate.day, pEnd.endHour, pEnd.endMinute);
      final startMs = sDate.millisecondsSinceEpoch;
      final endMs = eDate.millisecondsSinceEpoch;
      final status = now >= endMs ? 'past' : (now >= startMs ? 'ongoing' : 'upcoming');
      slots.add(TodayCourseSlot(
        course: c,
        startLabel: pStart.startLabel(),
        endLabel: pEnd.endLabel(),
        startMs: startMs,
        endMs: endMs,
        status: status,
      ));
    }
    slots.sort((a, b) => a.startMs.compareTo(b.startMs));
    return slots;
  }

  static String buildWeeklyScheduleText(GradTimetable timetable, int week) {
    final lines = <String>['【工大研助手】${timetable.name} · 第 $week 周'];
    for (var d = 1; d <= 7; d++) {
      final dayCourses = timetable.courses
          .where((c) => c.dayOfWeek == d && c.weeks.contains(week))
          .toList()
        ..sort((a, b) => a.beginSection.compareTo(b.beginSection));
      if (dayCourses.isEmpty) continue;
      lines.add('${weekdayFull[d - 1]}：');
      for (final c in dayCourses) {
        final sLbl = officialPeriods[(c.beginSection - 1).clamp(0, 11)].startLabel();
        final eLbl = officialPeriods[(c.endSection() - 1).clamp(0, 11)].endLabel();
        lines.add('  • $sLbl-$eLbl ${c.name}${c.classroom.isNotEmpty ? ' @${c.classroom}' : ''}');
      }
    }
    return lines.join('\n');
  }

  static String exportToIcs(GradTimetable timetable) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//HIT Grad Assistant//CN',
      'CALSCALE:GREGORIAN',
      'X-WR-CALNAME:${_escapeIcs(timetable.name.isEmpty ? '哈工大研究生课表' : timetable.name)}',
      'X-WR-TIMEZONE:Asia/Shanghai',
    ];
    for (final c in timetable.courses) {
      final beginIdx = (c.beginSection - 1).clamp(0, 11);
      final endIdx = (c.endSection() - 1).clamp(beginIdx, 11);
      final pStart = officialPeriods[beginIdx];
      final pEnd = officialPeriods[endIdx];
      for (final week in c.weeks) {
        final dayDate = dateOf(timetable.startTimeMs, week, c.dayOfWeek);
        final dtStart = _formatIcsDateTime(dayDate, pStart.startHour, pStart.startMinute);
        final dtEnd = _formatIcsDateTime(dayDate, pEnd.endHour, pEnd.endMinute);
        lines.add('BEGIN:VEVENT');
        lines.add('UID:${c.id}-w$week@hitgrad');
        lines.add('SUMMARY:${_escapeIcs(c.name)}');
        lines.add('DTSTART;TZID=Asia/Shanghai:$dtStart');
        lines.add('DTEND;TZID=Asia/Shanghai:$dtEnd');
        if (c.classroom.isNotEmpty) {
          lines.add('LOCATION:${_escapeIcs(c.classroom)}');
        }
        final descParts = <String>[];
        if (c.teacher.isNotEmpty) descParts.add('教师：${c.teacher}');
        descParts.add('第$week周 第${c.beginSection}-${c.endSection()}节');
        lines.add('DESCRIPTION:${_escapeIcs(descParts.join(' | '))}');
        lines.add('END:VEVENT');
      }
    }
    lines.add('END:VCALENDAR');
    return lines.join('\r\n');
  }

  static String _formatIcsDateTime(DateTime date, int hour, int minute) {
    return '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}T'
        '${hour.toString().padLeft(2, '0')}${minute.toString().padLeft(2, '0')}00';
  }

  static String _escapeIcs(String text) => text
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n');

  static String _unescapeIcs(String text) => text
      .replaceAll('\\n', '\n')
      .replaceAll('\\,', ',')
      .replaceAll('\\;', ';')
      .replaceAll('\\\\', '\\')
      .trim();

  /// 从标准 iCalendar (.ics) 文本解析并导入为 GradTimetable。
  static GradTimetable importFromIcs(String rawIcs, [String fallbackName = 'ICS 导入课表']) {
    final tt = GradTimetable()
      ..name = fallbackName
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;

    final unfolded = rawIcs.replaceAll(RegExp(r'\r\n[ \t]'), '').replaceAll(RegExp(r'\n[ \t]'), '');
    final lines = unfolded.split(RegExp(r'\r?\n'));
    final rawEvents = <_IcsParsedEvent>[];
    var inEvent = false;
    _IcsParsedEvent? cur;

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('X-WR-CALNAME:')) {
        final calName = _unescapeIcs(line.substring('X-WR-CALNAME:'.length));
        if (calName.isNotEmpty) tt.name = calName;
        continue;
      }
      if (line == 'BEGIN:VEVENT') {
        inEvent = true;
        cur = _IcsParsedEvent();
        continue;
      }
      if (line == 'END:VEVENT') {
        if (cur != null && cur.summary.isNotEmpty && cur.startMs > 0) {
          rawEvents.add(cur);
        }
        inEvent = false;
        cur = null;
        continue;
      }
      if (!inEvent || cur == null) continue;
      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final keyPart = line.substring(0, colonIdx).toUpperCase();
      final valPart = line.substring(colonIdx + 1);
      final baseKey = keyPart.split(';').first;
      if (baseKey == 'SUMMARY') {
        cur.summary = _unescapeIcs(valPart);
      } else if (baseKey == 'LOCATION') {
        cur.location = _unescapeIcs(valPart);
      } else if (baseKey == 'DESCRIPTION') {
        cur.description = _unescapeIcs(valPart);
      } else if (baseKey == 'DTSTART') {
        cur.startMs = _parseIcsDateTime(valPart);
      } else if (baseKey == 'DTEND') {
        cur.endMs = _parseIcsDateTime(valPart);
      }
    }

    if (rawEvents.isEmpty) {
      tt.startTimeMs = mondayMsOf(DateTime.now().millisecondsSinceEpoch);
      return tt;
    }

    var minStartMs = rawEvents.first.startMs;
    for (final ev in rawEvents.skip(1)) {
      if (ev.startMs < minStartMs) minStartMs = ev.startMs;
    }
    final baseMondayMs = mondayMsOf(minStartMs);
    tt.startTimeMs = baseMondayMs;

    final grouped = <String, GradCourse>{};
    var maxWeek = 16;

    for (final ev in rawEvents) {
      final sDate = DateTime.fromMillisecondsSinceEpoch(ev.startMs);
      final eDate = DateTime.fromMillisecondsSinceEpoch(
          ev.endMs > ev.startMs ? ev.endMs : ev.startMs + 100 * 60 * 1000);
      final evMonday = mondayMsOf(ev.startMs);
      final week = ((evMonday - baseMondayMs) / (7 * dayMs)).round() + 1;
      if (week > 30) continue;
      if (week > maxWeek) maxWeek = week;

      final dow = dayOfWeek(ev.startMs);
      final startMins = sDate.hour * 60 + sDate.minute;
      final endMins = eDate.hour * 60 + eDate.minute;

      var beginSec = _nearestSection(startMins, true);
      var endSec = _nearestSection(endMins, false);
      final secHint = RegExp(r'第(\d{1,2})-(\d{1,2})节').firstMatch(ev.description);
      if (secHint != null) {
        beginSec = int.parse(secHint.group(1)!).clamp(1, 12);
        endSec = int.parse(secHint.group(2)!).clamp(beginSec, 12);
      }
      if (endSec < beginSec) endSec = (beginSec + 1).clamp(1, 12);

      var teacher = '';
      final tMatch = RegExp(r'教师[:：]\s*([^|\n,，]+)').firstMatch(ev.description);
      if (tMatch != null) teacher = tMatch.group(1)!.trim();

      final key = '${ev.summary}|$dow|$beginSec|$endSec|${ev.location}';
      final existing = grouped[key];
      if (existing != null) {
        if (!existing.weeks.contains(week)) existing.weeks.add(week);
      } else {
        grouped[key] = GradCourse(
          id: generateId('ics'),
          name: ev.summary,
          classroom: ev.location,
          teacher: teacher,
          dayOfWeek: dow,
          beginSection: beginSec,
          sectionCount: (endSec - beginSec + 1).clamp(1, 12),
          weeks: [week],
          manual: true,
        );
      }
    }

    final courses = <GradCourse>[];
    var colorIdx = 0;
    for (final c in grouped.values) {
      c.weeks.sort();
      c.colorIndex = colorIdx % 10;
      colorIdx++;
      courses.add(c);
    }
    tt.totalWeeks = maxWeek.clamp(16, 26);
    tt.courses = courses;
    return tt;
  }

  static int _parseIcsDateTime(String raw) {
    final clean = raw.trim();
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?').firstMatch(clean);
    if (m == null) return 0;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final h = m.group(4) != null ? int.parse(m.group(4)!) : 8;
    final mi = m.group(5) != null ? int.parse(m.group(5)!) : 0;
    final s = m.group(6) != null ? int.parse(m.group(6)!) : 0;
    if (m.group(7) == 'Z') {
      return DateTime.utc(y, mo, d, h, mi, s).millisecondsSinceEpoch;
    }
    return DateTime(y, mo, d, h, mi, s).millisecondsSinceEpoch;
  }

  static int _nearestSection(int mins, bool isStart) {
    var bestIdx = 1;
    var bestDiff = 99999;
    for (var i = 0; i < officialPeriods.length; i++) {
      final p = officialPeriods[i];
      final ref = isStart ? p.startMinutes() : p.endMinutes();
      final diff = (mins - ref).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        bestIdx = p.index;
      }
    }
    return bestIdx;
  }

  /// 解析 "1-16" / "1,3,5-8" 为周次列表。
  static List<int> parseSimpleWeeks(String raw, {bool allowOddEven = false}) {
    var cleaned = raw.replaceAll(RegExp(r'\s'), '');
    final oddOnly = allowOddEven && cleaned.contains('单');
    final evenOnly = allowOddEven && cleaned.contains('双');
    if (allowOddEven) {
      cleaned = cleaned.replaceAll(RegExp(r'[单双周()（）]'), '');
    }
    final set = <int>{};
    for (final seg in cleaned.split(RegExp(r'[,，、]'))) {
      final m = RegExp(r'^(\d{1,2})(?:[-~](\d{1,2}))?$').firstMatch(seg.trim());
      if (m == null) continue;
      final a = int.parse(m.group(1)!);
      final b = m.group(2) != null ? int.parse(m.group(2)!) : a;
      for (var w = a; w <= b && w <= 30; w++) {
        if (w < 1) continue;
        if (oddOnly && w % 2 == 0) continue;
        if (evenOnly && w % 2 != 0) continue;
        set.add(w);
      }
    }
    final list = set.toList()..sort();
    return list;
  }
}

class _IcsParsedEvent {
  String summary = '';
  String location = '';
  String description = '';
  int startMs = 0;
  int endMs = 0;
}
