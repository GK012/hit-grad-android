import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/json_helpers.dart';
import '../data/market_models.dart';
import '../data/models.dart';
import 'feed_fetcher.dart';

class MarketServiceError implements Exception {
  MarketServiceError(this.message);
  final String message;

  @override
  String toString() => message;
}

class MarketParseResult {
  String digestSummary = '';
  List<MarketIntelItem> items = [];
  String sourceLabel = '';
}

class _AiChatMessage {
  const _AiChatMessage(this.role, this.content);
  final String role;
  final String content;
}

class _HttpResult {
  _HttpResult(this.statusCode, this.body);
  final int statusCode;
  final String body;
}

const _maxStoredItems = 220;

class MarketIntelService {
  static String normalizeCategory(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return 'campus';
    if (s == 'urgent' ||
        s.contains('封楼') ||
        s.contains('紧急') ||
        s.contains('停水') ||
        s.contains('停电') ||
        s.contains('放假') ||
        s.contains('调课') ||
        s.contains('施工')) {
      return 'urgent';
    }
    if (s == 'grad' ||
        s.contains('硕博') ||
        s.contains('研究生') ||
        s.contains('培养') ||
        s.contains('答辩') ||
        s.contains('学位') ||
        s.contains('开题') ||
        s.contains('选课')) {
      return 'grad';
    }
    if (s == 'award' ||
        s.contains('奖助') ||
        s.contains('奖学金') ||
        s.contains('助研') ||
        s.contains('津贴') ||
        s.contains('学术') ||
        s.contains('讲座') ||
        s.contains('基金')) {
      return 'award';
    }
    if (s == 'college' || s.contains('学院') || s.contains('学部') || s.contains('研究院')) {
      return 'college';
    }
    if (s == 'routine' || s.contains('例行') || s.contains('值班') || s.contains('心理辅导')) {
      return 'routine';
    }
    return 'campus';
  }

