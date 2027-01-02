import 'dart:convert';

import '../data/market_models.dart';
import '../data/models.dart';
import '../data/research_models.dart';
import 'campus_map.dart';
import 'card_service.dart';
import 'contacts_service.dart';
import 'rain_classroom_service.dart';
import 'time_utils.dart';

class BuildingCourseAlert {
  const BuildingCourseAlert({
    required this.buildingName,
    required this.courseName,
    required this.classroom,
    required this.noticeTitle,
    required this.noticeUrl,
    required this.publishedAt,
    required this.snippet,
  });

  final String buildingName;
  final String courseName;
  final String classroom;
  final String noticeTitle;
  final String noticeUrl;
  final String publishedAt;
  final String snippet;
}

class UnifiedDeadlineItem {
  const UnifiedDeadlineItem({
    required this.id,
    required this.source,
    required this.sourceBadge,
    required this.title,
    required this.subtitle,
    required this.dueText,
    required this.daysLeft,
    required this.urgent,
    this.url = '',
  });

  final String id;
  final String source; // 'exam' | 'rain' | 'milestone' | 'output' | 'task'
  final String sourceBadge;
  final String title;
  final String subtitle;
  final String dueText;
  final int daysLeft;
  final bool urgent;
  final String url;
}

class ShuttleRouteInfo {
  const ShuttleRouteInfo({
    required this.id,
    required this.name,
    required this.fromStop,
    required this.toStop,
    required this.weekdayTimes,
    required this.weekendTimes,
    required this.note,
  });

  final String id;
  final String name;
  final String fromStop;
  final String toStop;
  final List<String> weekdayTimes;
  final List<String> weekendTimes;
  final String note;
}

class ShuttleNextStatus {
  const ShuttleNextStatus({
    required this.route,
    required this.nextTime,
    required this.minutesUntil,
    required this.upcomingTimes,
    required this.isWeekend,
    required this.statusText,
  });

  final ShuttleRouteInfo route;
  final String nextTime;
  final int minutesUntil;
  final List<String> upcomingTimes;
  final bool isWeekend;
  final String statusText;
}

class SpotlightItem {
  const SpotlightItem({
    required this.kind,
    required this.badge,
    required this.title,
    required this.subtitle,
    this.actionPayload = '',
    this.courseRef,
    this.buildingRef,
    this.noticeRef,
  });

  final String kind; // 'course' | 'notice' | 'building' | 'contact' | 'people'
  final String badge;
  final String title;
  final String subtitle;
  final String actionPayload;
  final GradCourse? courseRef;
  final HitBuildingInfo? buildingRef;
  final MarketIntelItem? noticeRef;
}

const List<String> _closureKeywords = [
  '封楼', '封闭', '停电', '停水', '停课', '调课', '教室调整', '教室变更', '考场', '四六级', '研究生招生考试', '检修', '施工',
];

