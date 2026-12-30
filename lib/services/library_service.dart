import 'dart:convert';

import 'package:http/http.dart' as http;

class LibraryLine {
  const LibraryLine({
    required this.title,
    required this.detail,
    this.url = '',
  });

  final String title;
  final String detail;
  final String url;
}

class LibraryPortalLink {
  const LibraryPortalLink({
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String title;
  final String subtitle;
  final String url;
}

class HitLibraryService {
  static const siteUrl = 'https://lib.hit.edu.cn/';
  static const opacSearchUrl = 'https://opac.lib.hit.edu.cn/space/searchList';
  static const myLibraryUrl = 'https://opac.lib.hit.edu.cn/space/login';
  static const seatBookingUrl = 'http://ic.lib.hit.edu.cn/';
  static const hoursUrl = 'https://lib.hit.edu.cn/14763/list.htm';
  static const noticesUrl = 'https://lib.hit.edu.cn/14793/list.htm';
  static const databasesUrl = 'https://lib.hit.edu.cn/14782/list.htm';

  static const guideLinks = <LibraryPortalLink>[
    LibraryPortalLink(
      title: '馆藏布局',
      subtitle: '各校区阅览室与书库楼层分布',
      url: 'https://lib.hit.edu.cn/14765/list.htm',
    ),
    LibraryPortalLink(
      title: '借阅服务',
      subtitle: '硕博借书册数、借期与续借规则',
      url: 'https://lib.hit.edu.cn/14746/list.htm',
    ),
    LibraryPortalLink(
      title: '空间设施介绍',
      subtitle: '研讨间、静音舱与自习区预约说明',
      url: 'https://lib.hit.edu.cn/kjssjs/list.htm',
    ),
    LibraryPortalLink(
      title: '学术数据库导航',
      subtitle: 'IEEE / Elsevier / CNKI / Web of Science',
      url: 'https://lib.hit.edu.cn/14782/list.htm',
    ),
    LibraryPortalLink(
      title: '图书馆官网首页',
      subtitle: '访问 lib.hit.edu.cn 全部服务',
      url: 'https://lib.hit.edu.cn/',
    ),
  ];

  static String buildSearchUrl(String keyword) =>
      '$opacSearchUrl?strSearchType=keyword&strText=${Uri.encodeComponent(keyword.trim())}';

  static String cleanHtml(String value) {
    return value
        .replaceAll(RegExp(r'</p>|<br\s*/?>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#160;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<LibraryLine> parseBenbuHours(String html) {
    var scope = html;
    final parts = html.split('class="wp_articlecontent">');
    if (parts.length > 1) {
      final after = parts[1];
      final endIdx = after.indexOf('</div>');
      scope = endIdx > 0 ? after.substring(0, endIdx) : after;
    }
    final out = <LibraryLine>[];
    for (final tr in RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false).allMatches(scope)) {
      final tds = RegExp(r'<td\b[^>]*>([\s\S]*?)</td>', caseSensitive: false)
          .allMatches(tr.group(1)!)
          .map((m) => cleanHtml(m.group(1)!))
          .toList();
      if (tds.length < 3) continue;
      final c0 = tds[0];
      final c1 = tds[1];
      final c2 = tds[2];
      if (!RegExp(r'\d+[:：]\d+').hasMatch(c2)) continue;
      final title = c1.isNotEmpty ? '$c0 · $c1' : c0;
      if (title.isNotEmpty) {
        out.add(LibraryLine(title: title, detail: c2));
      }
    }
    return out;
  }

  static List<LibraryLine> parseBenbuNotices(String html) {
    final re = RegExp(
      r'''<a\b[^>]*\bhref=['"]/(\d{4})/(\d{4})/(c\d+a\d+)/page\.htm['"][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );
    final seen = <String>{};
    final out = <LibraryLine>[];
    for (final m in re.allMatches(html)) {
      if (out.length >= 20) break;
      final code = m.group(3)!;
      if (!code.startsWith('c14793a')) continue;
      final y = m.group(1)!;
      final md = m.group(2)!;
      final url = '$siteUrl$y/$md/$code/page.htm';
      if (!seen.add(url)) continue;
      final rawInner = m.group(4)!.trim();
      String titleSeg;
      if (rawInner.toLowerCase().startsWith('<span')) {
        final end = rawInner.toLowerCase().indexOf('</span>');
        titleSeg = end > 0 ? rawInner.substring(0, end) : rawInner;
      } else {
        titleSeg = rawInner.split(RegExp(r'<span\b', caseSensitive: false)).first;
      }
      final title = cleanHtml(titleSeg);
      if (title.isEmpty) continue;
      final date = '$y-${md.substring(0, 2)}-${md.substring(2)}';
      out.add(LibraryLine(title: title, detail: date, url: url));
    }
    return out;
  }

  static Future<String> _fetchHtml(String url) async {
    try {
      final resp = await http.get(
        Uri.parse(url),
        headers: const {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          'Cache-Control': 'no-cache',
        },
      ).timeout(const Duration(seconds: 9));
      if (resp.statusCode == 200) {
        return utf8.decode(resp.bodyBytes, allowMalformed: true);
      }
    } catch (_) {}
    return '';
  }

  static Future<List<LibraryLine>> fetchBenbuHours({bool demoMode = false}) async {
    if (demoMode) return demoHours();
    final html = await _fetchHtml(hoursUrl);
    return html.isEmpty ? const [] : parseBenbuHours(html);
  }

  static Future<List<LibraryLine>> fetchBenbuNotices({bool demoMode = false}) async {
    if (demoMode) return demoNotices();
    final html = await _fetchHtml(noticesUrl);
    return html.isEmpty ? const [] : parseBenbuNotices(html);
  }

  static List<LibraryLine> demoHours() => const [
        LibraryLine(title: '一校区 · 自习区', detail: '07:30–22:30'),
        LibraryLine(title: '一校区 · 图书借阅区', detail: '08:00–22:00'),
        LibraryLine(title: '二校区 · 自习与借阅', detail: '07:30–22:30'),
        LibraryLine(title: '建筑分馆 · 阅览区', detail: '08:00–22:00'),
      ];

  static List<LibraryLine> demoNotices() => const [
        LibraryLine(title: '【示例】图书馆关于春秋学期延长自习区开放时间的通知', detail: '2026-12-26'),
        LibraryLine(title: '【示例】IEEE / Elsevier / CNKI 校外访问与 VPN 使用指南', detail: '2026-12-20'),
        LibraryLine(title: '【示例】学位论文提交与查新预约服务安排', detail: '2026-12-12'),
      ];
}
