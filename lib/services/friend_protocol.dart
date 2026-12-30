import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../data/json_helpers.dart';
import '../data/models.dart';

const hita1Prefix = 'HITA1:';
const _zone = 'Asia/Shanghai';
const int _shanghaiMs = 8 * 3600000;
const int _dayMs = 86400000;
const int _weekMs = 7 * _dayMs;
const int _minuteMs = 60000;
const int _maxMessage = 131072;
const int _maxToken = 65536;
const int _maxBytes = 1048576;
final int _minEpoch = DateTime.utc(2000, 1, 1).millisecondsSinceEpoch - _shanghaiMs;
final int _maxEpoch = DateTime.utc(2100, 1, 1).millisecondsSinceEpoch - _shanghaiMs;

class FriendPeriod {
  const FriendPeriod(this.startMinute, this.endMinute);

  final int startMinute;
  final int endMinute;

  List<int> toWire() => [startMinute, endMinute];
}

class FriendOccurrence {
  const FriendOccurrence({
    required this.startMillis,
    required this.endMillis,
    this.courseIndex = -1,
    this.place = '',
  });

  final int startMillis;
  final int endMillis;
  final int courseIndex;
  final String place;
}

class SharedTimetable {
  SharedTimetable({
    required this.shareId,
    required this.nickname,
    required this.mode,
    required this.timetableName,
    required this.termName,
    required this.startMillis,
    required this.endMillis,
    required this.periods,
    required this.courses,
    required this.occurrences,
  });

  final String shareId;
  final String nickname;
  final String mode; // 'busy' | 'full'
  final String timetableName;
  final String termName;
  final int startMillis;
  final int endMillis;
  final List<FriendPeriod> periods;
  final List<String> courses;
  final List<FriendOccurrence> occurrences;
}

class SavedFriendEntry {
  SavedFriendEntry({
    required this.token,
    required this.nickname,
    required this.shareId,
    required this.importedAt,
    required this.table,
  });

  final String token;
  final String nickname;
  final String shareId;
  final int importedAt;
  final SharedTimetable table;

  Map<String, dynamic> toJson() => {
        'token': token,
        'nickname': nickname,
        'shareId': shareId,
        'importedAt': importedAt,
      };

  static SavedFriendEntry? fromJson(Map<String, dynamic> m) {
    final tok = asString(m['token']);
    if (tok.isEmpty) return null;
    try {
      final table = GradFriendCodec.decode(tok);
      final nick = asString(m['nickname']).trim();
      return SavedFriendEntry(
        token: tok,
        nickname: nick.isNotEmpty ? nick : table.nickname,
        shareId: asString(m['shareId']).isNotEmpty ? asString(m['shareId']) : table.shareId,
        importedAt: asInt(m['importedAt'], DateTime.now().millisecondsSinceEpoch),
        table: table,
      );
    } catch (_) {
      return null;
    }
  }
}

class FriendSlot {
  FriendSlot({
    required this.day,
    required this.period,
    required this.from,
    required this.to,
    List<String>? busy,
    List<String>? unknown,
    List<String>? details,
  })  : busy = busy ?? <String>[],
        unknown = unknown ?? <String>[],
        details = details ?? <String>[];

  final int day; // 1..7
  final int period; // 1..N
  final int from;
  final int to;
  final List<String> busy;
  final List<String> unknown;
  final List<String> details;

  bool get free => busy.isEmpty && unknown.isEmpty;
}