const List<ShuttleRouteInfo> hitShuttleRoutes = [
  ShuttleRouteInfo(
    id: 'c1_to_c2',
    name: '一校区 → 二校区',
    fromStop: '一校区主楼前 / 电机楼侧',
    toStop: '二校区主楼前',
    weekdayTimes: [
      '07:10', '07:25', '07:40', '08:30', '09:30', '10:30', '11:45', '12:30',
      '13:10', '14:30', '15:30', '16:30', '17:20', '18:00', '19:30', '21:10',
    ],
    weekendTimes: ['07:30', '09:00', '11:30', '13:15', '15:30', '17:30', '20:30'],
    note: '早高峰 07:10-07:40 约 15 分钟一班，上车出示校园卡或电子校园卡',
  ),
  ShuttleRouteInfo(
    id: 'c2_to_c1',
    name: '二校区 → 一校区',
    fromStop: '二校区主楼前',
    toStop: '一校区电机楼 / 主楼前',
    weekdayTimes: [
      '07:15', '07:35', '08:00', '09:00', '10:00', '11:00', '12:05', '13:00',
      '13:30', '15:00', '16:00', '17:00', '17:45', '18:30', '20:00', '21:40',
    ],
    weekendTimes: ['08:00', '09:30', '12:00', '14:00', '16:00', '18:00', '21:00'],
    note: '二区下课后 12:05 与 17:45 为高峰班次，建议提前 5 分钟候车',
  ),
  ShuttleRouteInfo(
    id: 'c1_to_sp',
    name: '一校区 ↔ 科学园通勤参考',
    fromStop: '一校区南门（西大直街/教化街）',
    toStop: '科学园 2H / 科创大厦',
    weekdayTimes: ['07:40', '08:15', '09:00', '11:40', '13:20', '17:15', '18:10', '20:30'],
    weekendTimes: ['08:30', '11:40', '14:00', '17:30'],
    note: '一校区经护军街/教化桥步行至科学园约 12-15 分钟，冬季建议走地下通道',
  ),
  ShuttleRouteInfo(
    id: 'airport_bus',
    name: '机场大巴 2 号线（教化参考）',
    fromStop: '教化广场 / 哈工大附近站',
    toStop: '哈尔滨太平国际机场',
    weekdayTimes: [
      '05:30', '06:00', '06:30', '07:00', '07:30', '08:00', '09:00', '10:00',
      '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00',
    ],
    weekendTimes: [
      '05:30', '06:30', '07:30', '08:30', '09:30', '10:30', '12:00', '13:30', '15:00', '16:30', '18:00', '19:30',
    ],
    note: '出差/寒暑假返乡参考时刻，车程约 50-65 分钟（雪天请预留充足时间）',
  ),
];

class CampusLinkEngine {
  static int daysUntilDateText(String dateText, [int? nowMs]) {
    final raw = dateText.trim();
    if (raw.isEmpty) return 999;
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final mFull = RegExp(r'(20\d{2})[-/.年](\d{1,2})[-/.月](\d{1,2})').firstMatch(raw);
    if (mFull != null) {
      final target = DateTime(
        int.parse(mFull.group(1)!),
        int.parse(mFull.group(2)!),
        int.parse(mFull.group(3)!),
      ).millisecondsSinceEpoch;
      return ((target - todayStart) / 86400000).round();
    }
    final mShort = RegExp(r'(\d{1,2})[-/.月](\d{1,2})').firstMatch(raw);
    if (mShort != null) {
      final m = int.parse(mShort.group(1)!);
      final d = int.parse(mShort.group(2)!);
      var diff = ((DateTime(now.year, m, d).millisecondsSinceEpoch - todayStart) / 86400000).round();
      if (diff < -180) {
        diff = ((DateTime(now.year + 1, m, d).millisecondsSinceEpoch - todayStart) / 86400000).round();
      }
      return diff;
    }
    return 999;
  }

  static bool isRecentBuildingClosureNotice(MarketIntelItem notice, [int? nowMs]) {
    final blob = '${notice.title} ${notice.summary} ${notice.highlights.join(' ')}'.toLowerCase();
    final hasKw = notice.category == 'urgent' || _closureKeywords.any((kw) => blob.contains(kw));
    if (!hasKw) return false;
    if (notice.publishedAt.trim().isNotEmpty) {
      final days = daysUntilDateText(notice.publishedAt, nowMs);
      if (days != 999 && days < -14) return false;
    }
    return true;
  }

  static List<BuildingCourseAlert> matchBuildingAlerts(
    List<GradCourse> courses,
    List<MarketIntelItem> notices, [
    int? nowMs,
  ]) {
    if (courses.isEmpty || notices.isEmpty) return const [];
    final recentUrgent = notices.where((n) => isRecentBuildingClosureNotice(n, nowMs)).toList();
    if (recentUrgent.isEmpty) return const [];

    final alerts = <BuildingCourseAlert>[];
    final seen = <String>{};
    for (final c in courses) {
      if (c.classroom.trim().isEmpty) continue;
      final b = HitCampusMap.matchBuilding(c.classroom);
      if (b == null) continue;
      for (final n in recentUrgent) {
        final blob = '${n.title} ${n.summary} ${n.highlights.join(' ')}'.toLowerCase();
        final hit = blob.contains(b.name.toLowerCase()) ||
            b.aliases.any((al) => al.length >= 2 && blob.contains(al.toLowerCase()));
        if (!hit) continue;
        final key = '${b.id}|${n.id}';
        if (!seen.add(key)) continue;
        alerts.add(
          BuildingCourseAlert(
            buildingName: b.name,
            courseName: c.name,
            classroom: c.classroom,
            noticeTitle: n.title,
            noticeUrl: n.sourceUrl,
            publishedAt: n.publishedAt,
            snippet: n.summary.isNotEmpty ? n.summary : n.highlights.join(' · '),
          ),
        );
        break;
      }
    }
    return alerts;
  }

