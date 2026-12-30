import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/json_helpers.dart';
import '../data/market_models.dart';
import 'market_service.dart';

class HitPersonBrief {
  String id = '';
  String name = '';
  String department = '';
  String title = '';
  String homepageUrl = '';
  String email = '';
  String summary = '';
}

class HitPersonDetail {
  String id = '';
  String name = '';
  String department = '';
  String title = '';
  String homepageUrl = '';
  String email = '';
  String phone = '';
  String address = '';
  String researchDirection = '';
  String bioText = '';
}

class HitPersonAiReport {
  String oneLineTag = '';
  List<String> researchFocus = [];
  String studentAdvice = '';
  bool aiGenerated = false;
  String modelName = '';
}

class HitWebCitation {
  String title = '';
  String url = '';
  String source = '';
  String dateText = '';
  String snippet = '';
}

class HitWebIntelReport {
  String backgroundSummary = '';
  List<String> latestUpdates = [];
  String reputationSummary = '';
  String overallAdvice = '';
  List<HitWebCitation> citations = [];
  bool aiGenerated = false;
  String modelName = '';
}

class HitPeopleService {
  static const _headers = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    'Accept': 'application/json, text/html, */*',
    'Referer': 'https://homepage.hit.edu.cn/',
  };

  /// 还原哈工大教师主页的倒序邮箱（如 nc.ude.tih@gnahzcz -> zczhang@hit.edu.cn）
  static String decodeReversedEmail(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '';
    if (s.contains('@hit.edu.cn') || s.contains('@stu.hit.edu.cn')) return s;
    final reversed = s.split('').reversed.join();
    if (reversed.contains('@') && reversed.contains('.')) {
      return reversed;
    }
    return s;
  }

  static Future<List<HitPersonBrief>> searchByName(String keyword) async {
    final q = keyword.trim();
    if (q.isEmpty) return [];
    final uri = Uri.parse('https://homepage.hit.edu.cn/web/findTeachersByName.do');
    final resp = await http
        .post(uri, headers: {
          ..._headers,
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        }, body: {
          'userName': q,
          'name': q,
        })
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('教师主页检索失败（HTTP ${resp.statusCode}）');
    }
    return parseSearchResponse(utf8.decode(resp.bodyBytes, allowMalformed: true));
  }

  static List<HitPersonBrief> parseSearchResponse(String raw) {
    final out = <HitPersonBrief>[];
    try {
      final decoded = jsonDecode(raw);
      final list = decoded is List
          ? decoded
          : (decoded is Map ? (decoded['rows'] ?? decoded['data'] ?? decoded['list'] ?? []) : []);
      if (list is List) {
        for (final row in list) {
          if (row is! Map) continue;
          final m = asMap(row);
          final id = asString(m['id'], asString(m['userId'], asString(m['url'])));
          final name = asString(m['name'], asString(m['userName'], asString(m['teacherName'])));
          if (name.isEmpty) continue;
          final rawUrl = asString(m['url'], asString(m['homepageUrl']));
          final fullUrl = rawUrl.startsWith('http')
              ? rawUrl
              : (rawUrl.isNotEmpty
                  ? 'https://homepage.hit.edu.cn/${rawUrl.replaceFirst(RegExp(r'^/+'), '')}'
                  : 'https://homepage.hit.edu.cn/search?q=${Uri.encodeComponent(name)}');
          out.add(HitPersonBrief()
            ..id = id.isNotEmpty ? id : name
            ..name = name
            ..department = asString(m['department'], asString(m['deptName'], asString(m['college'])))
            ..title = asString(m['title'], asString(m['jobTitle']))
            ..homepageUrl = fullUrl
            ..email = decodeReversedEmail(asString(m['email'], asString(m['emailText'])))
            ..summary = asString(m['research'], asString(m['direction'])));
        }
      }
    } catch (_) {
    }
    return out;
  }

  static Future<HitPersonDetail> fetchDetail(HitPersonBrief brief) async {
    final d = HitPersonDetail()
      ..id = brief.id
      ..name = brief.name
      ..department = brief.department
      ..title = brief.title
      ..homepageUrl = brief.homepageUrl
      ..email = brief.email
      ..researchDirection = brief.summary;
    if (!brief.homepageUrl.startsWith('http')) return d;
    try {
      final resp = await http
          .get(Uri.parse(brief.homepageUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final html = utf8.decode(resp.bodyBytes, allowMalformed: true);
        final emailMatch = RegExp(r'EmailText\s*[:=]\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(html);
        if (emailMatch != null && d.email.isEmpty) {
          d.email = decodeReversedEmail(emailMatch.group(1)!);
        }
        final plain = html
            .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
            .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
            .replaceAll(RegExp(r'<[^>]+>'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        d.bioText = plain.length > 2600 ? plain.substring(0, 2600) : plain;
      }
    } catch (_) {
    }
    return d;
  }

  static Future<HitPersonAiReport> summarizePerson(HitPersonDetail detail, MarketAiConfig config) async {
    if (!config.hasAiReady()) {
      return HitPersonAiReport()
        ..oneLineTag = [detail.department, detail.title].where((s) => s.isNotEmpty).join(' · ')
        ..researchFocus = detail.researchDirection.isNotEmpty ? [detail.researchDirection] : ['请在主页查看完整研究方向']
        ..studentAdvice = '未配置 BYOK AI Key，已展示官方公开主页核心字段；在“校内→AI配置”填入 Key 后可解锁一键结构化分析。'
        ..aiGenerated = false;
    }
    final prompt = '请基于以下哈尔滨工业大学公开教师主页文本，用 JSON 输出客观摘要（不要编造任何未出现事实）：'
        '{"oneLineTag":"一句话身份标签","researchFocus":["方向1","方向2"],"studentAdvice":"给硕博联系/选课/组会参考建议"}\n'
        '姓名：${detail.name}\n院系：${detail.department}\n职称：${detail.title}\n主页正文：\n${detail.bioText}';
    final raw = await MarketIntelService.runCustomChatPrompt(
      '你是严谨的高校学术资料整理助手，只输出合法 JSON。',
      prompt,
      config,
    );
    final cleaned = MarketIntelService.extractJsonFromAiReply(raw);
    try {
      final m = asMap(jsonDecode(cleaned));
      return HitPersonAiReport()
        ..oneLineTag = asString(m['oneLineTag'], detail.department)
        ..researchFocus = asStringList(m['researchFocus'])
        ..studentAdvice = asString(m['studentAdvice'])
        ..aiGenerated = true
        ..modelName = config.model;
    } catch (_) {
      return HitPersonAiReport()
        ..oneLineTag = detail.department
        ..researchFocus = [raw.length > 200 ? raw.substring(0, 200) : raw]
        ..aiGenerated = true
        ..modelName = config.model;
    }
  }

  static Future<HitWebIntelReport> fetchWebIntel(HitPersonDetail detail, MarketAiConfig config) async {
    final citations = <HitWebCitation>[];
    final queries = [
      ('今日哈工大', 'https://today.hit.edu.cn/search?keyword=${Uri.encodeComponent(detail.name)}'),
      ('公开背景与动态', 'https://www.so.com/s?q=${Uri.encodeComponent('哈尔滨工业大学 ${detail.name} ${detail.department}')}'),
      ('公开讨论与评价', 'https://www.so.com/s?q=${Uri.encodeComponent('哈工大 ${detail.name} 导师 评价 课题组')}'),
    ];

    for (final q in queries) {
      try {
        final resp = await http.get(Uri.parse(q.$2), headers: _headers).timeout(const Duration(seconds: 10));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final html = utf8.decode(resp.bodyBytes, allowMalformed: true);
          if (q.$1 == '今日哈工大') {
            final matches = RegExp(r'<a[^>]+href="(/article/[^"]+)"[^>]*>([^<]{4,90})</a>', caseSensitive: false)
                .allMatches(html);
            for (final m in matches.take(4)) {
              citations.add(HitWebCitation()
                ..title = m.group(2)!.trim()
                ..url = 'https://today.hit.edu.cn${m.group(1)!}'
                ..source = '今日哈工大');
            }
          } else {
            final matches = RegExp(
                    r'<h3[^>]*class="res-title"[^>]*>[\s\S]*?<a[^>]+href="([^"]+)"[^>]*>([\s\S]*?)</a>',
                    caseSensitive: false)
                .allMatches(html);
            for (final m in matches.take(4)) {
              final title = m.group(2)!.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
              if (title.isEmpty) continue;
              citations.add(HitWebCitation()
                ..title = title
                ..url = m.group(1)!
                ..source = q.$1);
            }
          }
        }
      } catch (_) {
      }
    }

    if (!config.hasAiReady() || citations.isEmpty) {
      return HitWebIntelReport()
        ..backgroundSummary = citations.isEmpty
            ? '暂未检索到更多公开网页记录，建议直接点击下方入口查看教师官方主页。'
            : '已从今日哈工大及公开搜索检索到 ${citations.length} 条相关线索，请点击下方来源核验原文。'
        ..reputationSummary = config.hasAiReady()
            ? '公开检索条目不足，暂无足够评价样本。'
            : '配置 BYOK AI Key 后，将自动基于上述公开来源生成带引用编号的背景、动态与风评客观归纳。'
        ..citations = citations
        ..aiGenerated = false;
    }

    final srcText = [
      for (var i = 0; i < citations.length; i++) '[${i + 1}] (${citations[i].source}) ${citations[i].title}'
    ].join('\n');
    final raw = await MarketIntelService.runCustomChatPrompt(
      '你是客观中立的高校公开信息归纳助手。严格依据提供的公开检索标题归纳，不编造、不夸大，每条结论用[编号]标注来源，仅输出合法JSON。',
      '对象：哈尔滨工业大学 ${detail.name}（${detail.department}）\n公开来源：\n$srcText\n'
          '输出JSON：{"backgroundSummary":"背景概述","latestUpdates":["动态1"],"reputationSummary":"公开评价/风评客观总结（若样本不足请明确说明）","overallAdvice":"给研究生的实用建议"}',
      config,
    );
    try {
      final m = asMap(jsonDecode(MarketIntelService.extractJsonFromAiReply(raw)));
      return HitWebIntelReport()
        ..backgroundSummary = asString(m['backgroundSummary'])
        ..latestUpdates = asStringList(m['latestUpdates'])
        ..reputationSummary = asString(m['reputationSummary'])
        ..overallAdvice = asString(m['overallAdvice'])
        ..citations = citations
        ..aiGenerated = true
        ..modelName = config.model;
    } catch (_) {
      return HitWebIntelReport()
        ..backgroundSummary = raw
        ..citations = citations
        ..aiGenerated = true
        ..modelName = config.model;
    }
  }
}
