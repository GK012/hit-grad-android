import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/models.dart';
import 'eas_config.dart';

const todayHitBase = 'https://today.hit.edu.cn';
const hitgsBase = 'https://hitgs.hit.edu.cn';
const desktopUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

class GradNoticeService {
  /// 本部研究生专属常用入口。
  static const List<GradPortalItem> graduatePortals = [
    GradPortalItem('研究生管理系统（VPN）', '学籍、培养计划、学期信息与选课入口', '${GradEasUrls.yjsglBase}/xs/index', '研究生教务'),
    GradPortalItem('研究生课程与成绩系统', '个人课表、课程查询与成绩单', '${GradEasUrls.gcourseBase}/', '研究生教务'),
    GradPortalItem('场地课表 / 空教室查询', '查看本部教学楼教室占用与空闲情况', GradEasUrls.gcourseClassroomPage, '研究生教务'),
    GradPortalItem('哈工大研究生院官网', '培养方案、学位答辩、奖助学金与重要通知', 'https://hitgs.hit.edu.cn/', '研究生教务'),
    GradPortalItem('研究生课程教学评价', '期末评教与教学反馈入口', '${GradEasUrls.gcourseBase}/', '研究生教务'),
    GradPortalItem('长江雨课堂', '课件、作业截止时间与在线测验', 'https://changjiang.yuketang.cn/v2/web/index', '研究生教务'),
    GradPortalItem('哈工大图书馆', '文献检索、馆藏查询与校外数据库访问', 'https://www.lib.hit.edu.cn/', '学术科研'),
    GradPortalItem('哈工大教师主页', '导师主页、研究方向与联系方式', 'https://homepage.hit.edu.cn/', '学术科研'),
    GradPortalItem('哈工大电子邮箱', '校内邮箱 @stu.hit.edu.cn', 'https://mail.hit.edu.cn/', '学术科研'),
    GradPortalItem('今日哈工大', '校内公告、学术讲座与各学院通知', 'https://today.hit.edu.cn/', '校内服务'),
    GradPortalItem('校园信息门户', '统一门户与校内业务办理', 'https://i.hit.edu.cn/', '校内服务'),
    GradPortalItem('校长信箱 / 师生建言', '校务反馈与意见建议直通入口', 'https://i.hit.edu.cn/', '校内服务'),
    GradPortalItem('校外 VPN 通道', '校外访问校园网与学术资源', 'https://vpn.hit.edu.cn/', '校内服务'),
    GradPortalItem('后勤网上服务大厅', '报修、宿舍与校车查询', 'https://hqfw.hit.edu.cn/', '校内服务'),
    GradPortalItem('校园地图', '一校区、二校区及科学园导航', 'https://map.hit.edu.cn/', '校内服务'),
  ];

  static Future<List<GradNoticeItem>> fetchTodayHitNotices([int page = 0]) async {
    final url = '$todayHitBase/category/10${page > 0 ? '?page=$page' : ''}';
    final html = await fetchHtml(url);
    return parseTodayHit(html);
  }

  static Future<List<GradNoticeItem>> fetchGraduateSchoolNotices() async {
    final html = await fetchHtml('$hitgsBase/tzgg/list.htm');
    return parseHitgs(html);
  }

  static Future<String> fetchHtml(String url) async {
    try {
      final resp = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': desktopUa,
          'Accept': 'text/html,application/xhtml+xml',
        },
      ).timeout(const Duration(seconds: 15));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return '';
      return utf8.decode(resp.bodyBytes, allowMalformed: true);
    } catch (_) {
      return '';
    }
  }

  static List<GradNoticeItem> parseTodayHit(String html) {
    final out = <GradNoticeItem>[];
    final seen = <String>{};
    final liRe = RegExp(r'<li>\s*<div class="pull-right">([\s\S]*?)</li>', caseSensitive: false);
    for (final m in liRe.allMatches(html)) {
      final block = m.group(1) ?? '';
      final a = RegExp(r'<a href="(/article/[^"]+)"[^>]*>([\s\S]*?)</a>', caseSensitive: false)
          .firstMatch(block);
      if (a == null || seen.contains(a.group(1))) continue;
      final title = clean(a.group(2) ?? '');
      if (title.isEmpty) continue;
      seen.add(a.group(1)!);
      final href = a.group(1)!;
      final dept = RegExp(r'<a href="/department/\d+"[^>]*>([^<]+)</a>', caseSensitive: false)
          .firstMatch(block);
      final pathDate = RegExp(r'/article/(\d{4})/(\d{2})/(\d{2})/').firstMatch(href);
      final spanDate = RegExp(r'<span class="date">([^<]+)</span>', caseSensitive: false)
          .firstMatch(block);
      out.add(GradNoticeItem(
        url: '$todayHitBase$href',
        title: title,
        source: dept != null ? clean(dept.group(1) ?? '') : '今日哈工大',
        date: pathDate != null
            ? '${pathDate.group(1)}-${pathDate.group(2)}-${pathDate.group(3)}'
            : (spanDate != null ? clean(spanDate.group(1) ?? '') : ''),
      ));
    }
    return out;
  }

  static List<GradNoticeItem> parseHitgs(String html) {
    final out = <GradNoticeItem>[];
    final seen = <String>{};
    final liRe = RegExp(r'<li\b[^>]*>([\s\S]*?)</li>', caseSensitive: false);
    for (final m in liRe.allMatches(html)) {
      final block = m.group(1) ?? '';
      final link = RegExp(r'''<a\b[^>]*href=["']([^"']+\/page\.htm[^"']*)["'][^>]*>([\s\S]*?)<\/a>''',
              caseSensitive: false)
          .firstMatch(block);
      if (link == null) continue;
      final href = link.group(1)!.trim();
      final fullUrl = href.startsWith('http')
          ? href
          : hitgsBase + (href.startsWith('/') ? href : '/$href');
      final titleAttr = RegExp(r'''\btitle=["']([^"']+)["']''', caseSensitive: false)
          .firstMatch(link.group(0) ?? '');
      final title = clean(titleAttr != null ? titleAttr.group(1)! : (link.group(2) ?? ''));
      if (title.length < 4 || seen.contains(fullUrl)) continue;
      seen.add(fullUrl);
      out.add(GradNoticeItem(
        title: title,
        url: fullUrl,
        source: '研究生院',
        date: extractHitgsDate(fullUrl, block),
      ));
    }
    return out;
  }

  static String extractHitgsDate(String url, String block) {
    final urlDate = RegExp(r'/(20\d{2})/(\d{2})(\d{2})/').firstMatch(url);
    if (urlDate != null) {
      return '${urlDate.group(1)}-${urlDate.group(2)}-${urlDate.group(3)}';
    }
    final stdDate = RegExp(r'(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(block);
    if (stdDate != null) {
      final mm = stdDate.group(2)!.padLeft(2, '0');
      final dd = stdDate.group(3)!.padLeft(2, '0');
      return '${stdDate.group(1)}-$mm-$dd';
    }
    final ymMatch = RegExp(r'news_days[^>]*>\s*(20\d{2}-\d{2})\s*<', caseSensitive: false).firstMatch(block);
    final dayMatch = RegExp(r'news_year[^>]*>\s*(\d{1,2})\s*<', caseSensitive: false).firstMatch(block);
    if (ymMatch != null && dayMatch != null) {
      final dd = dayMatch.group(1)!.padLeft(2, '0');
      return '${ymMatch.group(1)}-$dd';
    }
    return '';
  }

  static String clean(String raw) {
    return raw
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
        .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
        .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>')
        .replaceAll(RegExp(r'&quot;', caseSensitive: false), '"')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
