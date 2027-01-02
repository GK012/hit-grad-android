import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hit_grad_android/data/demo_data.dart';
import 'package:hit_grad_android/data/market_models.dart';
import 'package:hit_grad_android/data/models.dart';
import 'package:hit_grad_android/data/research_models.dart';
import 'package:hit_grad_android/services/campus_link_engine.dart';
import 'package:hit_grad_android/services/card_service.dart';
import 'package:hit_grad_android/services/contacts_service.dart';
import 'package:hit_grad_android/services/eas_config.dart';
import 'package:hit_grad_android/services/eas_service.dart';
import 'package:hit_grad_android/services/feed_fetcher.dart';
import 'package:hit_grad_android/services/friend_protocol.dart';
import 'package:hit_grad_android/services/grade_analysis.dart';
import 'package:hit_grad_android/services/library_service.dart';
import 'package:hit_grad_android/services/market_service.dart';
import 'package:hit_grad_android/services/people_service.dart';
import 'package:hit_grad_android/services/rain_classroom_service.dart';
import 'package:hit_grad_android/services/smart_parser.dart';
import 'package:hit_grad_android/services/storage.dart';
import 'package:hit_grad_android/services/time_utils.dart';
import 'package:hit_grad_android/theme.dart';

void main() {
  group('time utils & ICS', () {
    test('currentWeek and dateOf follow HIT calendar', () {
      final startMs = DateTime(2026, 8, 31).millisecondsSinceEpoch;
      final tt = GradTimetable(startTimeMs: startMs, totalWeeks: 19);
      expect(GradTimeUtils.currentWeek(tt, DateTime(2026, 8, 31, 9).millisecondsSinceEpoch), 1);
      expect(GradTimeUtils.currentWeek(tt, DateTime(2026, 9, 7, 9).millisecondsSinceEpoch), 2);
      final date = GradTimeUtils.dateOf(startMs, 2, 1);
      expect(date.year, 2026);
      expect(date.month, 9);
      expect(date.day, 7);
      final info = GradTimeUtils.resolveHitCalendar('2026-20271');
      expect(info.startDateYmd, '2026-08-31');
      expect(info.exactOfficial, isTrue);
    });

    test('ICS export/import roundtrip', () {
      final tt = GradTimetable(
        name: '测试课表',
        startTimeMs: DateTime(2026, 8, 31).millisecondsSinceEpoch,
        totalWeeks: 16,
        courses: [
          GradCourse(
            name: '矩阵分析',
            teacher: '张教授',
            classroom: '正心楼 212',
            dayOfWeek: 1,
            beginSection: 1,
            sectionCount: 2,
            weeks: [1, 2, 3, 4, 5],
          ),
          GradCourse(
            name: '非线性振动',
            teacher: '王教授',
            classroom: '致知楼 301',
            dayOfWeek: 2,
            beginSection: 3,
            sectionCount: 2,
            weeks: [1, 3, 5],
          ),
        ],
      );
      final ics = GradTimeUtils.exportToIcs(tt);
      expect(ics.contains('BEGIN:VCALENDAR'), isTrue);
      expect(ics.contains('SUMMARY:矩阵分析'), isTrue);
      final imported = GradTimeUtils.importFromIcs(ics);
      expect(imported.courses.length, 2);
      final first = imported.courses.firstWhere((c) => c.name == '矩阵分析');
      expect(first.weeks, [1, 2, 3, 4, 5]);
      expect(first.dayOfWeek, 1);
      expect(first.beginSection, 1);
      expect(first.endSection(), 2);
      expect(first.teacher, '张教授');
      expect(first.classroom, '正心楼 212');
    });

    test('parseSimpleWeeks supports ranges and odd weeks', () {
      expect(GradTimeUtils.parseSimpleWeeks('1-4,6,8-9'), [1, 2, 3, 4, 6, 8, 9]);
      expect(GradTimeUtils.parseSimpleWeeks('1-8单', allowOddEven: true), [1, 3, 5, 7]);
    });
  });

  group('EAS parsers', () {
    test('parseTimetableJson extracts course from cell', () {
      const body = '{"data":[{"JCMC":"1-2节","MON":"矩阵分析◇张教授[1-16周]正心楼212[学位必修]","TUE":""}]}';
      final courses = GradEasService.parseTimetableJson(body);
      expect(courses.length, 1);
      expect(courses.first.name, '矩阵分析');
      expect(courses.first.teacher, '张教授');
      expect(courses.first.classroom, '正心楼212');
      expect(courses.first.weeks, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]);
      expect(courses.first.dayOfWeek, 1);
      expect(courses.first.beginSection, 1);
      expect(courses.first.endSection(), 2);
    });

    test('parseGradesHtml and summary', () {
      const html = '''
      <html><body><table>
        <tr><th>课程名称</th><th>课程性质</th><th>学分</th><th>最终成绩</th><th>学年学期</th></tr>
        <tr><td>矩阵分析</td><td>学位必修</td><td>3</td><td>93</td><td>2026-2027学年秋季学期</td></tr>
        <tr><td>非线性振动</td><td>专业选修</td><td>2</td><td>85</td><td>2026-2027学年秋季学期</td></tr>
      </table></body></html>
      ''';
      final items = GradEasService.parseGradesHtml(html);
      expect(items, isNotNull);
      expect(items!.length, 2);
      expect(items.first.courseName, '矩阵分析');
      expect(items.first.credit, 3);
      expect(items.first.numericScore, 93);
      final summary = GradEasService.computeGradeSummary(items);
      expect(summary.totalCredits, 5);
      expect(summary.totalCourses, 2);
      expect(summary.weightedAvg, closeTo(89.8, 0.01));
      expect(summary.weightedGpa, closeTo(3.88, 0.01));
      expect(GradEasService.normalizeGradeTerm('2026-2027学年秋季学期'), '2026-20271');
    });

    test('parseWeeks handles odd/even', () {
      expect(GradEasService.parseWeeks('1-8(单)'), [1, 3, 5, 7]);
      expect(GradEasService.parseWeeks('2-6双,10'), [2, 4, 6, 10]);
    });

    test('GradLoginMatcher recognizes portal SPA routes, direct hosts, and auth pages', () {
      expect(GradLoginMatcher.isPortalHome('https://i-hit-edu-cn.vpn.hit.edu.cn/portal/home'), isTrue);
      expect(GradLoginMatcher.isPortalHome('https://i-hit-edu-cn.vpn.hit.edu.cn/portal/home/workbench'), isTrue);
      expect(GradLoginMatcher.isPortalHome('https://i-hit-edu-cn.vpn.hit.edu.cn/'), isTrue);
      expect(GradLoginMatcher.isPortalHome('https://i-hit-edu-cn.vpn.hit.edu.cn/portal/'), isTrue);
      expect(GradLoginMatcher.isPortalHome('https://i.hit.edu.cn/portal/home'), isTrue);
      expect(GradLoginMatcher.isPortalHome('https://i-hit-edu-cn.vpn.hit.edu.cn/portal/login'), isFalse);
      expect(GradLoginMatcher.isPortalHome('https://ids-hit-edu-cn.vpn.hit.edu.cn/authserver/login'), isFalse);

      expect(GradLoginMatcher.isAuthPage('https://ids-hit-edu-cn.vpn.hit.edu.cn/authserver/login?service=x'), isTrue);
      expect(GradLoginMatcher.isAuthPage('https://ids.hit.edu.cn/authserver/reauthcheck/step'), isTrue);
      expect(GradLoginMatcher.isAuthPage('https://i-hit-edu-cn.vpn.hit.edu.cn/portal/home'), isFalse);

      expect(GradLoginMatcher.isYjsglReadyPage('https://yjsgl-hit-edu-cn.vpn.hit.edu.cn/xs/index'), isTrue);
      expect(GradLoginMatcher.isYjsglReadyPage('https://yjsgl-hit-edu-cn.vpn.hit.edu.cn/common/casLogin'), isFalse);

      expect(GradLoginMatcher.isGcourseHost('https://gcourse-hit-edu-cn.vpn.hit.edu.cn/zh/index'), isTrue);
      expect(GradLoginMatcher.isGcourseHost('https://gcourse.hit.edu.cn/zh/index'), isTrue);
      expect(GradLoginMatcher.isGcourseHost('https://yjsgl-hit-edu-cn.vpn.hit.edu.cn/xs/index'), isFalse);

      expect(GradEasUrls.portalBase.startsWith('https://'), isTrue);
      expect(GradEasUrls.yjsglBase.startsWith('https://'), isTrue);
      expect(GradEasUrls.gcourseBase.startsWith('https://'), isTrue);
      expect(
        GradEasUrls.secureBenbuVpnUrl('http://i-hit-edu-cn.vpn.hit.edu.cn:1080/portal/home/'),
        'https://i-hit-edu-cn.vpn.hit.edu.cn:1080/portal/home/',
      );
      expect(
        GradEasUrls.secureBenbuVpnUrl('http://ic.lib.hit.edu.cn/'),
        'http://ic.lib.hit.edu.cn/',
      );
    });
  });

  group('smart parser', () {
    test('parses exam notice locally', () {
      final nowMs = DateTime(2026, 12, 14, 10).millisecondsSinceEpoch; // Monday
      final draft = SmartScheduleParser.parseLocally(
        '下周三晚 18:30-20:15 诚意208 非线性振动闭卷考，座位18号，可带计算器',
        nowMs: nowMs,
      );
      expect(draft.kind, 'exam');
      expect(draft.dateText, '2026-12-23');
      expect(draft.timeText, '18:30-20:15');
      expect(draft.location, '诚意208');
      expect(draft.seat, '18');
      expect(draft.note, contains('闭卷'));
      expect(draft.note, contains('可带计算器'));
      expect(draft.title, contains('非线性振动'));
    });

    test('parses group meeting task locally', () {
      final nowMs = DateTime(2026, 12, 14, 10).millisecondsSinceEpoch; // Monday
      final draft = SmartScheduleParser.parseLocally(
        '本周五 13:45 格物504 课题组组会汇报仿真结果，准备PPT',
        nowMs: nowMs,
      );
      expect(draft.kind, 'task');
      expect(draft.category, '组会');
      expect(draft.dateText, '2026-12-18');
      expect(draft.timeText, '13:45');
      expect(draft.location, '格物504');
      expect(draft.note, contains('PPT'));
    });
  });

  group('official feed parsers', () {
    test('parse job list json', () {
      const raw = '{"isSuccess":true,"module":{"data":[{"zpxxid":"123","zpxxmc":"结构工程师","dwmc":"某航天研究所","dwxz":"国有企业","dwhy":"制造业","gzdd":"北京","fbsj":"2026-12-15 10:00:00","sfgfdw":"1","sfgzwssyq":"1","sfwbqqy":"0","zpjsrq":"2027-01-01"}]}}';
      final jobs = PublicFeedFetcher.parseHitJobZpxxJson(raw);
      expect(jobs.length, 1);
      expect(jobs.first.title, '结构工程师');
      expect(jobs.first.company, '某航天研究所');
      expect(jobs.first.isDefense, isTrue);
      expect(jobs.first.isCentralSoe, isTrue);
      expect(jobs.first.url, contains('id=123'));
      expect(jobs.first.publishDate, '2026-12-15');
    });

    test('parse talk list json', () {
      const raw = '{"isSuccess":true,"module":{"data":[{"zczphid":"88","zczphmc":"某集团专场宣讲会","dwmc":"某集团","zphrq":"2026-12-20","zphjtsj":"18:30","zphcd":"活动中心301","xqmc":"一校区"}]}}';
      final jobs = PublicFeedFetcher.parseHitJobTalksJson(raw);
      expect(jobs.length, 1);
      expect(jobs.first.kind, 'talk');
      expect(jobs.first.venue, '活动中心301');
      expect(jobs.first.summary, contains('活动中心301'));
    });

    test('classify notice categories and routine folding', () {
      expect(
        PublicFeedFetcher.classifyOfficialNotice('关于正心楼考试期间封楼的通知', builtinPublicSources[0]),
        'urgent',
      );
      expect(
        PublicFeedFetcher.classifyOfficialNotice('关于开展硕士博士学位论文答辩的通知', builtinPublicSources[0]),
        'grad',
      );
      expect(
        PublicFeedFetcher.classifyOfficialNotice('某某学院心理辅导站预约安排值班表', builtinPublicSources[0]),
        'routine',
      );
    });

    test('search keywords and date snippets', () {
      final kws = PublicFeedFetcher.extractSearchKeywords('正心楼考研封楼');
      expect(kws, contains('正心楼'));
      expect(kws, contains('封楼'));
      expect(kws, contains('考研'));
      final snippet = PublicFeedFetcher.extractRelevantSnippet(
        '这是一段很长的通知正文，用于说明正心楼将在本周末进行封闭管理，请同学们提前带走个人物品并合理安排自习地点。',
        ['正心楼', '封楼'],
        30,
      );
      expect(snippet.contains('正心楼'), isTrue);
    });

    test('extract article body from html', () {
      const html = '<html><head><title>测试通知 | 今日哈工大</title></head><body><div class="article-content"><p>各位研究生：</p><p>正心楼将于周五晚封闭管理，请提前带走物品。</p></div></body></html>';
      final res = PublicFeedFetcher.extractArticleBodyFromHtml(html, 'https://today.hit.edu.cn/article/2026/12/15/123');
      expect(res.publishedAt, '2026-12-15');
      expect(res.plainText, contains('正心楼将于周五晚封闭管理'));
      expect(res.title, contains('测试通知'));
    });

    test('parse rss xml', () {
      const xml = '<rss><channel><item><title>测试 RSS 通知</title><link>https://example.com/a</link><description>正文摘要</description><pubDate>2026-12-15</pubDate></item></channel></rss>';
      final items = PublicFeedFetcher.parseRssOrAtomXml(xml, '自定义源', 'campus');
      expect(items.length, 1);
      expect(items.first.title, '测试 RSS 通知');
      expect(items.first.publishedAt, '2026-12-15');
    });
  });

  group('market service', () {
    test('parse AI feed json and merge favorites', () {
      const raw = '```json\n{"digestSummary":"今日要事","items":[{"category":"urgent","title":"正心楼封楼通知","summary":"周五晚封闭","highlights":["🏢 正心楼"],"sourceName":"今日哈工大","publishedAt":"2026-12-15","heatScore":95}]}\n```';
      final parsed = MarketIntelService.parseFeedJson(raw);
      expect(parsed.digestSummary, '今日要事');
      expect(parsed.items.length, 1);
      expect(parsed.items.first.category, 'urgent');
      expect(parsed.items.first.highlights, ['🏢 正心楼']);

      final existing = [
        MarketIntelItem(title: '正心楼封楼通知', favorite: true),
        MarketIntelItem(title: '旧通知'),
      ];
      final merged = MarketIntelService.mergeIntelItems(existing, parsed.items);
      expect(merged.length, 2);
      expect(merged.first.favorite, isTrue);
    });

    test('watch keywords and category normalization', () {
      final item = MarketIntelItem(title: '正心楼封楼通知', summary: '涉及硕博研究生');
      expect(MarketIntelService.matchWatchKeywords(item, ['封楼', '答辩']), ['封楼']);
      expect(MarketIntelService.normalizeCategory('封楼紧急'), 'urgent');
      expect(MarketIntelService.parseKeywordsInput('封楼, 答辩；答辩\n奖学金'), ['封楼', '答辩', '奖学金']);
    });
  });

  group('models & demo data', () {
    test('JSON roundtrip', () {
      final tt = GradTimetable(
        name: '2026秋',
        termCode: '2026-20271',
        startTimeMs: DateTime(2026, 8, 31).millisecondsSinceEpoch,
        courses: [
          GradCourse(name: '矩阵分析', classroom: '正心212', weeks: [1, 2, 3], colorIndex: 2),
        ],
      );
      final restored = GradTimetable.fromJson(tt.toJson());
      expect(restored.name, tt.name);
      expect(restored.courses.length, 1);
      expect(restored.courses.first.weeks, [1, 2, 3]);
      expect(restored.courses.first.colorIndex, 2);
    });

    test('demo data is complete and offline', () {
      final tt = GradDemoData.createDemoTimetable();
      expect(tt.courses.length, 8);
      expect(tt.name, contains('示例'));
      final grades = GradDemoData.createDemoGrades();
      expect(grades.items.length, 5);
      final session = GradDemoData.createDemoSession();
      expect(session.isLoggedIn(), isTrue);
      expect(session.hasGcourseSession(), isTrue);
      expect(builtinPublicSources.length, 71);
      expect(builtinPublicSources.where((s) => s.defaultEnabled).length, greaterThan(5));
    });
  });

  group('v1.4.1 HarmonyOS parity: research hub, card, library, friends, people & compliance', () {
    test('ResearchHubState 5 tracks, blind-review checklist, hero summary, reimbursements & Markdown export', () {
      final profile = GradProfileConfig(
        track: 'phd_nsee',
        baseId: 'zhengzhou',
        schoolAdvisor: '张教授',
        enterpriseAdvisor: '李总师',
      );
      final hub = ResearchHubState.createDefault(track: 'phd_nsee');
      expect(hub.track, 'phd_nsee');
      expect(hub.trackTitle, contains('卓工'));
      expect(hub.milestones.length, 10);
      expect(hub.milestones.any((m) => m.checklist.length == 6), isTrue);

      hub.milestones.first.status = 'done';
      hub.outputs.add(ResearchOutputItem(
        kind: 'paper',
        title: '非线性振动自适应控制',
        venue: 'IEEE TCST',
        rankTag: 'SCI 一区',
        status: 'rebuttal',
        rebuttalDdlYmd: ResearchHubHelper.offsetYmd(5),
      ));
      hub.practiceLogs.add(PracticeLogEntry(
        dateYmd: '2026-12-30',
        periodLabel: '12月第4周',
        workDone: '完成振动台联调测试',
        issues: '传感器温漂待补偿',
      ));
      hub.reimbursements.add(ReimbursementItem(
        title: '差旅高铁票',
        category: '差旅',
        amountYuan: 320.5,
        status: 'pending',
      ));

      final restored = ResearchHubState.fromJson(hub.toJson());
      expect(restored.milestones.first.status, 'done');
      expect(restored.outputs.length, 1);
      expect(restored.reimbursements.first.amountYuan, 320.5);

      final hero = ResearchHubHelper.buildHeroSummary(restored, profile);
      expect(hero.hasFocus, isTrue);
      expect(hero.isUrgent, isTrue);
      expect(hero.targetTab, 2);

      final reimb = ResearchHubHelper.computeReimbursementSummary(restored.reimbursements);
      expect(reimb.pendingTotal, 320.5);
      expect(reimb.pendingCount, 1);

      final md = ResearchHubHelper.exportPracticeReportMarkdown(restored.practiceLogs, profile);
      expect(md, contains('郑州高等研究院'));
      expect(md, contains('张教授'));
      expect(md, contains('完成振动台联调测试'));
    });

    test('BenbuCardService parses balance, spending, merges ledger & builds monthly view', () {
      final bal = BenbuCardService.parseBenbuCard('["26S001001", "¥186.50元"]', '26S001001');
      expect(bal.amount, '186.50');
      final sp = BenbuCardService.parseBenbuSpending(
        '[2, 2850, 1650, 0, 2850, 12000, 0, 0, 0, 0, 0, 1200, 1650, [{"effectdate":"2026-12-30 12:15:00","tranamt":-1650,"tranname":"刷卡消费","mercname":"学苑楼一楼食堂"}]]',
      );
      expect(sp.today, '16.50');
      expect(sp.yesterday, '12.00');
      expect(sp.rows.length, 1);

      final merged1 = BenbuCardService.mergeCardTransactions(const [], sp.rows);
      final merged2 = BenbuCardService.mergeCardTransactions(merged1, sp.rows);
      expect(merged2.length, 1);
      final view = BenbuCardService.buildCardHistoryView(
        merged2,
        range: CardHistoryRange.month,
        year: 2026,
        month: 12,
        page: 1,
      );
      expect(view.count, 1);
      expect(view.amount, '16.50');
    });

    test('HitLibraryService parses Benbu hours and notices HTML', () {
      const hoursHtml =
          '<div class="wp_articlecontent"><table><tr><td>一校区</td><td>自习区</td><td>07:30-22:30</td></tr></table></div>';
      final hours = HitLibraryService.parseBenbuHours(hoursHtml);
      expect(hours.length, 1);
      expect(hours.first.title, '一校区 · 自习区');
      expect(hours.first.detail, '07:30-22:30');

      const noticesHtml = '<a href="/2026/1228/c14793a999999/page.htm">关于元旦期间开馆时间安排的通知</a>';
      final notices = HitLibraryService.parseBenbuNotices(noticesHtml);
      expect(notices.length, 1);
      expect(notices.first.detail, '2026-12-28');
    });

    test('GradFriendProtocol & GradFriendCodec HITA1 roundtrip and common free slots', () {
      final tt = GradDemoData.createDemoTimetable();
      final own = GradFriendProtocol.fromGradTimetable(tt, '我', full: true);
      final token = GradFriendCodec.encode(own);
      expect(token.startsWith('HITA1:'), isTrue);
      final decoded = GradFriendCodec.decode('同学分享给你：$token 请查收');
      expect(decoded.nickname, '我');
      expect(decoded.mode, 'full');
      expect(decoded.occurrences.length, own.occurrences.length);

      final slots = GradFriendProtocol.compareWeek(own, [decoded], 1);
      expect(slots.length, 7 * 12);
      expect(slots.any((s) => s.free), isTrue);
      expect(slots.any((s) => s.busy.isNotEmpty), isTrue);
    });

    test('HitPeopleService decodes reversed emails, parses 17-section teacher body & search results', () {
      expect(HitPeopleService.decodeReversedEmail('nc.ude.tih@gnahz'), 'zhang@hit.edu.cn');
      const rawJson =
          '{"rows":[{"id":"1001","userName":"张三","department":"机电工程学院","url":"zhangsan","browse":1200,"shortDescription":"智能制造与机器人"}]}';
      final people = HitPeopleService.parseSearchResponse(rawJson);
      expect(people.length, 1);
      expect(people.first.name, '张三');
      expect(people.first.homepageUrl, 'https://homepage.hit.edu.cn/zhangsan');

      final sections = HitPeopleService.parseTeacherBodyHtml(
        '"<div><h3>研究领域</h3><p>非线性振动与控制</p><h3>招生信息</h3><p>每年招收硕博若干</p></div>"',
      );
      expect(sections.length, 2);
      expect(sections.first.title, '研究领域');
      expect(sections.first.content, contains('非线性振动'));
    });

    test('GradEasService.computeCreditBreakdown & dark capsule palette', () {
      final breakdown = GradEasService.computeCreditBreakdown(GradDemoData.createDemoGrades().items);
      expect(breakdown, isNotEmpty);
      final darkStyle = capsuleStyleOf('矩阵分析', 0, 0, true);
      final lightStyle = capsuleStyleOf('矩阵分析', 0, 0, false);
      expect(darkStyle.bgTop != lightStyle.bgTop, isTrue);
    });

    test('compliance: no third-party payment deep links and privacyAccepted gates auto fetch', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          expect(content.contains('alipays://'), isFalse, reason: 'Found alipays:// in ${entity.path}');
          expect(content.contains('weixin://'), isFalse, reason: 'Found weixin:// in ${entity.path}');
        }
      }
      expect(File('lib/pages/campus_page.dart').readAsStringSync().contains('store.privacyAccepted'), isTrue);
      expect(File('lib/pages/today_page.dart').readAsStringSync().contains('privacyAccepted'), isTrue);
    });
  });

  group('v1.5.0 S-tier features: contacts, grade analysis, rain classroom, batch parse & timetable rollback', () {
    test('campus_contacts_harbin.json parses 24 departments & 213 offices with ranked search', () {
      final raw = File('assets/campus_contacts_harbin.json').readAsStringSync();
      final db = HitContactsService.parseDirectoryJson(raw);
      expect(db.departments.length, 24);
      final officeCount = db.departments.fold<int>(0, (sum, d) => sum + d.entries.length);
      expect(officeCount, 213);
      expect(db.emergencyHotlines.length, 6);
      expect(db.quickScenarios.length, 12);

      final hits = HitContactsService.search(db, '研究生 培养');
      expect(hits, isNotEmpty);
      expect(hits.first.department.name, contains('研究生院'));

      final finHits = HitContactsService.search(db, '报销');
      expect(finHits, isNotEmpty);
    });

    test('GradeAnalysis distribution, cross-term trend & diff detection', () {
      final prev = [
        GradGradeItem()
          ..courseCode = 'G001'
          ..courseName = '矩阵分析'
          ..termName = '2025-2026学年秋季学期'
          ..credit = 3
          ..scoreText = '88'
          ..numericScore = 88,
      ];
      final curr = [
        GradGradeItem()
          ..courseCode = 'G001'
          ..courseName = '矩阵分析'
          ..termName = '2025-2026学年秋季学期'
          ..credit = 3
          ..scoreText = '92'
          ..numericScore = 92,
        GradGradeItem()
          ..courseCode = 'G002'
          ..courseName = '非线性振动'
          ..termName = '2025-2026学年春季学期'
          ..credit = 2
          ..scoreText = '84'
          ..numericScore = 84,
      ];
      final dist = GradeAnalysis.computeDistribution(curr);
      expect(dist.counted, 2);
      expect(dist.excellentPct, 50);

      final trend = GradeAnalysis.computeTermTrend(curr);
      expect(trend.length, 2);
      expect(trend.first.weightedAvg, closeTo(92, 0.01));
      expect(trend.last.weightedAvg, closeTo(84, 0.01));

      final diffs = GradeAnalysis.diffGrades(prev, curr);
      expect(diffs.length, 2);
      expect(diffs.any((d) => d.label == '成绩更正' && d.courseName == '矩阵分析'), isTrue);
      expect(diffs.any((d) => d.label == '新成绩' && d.courseName == '非线性振动'), isTrue);
    });

    test('SmartScheduleParser batch parsing splits multi-line exams and tasks', () {
      final nowMs = DateTime(2026, 12, 14, 10).millisecondsSinceEpoch;
      final drafts = SmartScheduleParser.parseBatchLocally(
        '1. 下周三晚 18:30-20:15 诚意208 非线性振动闭卷考，座位18号\n'
        '2. 本周五 13:45 格物504 课题组组会汇报仿真结果',
        nowMs: nowMs,
      );
      expect(drafts.length, 2);
      expect(drafts[0].kind, 'exam');
      expect(drafts[1].kind, 'task');
      expect(drafts[1].category, '组会');
    });

    test('RainClassroomService demo report and csrf extraction', () {
      final rep = RainClassroomService.createDemoReport();
      expect(rep.items.length, greaterThanOrEqualTo(3));
      expect(RainClassroomService.parseCsrfToken('sessionid=abc; csrftoken=xyz123; path=/'), 'xyz123');
      expect(RainClassroomService.hasValidSessionCookie('sessionid=abc; csrftoken=xyz'), isTrue);
    });

    test('TimetableHistoryEntry snapshot rollback & clearAllLocalData hygiene', () async {
      final store = AppStore.instance;
      await store.clearAllLocalData();
      final tt1 = GradTimetable(
        name: '测试课表',
        termCode: '2026-20271',
        courses: [GradCourse(name: '课程A', weeks: [1, 2], manual: true)],
      );
      await store.upsertTimetable(tt1);
      final tt2 = GradTimetable.fromJson(tt1.toJson())
        ..courses = [
          ...tt1.courses,
          GradCourse(name: '课程B', weeks: [1, 2], manual: true),
        ];
      await store.upsertTimetable(tt2, preserveOldManual: false, historyAction: '添加课程B');
      expect(store.activeTimetable?.courses.length, 2);
      expect(store.timetableHistory.length, 1);

      final restored = await store.restoreTimetableHistory(store.timetableHistory.first.id);
      expect(restored, isTrue);
      expect(store.activeTimetable?.courses.length, 1);
      expect(store.activeTimetable?.courses.first.name, '课程A');

      store.privacyAccepted = true;
      store.marketConfig = MarketAiConfig(apiKey: 'secret-test-key');
      store.appearance = GradAppearanceConfig(nickname: '测试同学', colorStyle: 'soft');
      await store.clearAllLocalData();
      expect(store.privacyAccepted, isFalse);
      expect(store.marketConfig.apiKey, isEmpty);
      expect(store.appearance.nickname, isEmpty);
      expect(store.timetableHistory, isEmpty);
    });

    test('v2.0 CampusLinkEngine building alerts, shuttle countdown, Spotlight, weekly report & Crossref author query', () async {
      final nowMs = DateTime(2027, 1, 4, 8, 10).millisecondsSinceEpoch;
      final course = GradCourse(name: '非线性振动', classroom: '正心212', weeks: [1, 2]);
      final freshNotice = MarketIntelItem(
        id: 'n1',
        category: 'urgent',
        title: '正心楼本周末封闭管理通知',
        publishedAt: '2027-01-03',
        sourceUrl: 'https://today.hit.edu.cn/article/1',
      );
      final alerts = CampusLinkEngine.matchBuildingAlerts([course], [freshNotice], nowMs);
      expect(alerts.length, 1);
      expect(alerts.first.buildingName, '正心楼');

      final shuttles = CampusLinkEngine.computeShuttleStatuses(nowMs: nowMs, forceWeekend: false);
      expect(shuttles.length, 4);
      expect(shuttles.first.nextTime, '08:30');
      expect(shuttles.first.minutesUntil, 20);

      final tt = GradTimetable(name: '2026秋', courses: [course]);
      final hits = CampusLinkEngine.spotlightSearch(
        query: '正心',
        timetable: tt,
        notices: [freshNotice],
        contactHits: const [],
      );
      expect(hits.any((h) => h.kind == 'course'), isTrue);
      expect(hits.any((h) => h.kind == 'building' && h.title == '正心楼'), isTrue);
      expect(hits.last.kind, 'people');

      final profile = GradProfileConfig(track: 'master_academic', schoolAdvisor: '高会军');
      final hub = ResearchHubHelper.createDemoHubState(track: 'master_academic');
      final report = CampusLinkEngine.generateWeeklyMeetingReport(
        profile: profile,
        hub: hub,
        tasks: const [],
        nowMs: nowMs,
      );
      expect(report, contains('【科研与学习周报'));
      expect(report, contains('校内导师：高会军'));

      final widgetJson = CampusLinkEngine.buildWidgetSnapshotJson(
        timetable: tt,
        exams: const [],
        tasks: const [],
        rainReport: RainClassroomService.createDemoReport(),
        hub: hub,
        notices: [freshNotice],
        cardSnap: null,
        isDemo: false,
        nowMs: nowMs,
      );
      expect(widgetJson, contains('"headline"'));
      expect(widgetJson, contains('"ddls"'));

      final card = HitPersonCard(name: '高会军', englishName: 'Huijun Gao', urlSlug: 'gaohuijun');
      expect(HitPeopleService.resolveAcademicAuthorQuery(card, null), 'Huijun Gao');
      final academic = await HitPeopleService.fetchAcademicProfile(card, demoMode: true);
      expect(academic.matchedPaperCount, greaterThan(0));
      expect(academic.yearlyCounts.length, 6);

      // Verify ColorStyle.vivid persistence bug is fixed
      final appCfg = GradAppearanceConfig.fromJson({'colorStyle': 'vivid'});
      expect(appCfg.colorStyle, 'vivid');
    });
  });
}