  static String extractJsonFromAiReply(String content) {
    var cleaned = content.replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '').trim();
    final fenceMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false).firstMatch(cleaned);
    if (fenceMatch != null && fenceMatch.group(1)!.trim().isNotEmpty) {
      cleaned = fenceMatch.group(1)!.trim();
    }
    final objStart = cleaned.indexOf('{');
    final objEnd = cleaned.lastIndexOf('}');
    final arrStart = cleaned.indexOf('[');
    final arrEnd = cleaned.lastIndexOf(']');
    if (objStart >= 0 && objEnd > objStart && (arrStart < 0 || objStart < arrStart)) {
      return cleaned.substring(objStart, objEnd + 1);
    }
    if (arrStart >= 0 && arrEnd > arrStart) {
      return cleaned.substring(arrStart, arrEnd + 1);
    }
    return cleaned;
  }

  static MarketParseResult parseFeedJson(
    String rawJson, {
    String fallbackSource = '哈工大官方',
    String fallbackUrl = '',
  }) {
    final out = MarketParseResult()..sourceLabel = fallbackSource;
    final trimmed = extractJsonFromAiReply(rawJson);
    if (trimmed.isEmpty) {
      throw MarketServiceError('返回内容为空，无法解析通知数据');
    }
    dynamic parsed;
    try {
      parsed = jsonDecode(trimmed);
    } catch (_) {
      throw MarketServiceError('JSON 格式解析失败，请检查订阅源格式或模型输出');
    }

    var rawItems = <dynamic>[];
    if (parsed is List) {
      rawItems = parsed;
    } else if (parsed is Map) {
      out.digestSummary = _safeStr(parsed['digestSummary'] ?? parsed['digest'] ?? parsed['overview']);
      final srcName = _safeStr(parsed['sourceLabel'] ?? parsed['source']);
      if (srcName.isNotEmpty) out.sourceLabel = srcName;
      final listCandidate = parsed['items'] ?? parsed['posts'] ?? parsed['data'];
      if (listCandidate is List) rawItems = listCandidate;
    }

    final nowText = _formatNowShort();
    for (var i = 0; i < rawItems.length; i++) {
      final rowObj = rawItems[i];
      if (rowObj is! Map) continue;
      final r = rowObj.map((k, v) => MapEntry(k.toString(), v));
      final title = _safeStr(r['title'] ?? r['headline']);
      final summary = _safeStr(r['summary'] ?? r['content'] ?? r['desc']);
      if (title.isEmpty && summary.isEmpty) continue;
      final rawId = _safeStr(r['id']);
      final item = MarketIntelItem(
        id: rawId.isNotEmpty ? rawId : generateId('notice'),
        channel: 'campus',
        category: normalizeCategory(_safeStr(r['category'] ?? r['type'])),
        title: title.isNotEmpty ? title : summary.substring(0, summary.length >= 32 ? 32 : summary.length),
        summary: summary.isNotEmpty ? summary : title,
        highlights: _safeStringList(r['highlights'] ?? r['keyPoints']),
        tags: _safeStringList(r['tags']),
      );
      final sName = _safeStr(r['sourceName'] ?? r['source']);
      item.sourceName = sName.isNotEmpty ? sName : fallbackSource;
      final sUrl = _safeStr(r['sourceUrl'] ?? r['url'] ?? r['link']);
      item.sourceUrl = sUrl.isNotEmpty ? sUrl : fallbackUrl;
      final pub = _safeStr(r['publishedAt'] ?? r['time'] ?? r['date']);
      item.publishedAt = pub.isNotEmpty ? pub : nowText;
      final heatRaw = r['heatScore'] ?? r['score'] ?? 80;
      final heatNum = heatRaw is num ? heatRaw.toDouble() : double.tryParse(heatRaw.toString()) ?? 80;
      item.heatScore = heatNum.round().clamp(0, 100);
      item.isRoutine = item.category == 'routine';
      item.createdAt = DateTime.now().millisecondsSinceEpoch - i;
      out.items.add(item);
    }

    if (out.digestSummary.isEmpty && out.items.isNotEmpty) {
      out.digestSummary = buildAutoDigest(out.items);
    }
    return out;
  }

  static List<MarketIntelItem> mergeIntelItems(
      List<MarketIntelItem> existing, List<MarketIntelItem> incoming) {
    final existingMap = <String, MarketIntelItem>{};
    for (final e in existing) {
      final k = _dedupKey(e);
      existingMap[k] = e;
    }
    final merged = <MarketIntelItem>[];
    final seen = <String>{};
    for (final item in incoming) {
      final k = _dedupKey(item);
      if (!seen.add(k)) continue;
      final prev = existingMap[k];
      if (prev != null) {
        if (prev.favorite) item.favorite = true;
        if (item.sourceId.isEmpty && prev.sourceId.isNotEmpty) item.sourceId = prev.sourceId;
        if (item.sourceGroup.isEmpty && prev.sourceGroup.isNotEmpty) item.sourceGroup = prev.sourceGroup;
        if ((item.sourceName.isEmpty || item.sourceName == 'AI 官方原文精编') && prev.sourceName.isNotEmpty) {
          item.sourceName = prev.sourceName;
        }
        if (item.sourceUrl.isEmpty && prev.sourceUrl.isNotEmpty) item.sourceUrl = prev.sourceUrl;
        if (item.publishedAt.isEmpty && prev.publishedAt.isNotEmpty) item.publishedAt = prev.publishedAt;
      }
      merged.add(item);
    }
    for (final old in existing) {
      final k = _dedupKey(old);
      if (seen.add(k)) merged.add(old);
    }
    return merged.take(_maxStoredItems).toList();
  }

  static List<String> matchWatchKeywords(MarketIntelItem item, List<String> keywords) {
    if (keywords.isEmpty) return [];
    final haystack = [
      item.title,
      item.summary,
      item.sourceName,
      item.highlights.join(' '),
      item.tags.join(' '),
    ].join(' ').toLowerCase();
    final hits = <String>[];
    for (final kw in keywords) {
      final trimmed = kw.trim();
      if (trimmed.isNotEmpty && haystack.contains(trimmed.toLowerCase())) {
        hits.add(trimmed);
      }
    }
    return hits;
  }

  static List<String> parseKeywordsInput(String raw) {
    final parts = raw.split(RegExp(r'[,，;；\n]+'));
    final out = <String>[];
    final seen = <String>{};
    for (final p in parts) {
      final kw = p.trim();
      if (kw.isNotEmpty && seen.add(kw.toLowerCase())) out.add(kw);
    }
    return out;
  }

  // ==================== 核心 AI 能力 1：基于官方原文的精准检索问答 ====================

  static Future<OfficialSearchResult> answerOfficialQueryWithAi(
      OfficialSearchResult searchResult, MarketAiConfig config) async {
    if (!config.hasAiReady() || searchResult.citations.isEmpty) return searchResult;

    final todayStr = _formatTodayDate();
    final docs = <String>[];
    for (final c in searchResult.citations.take(6)) {
      final bodyText = (c.fullText.isNotEmpty ? c.fullText : c.snippet);
      docs.add('[${c.index}] 标题：${c.title}\n'
          '来源：${c.sourceName} | 发布日期：${c.publishedAt.isNotEmpty ? c.publishedAt : '未知'}\n'
          '正文：${bodyText.length > 1500 ? bodyText.substring(0, 1500) : bodyText}');
    }

    final sysPrompt = '你是哈尔滨工业大学（本部）研究生的官方信息精准检索助手。今天日期是 $todayStr。\n'
        '请【严格只依据】下面提供的哈工大官方网站原文回答用户问题，严禁编造或引入原文以外的校外新闻：\n'
        '1. 如果存在多个年份的同类通知（例如 2023/2024/2025 与 2026），必须优先依据发布日期最新的通知作答，并在答案中写明发布日期；\n'
        '2. 精准提取具体时间段、楼宇/地点、面向群体（硕士/博士/全校）、办理流程或注意事项，并在关键句后标注引用编号如 [1]；\n'
        '3. 如果提供的官方原文中确实没有相关最新信息，必须直接坦诚说明“在本次抓取的哈工大官方通知中暂未查到最新记录”，切勿胡编。\n\n'
        '严格只输出合法 JSON 对象（不要 Markdown 代码块）：\n'
        '{"answer":"2~4句清晰准确的直接结论（含[1]引用）","keyPoints":["⏰ 具体时间/截止","📍 涉及楼宇/范围","🎓 面向群体与注意事项"]}';

    final userMsg = '用户检索问题：${searchResult.query}\n\n哈工大官方原文如下：\n\n${docs.join('\n\n---\n\n')}';
    final aiReply = await _callChatCompletions([
      _AiChatMessage('system', sysPrompt),
      _AiChatMessage('user', userMsg),
    ], config, 45000);

    final jsonText = extractJsonFromAiReply(aiReply);
    try {
      final obj = jsonDecode(jsonText);
      if (obj is Map) {
        final ans = _safeStr(obj['answer']);
        final pts = _safeStringList(obj['keyPoints']);
        if (ans.isNotEmpty) {
          searchResult
            ..usedAi = true
            ..aiAnswer = ans
            ..keyPoints = pts.take(5).toList();
          return searchResult;
        }
      }
    } catch (_) {
    }
    final plainAns = aiReply.replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '').trim();
    if (plainAns.isNotEmpty) {
      searchResult
        ..usedAi = true
        ..aiAnswer = plainAns;
    }
    return searchResult;
  }

  // ==================== 核心 AI 能力 2：单篇官方通知 / 招聘读正文划重点 ====================

  static Future<ArticleDetailDigest> summarizeSingleArticleWithAi({
    required String title,
    required String sourceName,
    required String publishedAt,
    required String url,
    required String plainText,
    required MarketAiConfig config,
  }) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先在「筛选与 AI 设置」中填写 API Key');
    }
    final digest = ArticleDetailDigest()
      ..title = title
      ..sourceName = sourceName
      ..publishedAt = publishedAt
      ..url = url
      ..plainText = plainText;

    final inputText = (plainText.trim().length > 20 ? plainText.trim() : title);
    final clipped = inputText.length > 3600 ? inputText.substring(0, 3600) : inputText;
    const sysPrompt = '你是哈尔滨工业大学研究生的官方公文提炼助手。请严格根据下面的哈工大官方原文，提取对研究生最关键的结构化信息，不编造任何原文没有的细节。\n'
        '严格只输出合法 JSON 对象：\n'
        '{"aiSummary":"2句话核心概括","targetAudience":"面向群体（如：全体硕博/一校区师生/力学机械毕业生）","deadlineOrTime":"关键时间或截止日期（无则填未注明）","locationOrScope":"涉及楼宇/地点/系统入口（无则填未注明）","keyPoints":["要点1","要点2","要点3"]}';

    final reply = await _callChatCompletions([
      _AiChatMessage('system', sysPrompt),
      _AiChatMessage('user', '标题：$title\n来源：$sourceName | 日期：$publishedAt\n\n正文：\n$clipped'),
    ], config, 40000);

    final jsonText = extractJsonFromAiReply(reply);
    try {
      final obj = jsonDecode(jsonText);
      if (obj is Map) {
        digest
          ..aiSummary = _safeStr(obj['aiSummary'])
          ..targetAudience = _safeStr(obj['targetAudience'])
          ..deadlineOrTime = _safeStr(obj['deadlineOrTime'])
          ..locationOrScope = _safeStr(obj['locationOrScope'])
          ..keyPoints = _safeStringList(obj['keyPoints']).take(5).toList()
          ..aiGenerated = true;
        return digest;
      }
    } catch (_) {
    }
    digest.aiSummary = reply.replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '').trim();
    digest.aiGenerated = digest.aiSummary.isNotEmpty;
    return digest;
  }

  // ==================== 核心 AI 能力 3：读正文生成近期硕博要事简报 ====================

  static Future<MarketParseResult> summarizeOfficialNoticesWithAi(
      List<MarketIntelItem> rawItems, MarketAiConfig config) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先填写你的 AI API Key 与 Model ID');
    }
    final important = rawItems.where((it) => !it.isRoutine).toList();
    if (important.isEmpty) {
      throw MarketServiceError('当前暂无可提炼的官方通知，请先刷新校内官方源');
    }

    final topForBody = important.take(8).toList();
    final bodies = await Future.wait([
      for (final it in topForBody) PublicFeedFetcher.fetchArticleFullText(it.sourceUrl),
    ]);

    final blocks = <String>[];
    for (var i = 0; i < topForBody.length; i++) {
      final it = topForBody[i];
      final bodyText = bodies[i].plainText.isNotEmpty
          ? (bodies[i].plainText.length > 700 ? bodies[i].plainText.substring(0, 700) : bodies[i].plainText)
          : it.summary;
      blocks.add('[${i + 1}] (${it.sourceName} | ${it.publishedAt} | ${it.category})\n'
          '标题：${it.title}\nURL：${it.sourceUrl}\n正文摘录：$bodyText');
    }
    for (var i = 8; i < important.length && i < 20; i++) {
      final it = important[i];
      blocks.add('[${i + 1}] (${it.sourceName} | ${it.publishedAt}) ${it.title} | URL：${it.sourceUrl}');
    }

    final sysPrompt = '你是哈尔滨工业大学（本部）研究生的官方通知精编助手。今天日期是 ${_formatTodayDate()}。\n'
        '请严格依据以下哈工大官网（含正文摘录），为本部硕士/博士研究生提炼最值得立即关注的高价值通知（自动忽略与学生关系不大的水贴）：\n'
        '分类 code 只能是以下 5 种之一：urgent（封楼/停水停电/施工/放假/考场调整）、grad（硕博培养/开题/答辩/学位/选课考试）、award（奖助学金/津贴/学术报告/基金项目）、college（各学院/研究院专项通知）、campus（校级生活/图书馆/综合）。\n'
        '严格只输出合法 JSON 对象，字段：\n'
        '- digestSummary：2~3句话总结今天/近期最需要硕博生注意的事项（如有封楼时间/楼宇、答辩/奖助截止日，必须直接点明具体楼宇和时间）；\n'
        '- items：6~12 条精编条目，每条含 category, title, summary（直接提炼正文干货如封楼楼宇/具体时段/面向群体）, highlights（2~3个短标签如"🏢 正心楼及暖廊"、"⏰ 12月18日18:00-20日20:00"）, sourceName, sourceUrl（务必原样保留）, publishedAt, heatScore。';

    final userMsg =
        '${config.customPromptHint.trim().isNotEmpty ? '用户关注偏好：${config.customPromptHint.trim()}\n\n' : ''}'
        '哈工大官方最新通知与正文如下：\n\n${blocks.join('\n\n')}';

    final aiContent = await _callChatCompletions([
      _AiChatMessage('system', sysPrompt),
      _AiChatMessage('user', userMsg),
    ], config, 60000);

    final parsed = parseFeedJson(aiContent, fallbackSource: 'AI 官方原文精编');
    for (final it in parsed.items) {
      it
        ..channel = 'campus'
        ..aiSummarized = true;
    }
    return parsed;
  }

  static Future<String> summarizeJobsWithAi(
      List<HitJobItem> jobs, List<String> majorKeywords, MarketAiConfig config) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先填写你的 AI API Key 与 Model ID');
    }
    if (jobs.isEmpty) {
      throw MarketServiceError('当前暂无就业数据，请先刷新哈工大就业源');
    }
    final lines = <String>[];
    for (final j in jobs.take(32)) {
      final tag = j.kind == 'talk' ? '宣讲会' : (j.kind == 'notice' ? '公告' : '招聘');
      final badges = <String>[];
      if (j.isDefense) badges.add('国防重点');
      if (j.isCentralSoe) badges.add('央企');
      if (j.isFortune500) badges.add('世界500强');
      if (j.matchedMajors.isNotEmpty) badges.add('命中:${j.matchedMajors.join('/')}');
      lines.add('[$tag${badges.isNotEmpty ? ' · ${badges.join(',')}' : ''}] ${j.title} | ${j.summary} | 日期:${j.eventDate.isNotEmpty ? j.eventDate : j.publishDate}');
    }
    final focusScope = majorKeywords.isNotEmpty
        ? '重点关注「${majorKeywords.join('、')}」相关岗位，'
        : '面向哈工大全体硕博研究生，';
    final sysPrompt = '你是哈工大本部研究生的就业信息整理助手。请严格根据提供的哈工大就业网与今日哈工大最新招聘/宣讲会列表，'
        '$focusScope输出一份简洁、高信息密度的 4~6 行中文就业简报（纯文本，不要使用 Markdown 标题符号）：\n'
        '1) 点出最值得重点关注的 3~5 家单位/宣讲会（注明时间/地点/国防或院所属性）；\n'
        '2) 总结近期岗位趋势与投递提醒。控制在 240 字以内。';
    final reply = await _callChatCompletions([
      _AiChatMessage('system', sysPrompt),
      _AiChatMessage('user', '${majorKeywords.isNotEmpty ? '查询关键词：${majorKeywords.join('、')}\n\n' : ''}最新就业列表：\n${lines.join('\n')}'),
    ], config, 50000);
    return reply.replaceAll(RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false), '').trim();
  }

  static Future<MarketParseResult> fetchFeedFromUrl(MarketAiConfig config) async {
    final url = config.feedUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      throw MarketServiceError('请先填写有效的自定义订阅源链接（http/https）');
    }
    final headers = <String, String>{'Accept': 'application/json, text/plain, */*'};
    if (config.feedAuthHeader.trim().isNotEmpty) {
      headers['Authorization'] = config.feedAuthHeader.trim();
    }
    final resp = await _httpFetch(url, 'GET', headers, '', 20000);
    if (resp.statusCode == 0) throw MarketServiceError('无法连接订阅源，请检查网络或链接地址');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw MarketServiceError('订阅源返回异常状态码 HTTP ${resp.statusCode}');
    }
    return parseFeedJson(resp.body, fallbackSource: '自定义官方源', fallbackUrl: url);
  }

  static Future<String> testAiConnection(MarketAiConfig config) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先填写完整的 Base URL、API Key 和 Model ID');
    }
    final endpoint = normalizeChatEndpoint(config.baseUrl);
    final payload = {
      'model': config.model.trim(),
      'temperature': 0,
      'max_tokens': 24,
      'messages': [
        {'role': 'user', 'content': '请只回复 OK 两个字母。'}
      ],
    };
    final resp = await _httpFetch(
      endpoint,
      'POST',
      {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${config.apiKey.trim()}',
      },
      jsonEncode(payload),
      25000,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final detail = _extractErrorDetail(resp.body);
      throw MarketServiceError('连通测试失败（HTTP ${resp.statusCode}）${detail.isNotEmpty ? '：$detail' : ''}');
    }
    final reply = _extractChatReplyContent(resp.body);
    return reply.isNotEmpty ? reply.trim() : 'OK';
  }

  static Future<String> runCustomChatPrompt(
    String systemPrompt,
    String userPrompt,
    MarketAiConfig config,
  ) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先在「筛选与 AI 设置」中填写 API Key');
    }
    return _callChatCompletions([
      _AiChatMessage('system', systemPrompt),
      _AiChatMessage('user', userPrompt),
    ], config, 35000);
  }

  static String normalizeChatEndpoint(String baseUrl) {
    final clean = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.endsWith('/chat/completions')) return clean;
    return '$clean/chat/completions';
  }

  static Future<String> _callChatCompletions(
      List<_AiChatMessage> messages, MarketAiConfig config, int timeoutMs) async {
    final endpoint = normalizeChatEndpoint(config.baseUrl);
    final payload = {
      'model': config.model.trim(),
      'temperature': 0.15,
      'messages': [
        for (final m in messages) {'role': m.role, 'content': m.content}
      ],
    };
    final resp = await _httpFetch(
      endpoint,
      'POST',
      {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${config.apiKey.trim()}',
      },
      jsonEncode(payload),
      timeoutMs,
    );
    if (resp.statusCode == 0) {
      throw MarketServiceError('连接 AI 接口失败，请检查 Base URL 与手机网络');
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw MarketServiceError('AI 鉴权失败（HTTP ${resp.statusCode}），请检查 API Key 或 Model ID 是否有效');
    }
    if (resp.statusCode == 429) {
      throw MarketServiceError('AI 接口触发频率或额度限制（HTTP 429），请稍后重试');
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final detail = _extractErrorDetail(resp.body);
      throw MarketServiceError('AI 请求失败（HTTP ${resp.statusCode}）${detail.isNotEmpty ? '：$detail' : ''}');
    }
    final aiContent = _extractChatReplyContent(resp.body);
    if (aiContent.isEmpty) {
      throw MarketServiceError('AI 返回内容为空，请确认 Model ID 与接口兼容 OpenAI 格式');
    }
    return aiContent;
  }

  static String _extractChatReplyContent(String rawBody) {
    try {
      final obj = jsonDecode(rawBody);
      if (obj is Map) {
        final choices = obj['choices'];
        if (choices is List && choices.isNotEmpty) {
          final first = choices[0];
          if (first is Map) {
            final msg = first['message'];
            if (msg is Map) return _safeStr(msg['content']);
          }
        }
      }
    } catch (_) {
    }
    return '';
  }

  static String _extractErrorDetail(String rawBody) {
    try {
      final obj = jsonDecode(rawBody);
      if (obj is Map) {
        final err = obj['error'];
        if (err is Map) {
          final msg = _safeStr(err['message']);
          if (msg.isNotEmpty) return msg.substring(0, msg.length > 120 ? 120 : msg.length);
        }
        final msgTop = _safeStr(obj['message']);
        return msgTop.substring(0, msgTop.length > 120 ? 120 : msgTop.length);
      }
    } catch (_) {
    }
    return rawBody.trim().substring(0, rawBody.trim().length > 80 ? 80 : rawBody.trim().length);
  }

  static Future<_HttpResult> _httpFetch(
      String url, String method, Map<String, String> headers, String body, int timeoutMs) async {
    try {
      final uri = Uri.parse(url);
      final resp = method == 'POST'
          ? await http.post(uri, headers: headers, body: body).timeout(Duration(milliseconds: timeoutMs))
          : await http.get(uri, headers: headers).timeout(Duration(milliseconds: timeoutMs));
      return _HttpResult(resp.statusCode, utf8.decode(resp.bodyBytes, allowMalformed: true));
    } catch (_) {
      return _HttpResult(0, '');
    }
  }

  static String _dedupKey(MarketIntelItem item) {
    final normTitle = item.title.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    return normTitle.isNotEmpty ? normTitle : item.sourceUrl;
  }

  static String buildAutoDigest(List<MarketIntelItem> items) {
    var urgent = 0;
    var grad = 0;
    var award = 0;
    var college = 0;
    for (final it in items) {
      if (it.category == 'urgent') {
        urgent++;
      } else if (it.category == 'grad') {
        grad++;
      } else if (it.category == 'award') {
        award++;
      } else if (it.category == 'college') {
        college++;
      }
    }
    final parts = <String>[];
    if (urgent > 0) parts.add('封楼/紧急 $urgent 条');
    if (grad > 0) parts.add('硕博培养 $grad 条');
    if (award > 0) parts.add('奖助/学术 $award 条');
    if (college > 0) parts.add('学院/院所 $college 条');
    return '本次共提炼 ${items.length} 条哈工大官方通知${parts.isNotEmpty ? '（${parts.join(' · ')}）' : ''}。';
  }

  static String _safeStr(Object? v) => v == null ? '' : v.toString().trim();

  static List<String> _safeStringList(Object? v) => asStringList(v);

  static String _formatTodayDate() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String _formatNowShort() {
    final d = DateTime.now();
    return '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