  static List<UnifiedDeadlineItem> collectUnifiedDeadlines({
    required List<GradExamItem> exams,
    required List<GradTaskItem> tasks,
    required RainSyncReport? rainReport,
    required ResearchHubState hub,
    int? nowMs,
    int windowDays = 30,
  }) {
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final now = DateTime.fromMillisecondsSinceEpoch(ts);
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final out = <UnifiedDeadlineItem>[];

    for (final ex in exams) {
      final days = daysUntilDateText(ex.dateText, ts);
      if (days < -1 || (days != 999 && days > windowDays)) continue;
      out.add(
        UnifiedDeadlineItem(
          id: 'exam_${ex.id}',
          source: 'exam',
          sourceBadge: '考试',
          title: ex.courseName,
          subtitle: [ex.timeText, ex.location, if (ex.seat.isNotEmpty) '座位 ${ex.seat}']
              .where((s) => s.isNotEmpty)
              .join(' · '),
          dueText: ex.dateText,
          daysLeft: days,
          urgent: days <= 3,
        ),
      );
    }

    if (rainReport != null && rainReport.items.isNotEmpty) {
      for (final rw in rainReport.items) {
        if (rw.submitted) continue;
        var days = 999;
        if (rw.deadlineMs > 0) {
          days = ((rw.deadlineMs - todayStart) / 86400000).floor();
        } else if (rw.deadlineText.isNotEmpty) {
          days = daysUntilDateText(rw.deadlineText, ts);
        }
        if (days < -1 || (days != 999 && days > windowDays)) continue;
        out.add(
          UnifiedDeadlineItem(
            id: 'rain_${rw.id}',
            source: 'rain',
            sourceBadge: rw.kind == 'exam' ? '雨课堂考' : '雨课堂',
            title: rw.title,
            subtitle: rw.courseName,
            dueText: rw.deadlineText,
            daysLeft: days,
            urgent: days <= 2,
            url: rw.url,
          ),
        );
      }
    }

    for (final o in hub.outputs) {
      if (o.status == 'accepted') continue;
      final ddl = ResearchHubHelper.activeOutputDeadline(o, ts);
      if (ddl == null || ddl.days < -1 || ddl.days > windowDays) continue;
      out.add(
        UnifiedDeadlineItem(
          id: 'out_${o.id}',
          source: 'output',
          sourceBadge: ddl.label,
          title: o.title,
          subtitle: o.venue.isNotEmpty ? o.venue : '学术成果',
          dueText: ddl.ymd,
          daysLeft: ddl.days,
          urgent: ddl.days <= 5,
        ),
      );
    }

    for (final m in hub.milestones) {
      if (m.status == 'done' || m.targetDateYmd.trim().isEmpty) continue;
      final days = daysUntilDateText(m.targetDateYmd, ts);
      if (days < -1 || (days != 999 && days > windowDays)) continue;
      out.add(
        UnifiedDeadlineItem(
          id: 'ms_${m.id}',
          source: 'milestone',
          sourceBadge: '培养节点',
          title: m.title,
          subtitle: m.stage,
          dueText: m.targetDateYmd,
          daysLeft: days,
          urgent: days <= 7,
        ),
      );
    }

    for (final t in tasks) {
      if (t.completed || t.dueText.trim().isEmpty) continue;
      if (t.title.startsWith('[雨课堂]') && rainReport != null && rainReport.items.isNotEmpty) {
        continue;
      }
      final days = daysUntilDateText(t.dueText, ts);
      if (days == 999 || days < -1 || days > windowDays) continue;
      out.add(
        UnifiedDeadlineItem(
          id: 'task_${t.id}',
          source: 'task',
          sourceBadge: t.category.isNotEmpty ? t.category : '待办',
          title: t.title,
          subtitle: t.note,
          dueText: t.dueText,
          daysLeft: days,
          urgent: days <= 2,
        ),
      );
    }

    out.sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    return out;
  }