class GradFriendProtocol {
  static String generateUuidV4() {
    final r = math.Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int v) => v.toRadixString(16).padLeft(2, '0');
    return '${h(b[0])}${h(b[1])}${h(b[2])}${h(b[3])}-'
        '${h(b[4])}${h(b[5])}-${h(b[6])}${h(b[7])}-'
        '${h(b[8])}${h(b[9])}-'
        '${h(b[10])}${h(b[11])}${h(b[12])}${h(b[13])}${h(b[14])}${h(b[15])}';
  }

  static int dayStartShanghai(int ms) {
    final sh = ms + _shanghaiMs;
    final dayIdx = sh >= 0 ? sh ~/ _dayMs : ((sh - _dayMs + 1) ~/ _dayMs);
    return dayIdx * _dayMs - _shanghaiMs;
  }

  static int mondayShanghai(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms + _shanghaiMs, isUtc: true);
    final dow = d.weekday; // 1=Mon..7=Sun
    return dayStartShanghai(ms) - (dow - 1) * _dayMs;
  }

  static String formatClock(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms + _shanghaiMs, isUtc: true);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  static int weekCount(SharedTimetable t) {
    final span = t.endMillis - mondayShanghai(t.startMillis);
    if (span <= 0) return 1;
    return ((span + _weekMs - 1) ~/ _weekMs).clamp(1, 30);
  }

  static int weekOf(SharedTimetable t, [int? nowMs]) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final diff = dayStartShanghai(now) - mondayShanghai(t.startMillis);
    if (diff < 0) return 1;
    return ((diff ~/ _weekMs) + 1).clamp(1, weekCount(t));
  }

  static List<FriendOccurrence> orderedOccurrences(
    List<FriendOccurrence> list, {
    required bool mergeBusy,
  }) {
    final sorted = [...list]..sort((a, b) {
        final c = a.startMillis.compareTo(b.startMillis);
        return c != 0 ? c : a.endMillis.compareTo(b.endMillis);
      });
    if (!mergeBusy) return sorted;
    final merged = <FriendOccurrence>[];
    for (final ev in sorted) {
      if (merged.isEmpty) {
        merged.add(FriendOccurrence(startMillis: ev.startMillis, endMillis: ev.endMillis));
        continue;
      }
      final prev = merged.last;
      final sameDay = dayStartShanghai(prev.startMillis) == dayStartShanghai(ev.startMillis);
      if (sameDay && ev.startMillis <= prev.endMillis) {
        merged[merged.length - 1] = FriendOccurrence(
          startMillis: prev.startMillis,
          endMillis: math.max(prev.endMillis, ev.endMillis),
        );
      } else {
        merged.add(FriendOccurrence(startMillis: ev.startMillis, endMillis: ev.endMillis));
      }
    }
    return merged;
  }

  static SharedTimetable fromGradTimetable(
    GradTimetable tt,
    String nickname, {
    bool full = false,
    String shareId = '',
  }) {
    final nick = nickname.trim();
    if (nick.isEmpty) throw const FormatException('请先填写分享昵称');
    if (tt.startTimeMs <= 0) throw const FormatException('当前课表未设置开学日期');
    final totalWeeks = (tt.totalWeeks > 0 ? tt.totalWeeks : 20).clamp(1, 30);
    final firstMonday = mondayShanghai(tt.startTimeMs);
    final endMillis = firstMonday + totalWeeks * _weekMs - _minuteMs;
    final periods = [
      for (final p in officialPeriods) FriendPeriod(p.startMinutes(), p.endMinutes()),
    ];
    final courseIndexMap = <String, int>{};
    final courses = <String>[];
    final rawOcc = <FriendOccurrence>[];

    for (final c in tt.courses) {
      if (c.weeks.isEmpty) continue;
      final bIdx = (c.beginSection - 1).clamp(0, periods.length - 1);
      final eIdx = (c.endSection() - 1).clamp(bIdx, periods.length - 1);
      final pStart = periods[bIdx];
      final pEnd = periods[eIdx];
      var ci = -1;
      if (full) {
        final name = c.name.trim().isNotEmpty ? c.name.trim() : '课程';
        ci = courseIndexMap.putIfAbsent(name, () {
          courses.add(name);
          return courses.length - 1;
        });
      }
      for (final w in c.weeks) {
        if (w < 1 || w > totalWeeks) continue;
        final dayBase = firstMonday + (w - 1) * _weekMs + (c.dayOfWeek - 1) * _dayMs;
        final startMs = dayBase + pStart.startMinute * _minuteMs;
        final endMs = dayBase + pEnd.endMinute * _minuteMs;
        if (endMs <= startMs) continue;
        rawOcc.add(FriendOccurrence(
          startMillis: startMs,
          endMillis: endMs,
          courseIndex: ci,
          place: full ? c.classroom.trim() : '',
        ));
      }
    }
    if (rawOcc.isEmpty) {
      throw const FormatException('当前课表暂无可分享的课程安排');
    }
    final mode = full ? 'full' : 'busy';
    return SharedTimetable(
      shareId: shareId.isNotEmpty ? shareId : generateUuidV4(),
      nickname: nick.length > 40 ? nick.substring(0, 40) : nick,
      mode: mode,
      timetableName: full ? (tt.name.trim().isNotEmpty ? tt.name.trim() : '课表') : '课表',
      termName: full ? (tt.termCode.trim().isNotEmpty ? tt.termCode.trim() : '学期') : '学期',
      startMillis: firstMonday,
      endMillis: endMillis,
      periods: periods,
      courses: full ? courses : const [],
      occurrences: orderedOccurrences(rawOcc, mergeBusy: !full),
    );
  }

  static String serializeWireJson(SharedTimetable s) {
    final full = s.mode == 'full';
    final obj = <String, dynamic>{
      'v': 1,
      'id': s.shareId,
      'n': s.nickname,
      'm': s.mode,
      't': [
        full ? s.timetableName : '课表',
        full ? s.termName : '学期',
        s.startMillis,
        s.endMillis,
        _zone,
      ],
      'p': s.periods.map((p) => p.toWire()).toList(),
      if (full) 'c': s.courses,
      'e': full
          ? s.occurrences.map((ev) => [ev.courseIndex, ev.startMillis, ev.endMillis, ev.place]).toList()
          : s.occurrences.map((ev) => [ev.startMillis, ev.endMillis]).toList(),
    };
    return jsonEncode(obj);
  }

  static SharedTimetable deserializeWireJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('课表口令 JSON 格式无效');
    if (decoded['v'] != 1) throw const FormatException('暂不支持此版本的课表口令');
    final mode = asString(decoded['m']);
    if (mode != 'busy' && mode != 'full') throw const FormatException('课表口令模式无效');
    final id = asString(decoded['id']).toLowerCase();
    if (!RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$').hasMatch(id)) {
      throw const FormatException('课表口令标识无效');
    }
    final nickname = asString(decoded['n']).trim();
    if (nickname.isEmpty || nickname.length > 40) throw const FormatException('课表口令昵称无效');

    final t = decoded['t'];
    if (t is! List || t.length != 5 || t[4] != _zone) {
      throw const FormatException('课表口令学期信息无效');
    }
    final startMillis = asInt(t[2]);
    final endMillis = asInt(t[3]);
    if (startMillis < _minEpoch ||
        endMillis >= _maxEpoch ||
        endMillis <= startMillis ||
        endMillis - startMillis > 370 * _dayMs) {
      throw const FormatException('课表口令日期范围无效');
    }

    final rawP = decoded['p'];
    if (rawP is! List || rawP.isEmpty || rawP.length > 48) {
      throw const FormatException('课表口令节次配置无效');
    }
    final periods = <FriendPeriod>[];
    for (final row in rawP) {
      if (row is! List || row.length < 2) throw const FormatException('节次条目无效');
      final sMin = asInt(row[0]);
      final eMin = asInt(row[1]);
      if (sMin < 0 || eMin <= sMin || eMin > 1440) throw const FormatException('节次时间无效');
      periods.add(FriendPeriod(sMin, eMin));
    }

    final courses = mode == 'full' ? asStringList(decoded['c']) : <String>[];
    final rawE = decoded['e'];
    if (rawE is! List || rawE.isEmpty || rawE.length > 4096) {
      throw const FormatException('课表口令日程数据无效');
    }
    final occ = <FriendOccurrence>[];
    for (final row in rawE) {
      if (row is! List) continue;
      if (mode == 'busy') {
        if (row.length < 2) continue;
        final s = asInt(row[0]);
        final e = asInt(row[1]);
        if (e > s) occ.add(FriendOccurrence(startMillis: s, endMillis: e));
      } else {
        if (row.length < 3) continue;
        final ci = asInt(row[0]);
        final s = asInt(row[1]);
        final e = asInt(row[2]);
        final pl = row.length >= 4 ? asString(row[3]) : '';
        if (ci >= 0 && ci < courses.length && e > s) {
          occ.add(FriendOccurrence(startMillis: s, endMillis: e, courseIndex: ci, place: pl));
        }
      }
    }
    return SharedTimetable(
      shareId: id,
      nickname: nickname,
      mode: mode,
      timetableName: asString(t[0], '课表'),
      termName: asString(t[1], '学期'),
      startMillis: startMillis,
      endMillis: endMillis,
      periods: periods,
      courses: courses,
      occurrences: orderedOccurrences(occ, mergeBusy: mode == 'busy'),
    );
  }

  static List<FriendSlot> compareWeek(
    SharedTimetable own,
    List<SharedTimetable> friends,
    int week,
  ) {
    final firstMon = mondayShanghai(own.startMillis);
    final weekMon = firstMon + (week - 1) * _weekMs;
    final slots = <FriendSlot>[];
    for (var day = 1; day <= 7; day++) {
      final dayBase = weekMon + (day - 1) * _dayMs;
      for (var p = 0; p < own.periods.length; p++) {
        final period = own.periods[p];
        slots.add(FriendSlot(
          day: day,
          period: p + 1,
          from: dayBase + period.startMinute * _minuteMs,
          to: dayBase + period.endMinute * _minuteMs,
        ));
      }
    }

    void markTable(SharedTimetable table, String displayNick) {
      final rangeStart = dayStartShanghai(table.startMillis);
      final rangeEnd = dayStartShanghai(table.endMillis) + _dayMs;
      for (final slot in slots) {
        if (table.occurrences.isEmpty || !(rangeStart <= slot.from && slot.to <= rangeEnd)) {
          if (!slot.unknown.contains(displayNick)) slot.unknown.add(displayNick);
          continue;
        }
        for (final ev in table.occurrences) {
          if (ev.startMillis < slot.to && ev.endMillis > slot.from) {
            if (!slot.busy.contains(displayNick)) slot.busy.add(displayNick);
            if (table.mode == 'full' && ev.courseIndex >= 0 && ev.courseIndex < table.courses.length) {
              final cname = table.courses[ev.courseIndex];
              final line = '$displayNick · $cname${ev.place.isNotEmpty ? ' · ${ev.place}' : ''}';
              if (slot.details.length < 4 && !slot.details.contains(line)) {
                slot.details.add(line);
              }
            }
          }
        }
      }
    }

    markTable(own, own.nickname);
    for (final f in friends) {
      markTable(f, f.nickname);
    }
    return slots;
  }

  static List<FriendSlot> consecutiveFree(List<FriendSlot> slots, FriendSlot startSlot) {
    if (!startSlot.free) return const [];
    final idx = slots.indexOf(startSlot);
    if (idx < 0) return [startSlot];
    final out = <FriendSlot>[startSlot];
    for (var i = idx + 1; i < slots.length; i++) {
      final prev = out.last;
      final next = slots[i];
      if (!next.free || next.day != prev.day || next.period != prev.period + 1) break;
      final gap = next.from - prev.to;
      if (gap < 0 || gap > 20 * _minuteMs) break;
      out.add(next);
    }
    return out;
  }
}

