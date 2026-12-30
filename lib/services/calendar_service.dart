import 'dart:convert';

import '../data/models.dart';
import 'campus_map.dart';
import 'time_utils.dart';

class GradCalendarSyncResult {
  GradCalendarSyncResult({
    required this.success,
    required this.createdCount,
    required this.message,
  });

  final bool success;
  final int createdCount;
  final String message;
}

class GradCalendarService {
  static Future<GradCalendarSyncResult> syncTimetable(GradTimetable timetable) async {
    if (timetable.courses.isEmpty) {
      return GradCalendarSyncResult(
        success: false,
        createdCount: 0,
        message: '当前课表没有可同步的课程',
      );
    }
    const tag = '[工大研助手]';
    final events = <Map<String, dynamic>>[];
    for (final c in timetable.courses) {
      final beginIdx = (c.beginSection - 1).clamp(0, 11);
      final endIdx = (c.endSection() - 1).clamp(beginIdx, 11);
      final pStart = officialPeriods[beginIdx];
      final pEnd = officialPeriods[endIdx];
      for (final week in c.weeks) {
        final dayDate = GradTimeUtils.dateOf(timetable.startTimeMs, week, c.dayOfWeek);
        final startDate = DateTime(dayDate.year, dayDate.month, dayDate.day, pStart.startHour, pStart.startMinute);
        final endDate = DateTime(dayDate.year, dayDate.month, dayDate.day, pEnd.endHour, pEnd.endMinute);
        events.add({
          'title': c.name,
          'startMs': startDate.millisecondsSinceEpoch,
          'endMs': endDate.millisecondsSinceEpoch,
          'location': c.classroom,
          'description': '${c.teacher.isNotEmpty ? '授课教师：${c.teacher}\n' : ''}'
              '第$week周 第${c.beginSection}-${c.endSection()}节\n$tag ${timetable.id}',
          'reminderMinutes': 15,
        });
      }
    }
    final res = await NativeBridge.syncCalendar(jsonEncode(events), timetable.id);
    return GradCalendarSyncResult(
      success: res['success'] == true,
      createdCount: (res['created'] as num?)?.toInt() ?? 0,
      message: res['message']?.toString() ?? '系统日历同步结束',
    );
  }

  /// 将单个硕博培养节点或论文截稿 DDL 写入系统日历（09:00–10:00，提前 1 天提醒）。
  static Future<GradCalendarSyncResult> addSingleDeadlineEvent({
    required String title,
    required String dateYmd,
    String description = '',
  }) async {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(dateYmd.trim());
    if (m == null) {
      return GradCalendarSyncResult(
        success: false,
        createdCount: 0,
        message: '日期格式应为 YYYY-MM-DD',
      );
    }
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final start = DateTime(y, mo, d, 9, 0);
    final end = DateTime(y, mo, d, 10, 0);
    final key = 'hub_${dateYmd}_${title.hashCode}';
    final events = [
      {
        'title': '[硕博节点] $title',
        'startMs': start.millisecondsSinceEpoch,
        'endMs': end.millisecondsSinceEpoch,
        'location': '',
        'description': '${description.isNotEmpty ? '$description\n' : ''}[工大研助手] 硕博科研台账',
        'reminderMinutes': 1440,
      },
    ];
    final res = await NativeBridge.syncCalendar(jsonEncode(events), key);
    return GradCalendarSyncResult(
      success: res['success'] == true,
      createdCount: (res['created'] as num?)?.toInt() ?? 0,
      message: res['message']?.toString() ?? (res['success'] == true ? '已写入系统日历提醒' : '写入系统日历失败'),
    );
  }
}