  static List<ShuttleNextStatus> computeShuttleStatuses({int? nowMs, bool? forceWeekend}) {
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final isWeekend = forceWeekend ?? (now.weekday == DateTime.saturday || now.weekday == DateTime.sunday);
    final curMin = now.hour * 60 + now.minute;

    return hitShuttleRoutes.map((route) {
      final times = isWeekend ? route.weekendTimes : route.weekdayTimes;
      final upcoming = <String>[];
      var nextMin = -1;
      var nextTime = '';
      for (final t in times) {
        final parts = t.split(':');
        if (parts.length != 2) continue;
        final tMin = int.parse(parts[0]) * 60 + int.parse(parts[1]);
        if (tMin >= curMin) {
          upcoming.add(t);
          if (nextMin < 0) {
            nextMin = tMin - curMin;
            nextTime = t;
          }
        }
      }
      String statusText;
      if (nextMin == 0) {
        statusText = '即将发车 ($nextTime)';
      } else if (nextMin > 0 && nextMin < 60) {
        statusText = '$nextMin 分钟后 · $nextTime';
      } else if (nextMin >= 60) {
        final h = nextMin ~/ 60;
        final m = nextMin % 60;
        statusText = '$h小时${m > 0 ? '$m分' : ''}后 · $nextTime';
      } else {
        nextTime = times.isNotEmpty ? times.first : '--:--';
        statusText = '今日末班已发 · 明日首班 $nextTime';
      }
      return ShuttleNextStatus(
        route: route,
        nextTime: nextTime,
        minutesUntil: nextMin,
        upcomingTimes: upcoming.take(5).toList(),
        isWeekend: isWeekend,
        statusText: statusText,
      );
    }).toList();
  }