class GradFriendCodec {
  static String encode(SharedTimetable schedule) {
    final jsonText = GradFriendProtocol.serializeWireJson(schedule);
    final rawBytes = utf8.encode(jsonText);
    if (rawBytes.length > _maxBytes) {
      throw const FormatException('课表数据过大，无法生成口令');
    }
    final gz = GZipCodec().encode(rawBytes);
    final payload = base64Url.encode(gz).replaceAll('=', '');
    final token = '$hita1Prefix$payload';
    if (token.length > _maxToken) {
      throw const FormatException('课表口令超出长度限制');
    }
    return token;
  }

  static String extractToken(String message) {
    if (message.length > _maxMessage) {
      throw const FormatException('分享消息过长，请只粘贴课表口令');
    }
    final matches = RegExp(r'HITA(\d+):').allMatches(message).toList();
    if (matches.isEmpty) throw const FormatException('未识别到 HITA1 课表口令');
    if (matches.length > 1) throw const FormatException('请一次只导入一份课表口令');
    final m = matches.first;
    if (m.group(1) != '1') throw const FormatException('暂不支持此版本的课表口令');
    final start = m.start;
    var end = m.end;
    final stopRe = RegExp(r'''[\s，。；：！？、（）【】《》“”‘’,.!?;:()\[\]<>"']''');
    while (end < message.length && !stopRe.hasMatch(message[end])) {
      end++;
    }
    final token = message.substring(start, end);
    if (token.length > _maxToken) throw const FormatException('课表口令超出长度限制');
    final payload = token.substring(hita1Prefix.length);
    if (payload.isEmpty ||
        payload.length % 4 == 1 ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(payload)) {
      throw const FormatException('课表口令格式损坏，请重新复制');
    }
    return token;
  }

  static SharedTimetable decode(String message) {
    final token = extractToken(message);
    final payload = token.substring(hita1Prefix.length);
    final padded = base64Url.normalize(payload);
    final bytes = base64Url.decode(padded);
    if (bytes.length < 18 || base64Url.encode(bytes).replaceAll('=', '') != payload) {
      throw const FormatException('课表口令校验失败，请确认复制完整');
    }
    final decompressed = GZipCodec().decode(bytes);
    if (decompressed.length > _maxBytes) {
      throw const FormatException('课表口令解压体积超限');
    }
    final jsonText = utf8.decode(decompressed, allowMalformed: false);
    return GradFriendProtocol.deserializeWireJson(jsonText);
  }
}