  static List<SpotlightItem> spotlightSearch({
    required String query,
    required GradTimetable? timetable,
    required List<MarketIntelItem> notices,
    required List<ContactSearchHit> contactHits,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <SpotlightItem>[];

    if (timetable != null) {
      for (final c in timetable.courses) {
        final blob = '${c.name} ${c.teacher} ${c.classroom}'.toLowerCase();
        if (blob.contains(q)) {
          results.add(
            SpotlightItem(
              kind: 'course',
              badge: '课程',
              title: c.name,
              subtitle: [c.classroom, c.teacher, '第${c.beginSection}-${c.endSection()}节']
                  .where((s) => s.isNotEmpty)
                  .join(' · '),
              courseRef: c,
            ),
          );
          if (results.length >= 4) break;
        }
      }
    }

    var bCount = 0;
    for (final b in HitCampusMap.buildings) {
      final hit = b.name.toLowerCase().contains(q) ||
          b.campus.toLowerCase().contains(q) ||
          b.aliases.any((a) => a.toLowerCase().contains(q));
      if (hit) {
        results.add(
          SpotlightItem(
            kind: 'building',
            badge: '导航',
            title: b.name,
            subtitle: '${b.campus} · ${b.category} · 点击步行导航',
            buildingRef: b,
          ),
        );
        if (++bCount >= 3) break;
      }
    }

    var nCount = 0;
    for (final n in notices) {
      final blob = '${n.title} ${n.summary} ${n.sourceName}'.toLowerCase();
      if (blob.contains(q)) {
        results.add(
          SpotlightItem(
            kind: 'notice',
            badge: n.category == 'urgent' ? '紧急' : '通知',
            title: n.title,
            subtitle: '${n.sourceName}${n.publishedAt.isNotEmpty ? ' · ${n.publishedAt}' : ''}',
            actionPayload: n.sourceUrl,
            noticeRef: n,
          ),
        );
        if (++nCount >= 5) break;
      }
    }

    for (final h in contactHits.take(4)) {
      final phone = (h.entry != null && h.entry!.phones.isNotEmpty)
          ? h.entry!.phones.first
          : h.department.mainPhone;
      results.add(
        SpotlightItem(
          kind: 'contact',
          badge: '办事',
          title: h.entry != null
              ? '${h.department.shortName} · ${h.entry!.unit.isNotEmpty ? h.entry!.unit : h.entry!.person}'
              : h.department.name,
          subtitle: '${h.matchHint}${phone.isNotEmpty ? ' · $phone' : ''}',
          actionPayload: query.trim(),
        ),
      );
    }

    results.add(
      SpotlightItem(
        kind: 'people',
        badge: '查导师',
        title: '在哈工大教师主页与 Crossref 学术库搜索「${query.trim()}」',
        subtitle: '查看官方主页、真实近5年论文画像与 AI 总结',
        actionPayload: query.trim(),
      ),
    );
    return results;
  }

  static String generateWeeklyMeetingReport({
    required GradProfileConfig profile,
    required ResearchHubState hub,
    required List<GradTaskItem> tasks,
    int? nowMs,
  }) {
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final todayStr = ResearchHubHelper.todayYmd(ts);
    final trackLabel = ResearchHubHelper.trackOption(profile.track).label;
    final baseLabel = ResearchHubHelper.baseLabel(profile);
    final lines = <String>[
      '【科研与学习周报 · $todayStr】',
      '培养方向：$trackLabel · $baseLabel',
    ];
    if (profile.schoolAdvisor.trim().isNotEmpty) {
      lines.add(
        '校内导师：${profile.schoolAdvisor.trim()}'
        '${profile.enterpriseAdvisor.trim().isNotEmpty ? ' / 企业导师：${profile.enterpriseAdvisor.trim()}' : ''}',
      );
    }
    lines.add('');
    lines.add('一、本周核心进展');
    var progressCount = 0;
    final recentLogs = hub.practiceLogs.take(3).toList();
    for (final log in recentLogs) {
      if (log.workDone.trim().isNotEmpty) {
        progressCount++;
        lines.add('$progressCount. [${log.periodLabel.isNotEmpty ? log.periodLabel : log.dateYmd}] ${log.workDone.trim()}');
      }
    }
    for (final t in tasks.where((e) => e.completed).take(4)) {
      progressCount++;
      lines.add('$progressCount. [已完成${t.category.isNotEmpty ? t.category : '任务'}] ${t.title}');
    }
    for (final o in hub.outputs.where((e) => e.status != 'accepted').take(3)) {
      progressCount++;
      lines.add('$progressCount. [成果推进 · ${ResearchHubHelper.outputStatusLabel(o.status)}] ${o.title}${o.venue.isNotEmpty ? '（目标：${o.venue}）' : ''}');
    }
    if (progressCount == 0) {
      lines.add('1. （暂无已记录进展，可在科研中枢「实践/待办」中补充实验记录）');
    }

    lines.add('');
    lines.add('二、待讨论与遇到的问题');
    var issueCount = 0;
    for (final log in recentLogs) {
      if (log.issues.trim().isNotEmpty) {
        issueCount++;
        lines.add('$issueCount. ${log.issues.trim()}');
      }
    }
    if (issueCount == 0) {
      lines.add('1. 目前按计划推进中，无阻塞项。');
    }

    lines.add('');
    lines.add('三、下周计划与临近节点');
    var planCount = 0;
    final ddls = collectUnifiedDeadlines(
      exams: const [],
      tasks: tasks,
      rainReport: null,
      hub: hub,
      nowMs: ts,
      windowDays: 21,
    );
    for (final d in ddls.take(4)) {
      planCount++;
      lines.add('$planCount. [${d.sourceBadge}] ${d.title}${d.dueText.isNotEmpty ? '（截止 ${d.dueText}，剩余 ${d.daysLeft < 0 ? 0 : d.daysLeft} 天）' : ''}');
    }
    for (final t in tasks.where((e) => !e.completed).take(3)) {
      if (planCount >= 5) break;
      if (ddls.any((d) => d.title == t.title)) continue;
      planCount++;
      lines.add('$planCount. ${t.title}');
    }
    if (planCount == 0) {
      lines.add('1. 继续推进实验与论文撰写。');
    }
    return lines.join('\n');
  }

  static String buildWidgetSnapshotJson({
    required GradTimetable? timetable,
    required List<GradExamItem> exams,
    required List<GradTaskItem> tasks,
    required RainSyncReport? rainReport,
    required ResearchHubState hub,
    required List<MarketIntelItem> notices,
    required CardSnapshot? cardSnap,
    required bool isDemo,
    int? nowMs,
  }) {
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final slots = GradTimeUtils.todaySlots(timetable, ts);
    final week = timetable == null ? 0 : GradTimeUtils.currentWeek(timetable, ts);
    final pendingTasks = tasks.where((t) => !t.completed).length;
    final alerts = matchBuildingAlerts(slots.map((s) => s.course).toList(), notices, ts);
    final ddls = collectUnifiedDeadlines(
      exams: exams,
      tasks: tasks,
      rainReport: rainReport,
      hub: hub,
      nowMs: ts,
      windowDays: 30,
    );

    TodayCourseSlot? ongoing;
    TodayCourseSlot? upcoming;
    for (final s in slots) {
      if (s.status == 'ongoing' && ongoing == null) ongoing = s;
      if (s.status == 'upcoming' && upcoming == null) upcoming = s;
    }

    String nextStatus;
    String headline;
    String subline;
    var nextStartMs = 0;
    var nextEndMs = 0;
    var nextRoom = '';

    if (ongoing != null) {
      nextStatus = 'ongoing';
      headline = ongoing.course.name;
      subline = '正在上课 · ${ongoing.course.classroom.isNotEmpty ? ongoing.course.classroom : '教室待定'} · ${ongoing.endLabel} 下课';
      nextStartMs = ongoing.startMs;
      nextEndMs = ongoing.endMs;
      nextRoom = ongoing.course.classroom;
    } else if (upcoming != null) {
      final mins = ((upcoming.startMs - ts) / 60000).round().clamp(1, 9999);
      nextStatus = 'upcoming';
      headline = upcoming.course.name;
      subline = '${mins < 60 ? '$mins分钟后' : upcoming.startLabel} · ${upcoming.course.classroom.isNotEmpty ? upcoming.course.classroom : '教室待定'}';
      nextStartMs = upcoming.startMs;
      nextEndMs = upcoming.endMs;
      nextRoom = upcoming.course.classroom;
    } else if (ddls.isNotEmpty) {
      final top = ddls.first;
      nextStatus = 'ddl';
      headline = '[${top.sourceBadge}] ${top.title}';
      subline = top.daysLeft <= 0 ? '今天截止 · ${top.dueText}' : '还有 ${top.daysLeft} 天 · ${top.dueText}';
    } else {
      nextStatus = 'idle';
      headline = timetable == null ? '点击导入研究生课表' : '今日课程已全部结束';
      subline = pendingTasks > 0 ? '还有 $pendingTasks 项科研/学习待办' : '专注科研，保持节奏';
    }

    final map = <String, dynamic>{
      'updatedAt': ts,
      'isDemo': isDemo,
      'weekNumber': week,
      'dateLabel': GradTimeUtils.formatDateCn(ts),
      'headline': headline,
      'subline': subline,
      'nextStatus': nextStatus,
      'nextStartMs': nextStartMs,
      'nextEndMs': nextEndMs,
      'nextRoom': nextRoom,
      'alertText': alerts.isNotEmpty ? '⚠ ${alerts.first.buildingName}：${alerts.first.noticeTitle}' : '',
      'cardBalance': cardSnap != null && cardSnap.balance.amount.isNotEmpty ? cardSnap.balance.amount : '',
      'pendingTasks': pendingTasks,
      'todayCourses': slots
          .take(6)
          .map((s) => {
                'name': s.course.name,
                'room': s.course.classroom,
                'time': '${s.startLabel}-${s.endLabel}',
                'startMs': s.startMs,
                'endMs': s.endMs,
                'status': s.status,
              })
          .toList(),
      'ddls': ddls
          .take(3)
          .map((d) => {
                'badge': d.sourceBadge,
                'title': d.title,
                'due': d.dueText,
                'daysLeft': d.daysLeft,
              })
          .toList(),
    };
    return jsonEncode(map);
  }
}
