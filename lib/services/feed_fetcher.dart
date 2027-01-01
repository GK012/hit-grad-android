import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/market_models.dart';
import '../data/models.dart';
import 'notice_service.dart';

const jobBase = 'https://job.hit.edu.cn';
const _todayBase = 'https://today.hit.edu.cn';
const _hitNewsBase = 'https://news.hit.edu.cn';
const _maxConcurrentSources = 6;

class RealtimeFetchReport {
  List<MarketIntelItem> items = [];
  List<String> succeededSources = [];
  int failedCount = 0;
  int routineCount = 0;
}

class JobFetchReport {
  List<HitJobItem> items = [];
  List<String> succeededSources = [];
  int failedCount = 0;
}

class ArticleTextResult {
  String url = '';
  String title = '';
  String publishedAt = '';
  String plainText = '';
}

class _HttpResp {
  _HttpResp(this.statusCode, this.body);
  int statusCode;
  String body;
}

class _ScoredSearchCandidate {
  _ScoredSearchCandidate(this.item);
  MarketIntelItem item;
  int score = 0;
  String fullText = '';
  String snippet = '';
}

class PublicFeedFetcher {
  // ==================== 栏一：哈工大全部官方网站并发抓取（限流 6 并发） ====================

  static Future<RealtimeFetchReport> fetchOfficialCampusSources(MarketAiConfig config) async {
    final report = RealtimeFetchReport();
    final enabledDefs = <PublicSourceDef>[
      for (final def in builtinPublicSources)
        if (config.isSourceEnabled(def.id)) def,
    ];
    final customUrls = <String>[
      for (final u in config.customRssUrls)
        if (u.trim().startsWith('http://') || u.trim().startsWith('https://')) u.trim(),
    ];

    final all = <MarketIntelItem>[];
    final seen = <String>{};

    for (var offset = 0; offset < enabledDefs.length; offset += _maxConcurrentSources) {
      final chunk = enabledDefs.skip(offset).take(_maxConcurrentSources).toList();
      final tasks = <Future<List<MarketIntelItem>>>[];
      for (final def in chunk) {
        tasks.add(_fetchSingleOfficialSource(def));
      }
      final batches = await Future.wait(tasks);
      for (var j = 0; j < batches.length; j++) {
        final list = batches[j];
        if (list.isNotEmpty) {
          report.succeededSources.add(chunk[j].name);
          _appendUniqueItems(list, all, seen);
        } else {
          report.failedCount++;
        }
      }
    }

    if (customUrls.isNotEmpty) {
      final customTasks = <Future<List<MarketIntelItem>>>[
        for (final u in customUrls) _fetchCustomOfficialOrRss(u),
      ];
      final customBatches = await Future.wait(customTasks);
      for (var i = 0; i < customBatches.length; i++) {
        if (customBatches[i].isNotEmpty) {
          report.succeededSources.add('自定义源 · ${_extractHost(customUrls[i])}');
          _appendUniqueItems(customBatches[i], all, seen);
        } else {
          report.failedCount++;
        }
      }
    }

    all.sort((a, b) {
      final ra = a.isRoutine ? 1 : 0;
      final rb = b.isRoutine ? 1 : 0;
      if (ra != rb) return ra - rb;
      final da = _sortableDateKey(a.publishedAt);
      final db = _sortableDateKey(b.publishedAt);
      if (da != db) return db.compareTo(da);
      if (a.heatScore != b.heatScore) return b.heatScore - a.heatScore;
      return b.createdAt.compareTo(a.createdAt);
    });

    report.routineCount = all.where((e) => e.isRoutine).length;
    report.items = all;
    return report;
  }

  static void _appendUniqueItems(List<MarketIntelItem> list, List<MarketIntelItem> target, Set<String> seen) {
    for (final it in list) {
      final key = _normTitleKey(it.title);
      if (key.isNotEmpty && seen.add(key)) {
        target.add(it);
      }
    }
  }

  static Future<List<MarketIntelItem>> _fetchSingleOfficialSource(PublicSourceDef def) async {
    try {
      if (def.id == 'today_hit_notice') {
        final pages = await Future.wait([
          GradNoticeService.fetchTodayHitNotices(0),
          GradNoticeService.fetchTodayHitNotices(1),
          GradNoticeService.fetchTodayHitNotices(2),
        ]);
        final merged = <GradNoticeItem>[];
        for (final p in pages) {
          merged.addAll(p);
        }
        return _noticesToOfficialItems(merged.take(48).toList(), def);
      }

      if (def.kind == 'today_category' || def.kind == 'today_taxonomy') {
        final resp = await _httpGet(def.url, 8000);
        if (resp.statusCode < 200 || resp.statusCode >= 300) return [];
        final parsed = parseTodayHitAnyPage(resp.body, def.name);
        return _noticesToOfficialItems(parsed.take(14).toList(), def);
      }

      if (def.kind == 'hitgs_list') {
        final tasks = <Future<_HttpResp>>[_httpGet(def.url, 8500)];
        if (def.fallbackUrl.isNotEmpty) tasks.add(_httpGet(def.fallbackUrl, 8500));
        final resps = await Future.wait(tasks);
        final combined = <GradNoticeItem>[];
        if (resps[0].statusCode >= 200 && resps[0].statusCode < 300) {
          final primary = GradNoticeService.parseHitgs(resps[0].body);
          for (final n in primary.take(12)) {
            n.source = def.name;
            combined.add(n);
          }
        }
        if (resps.length > 1 && resps[1].statusCode >= 200 && resps[1].statusCode < 300) {
          final fallback = parseTodayHitAnyPage(resps[1].body, def.name);
          combined.addAll(fallback.take(10));
        }
        return _noticesToOfficialItems(combined, def);
      }

      if (def.kind == 'hit_news') {
        final resp = await _httpGet(def.url, 8000);
        if (resp.statusCode < 200 || resp.statusCode >= 300) return [];
        return parseHitOfficialWebPlusHtml(resp.body, def, 10);
      }

      final reqs = <Future<_HttpResp>>[_httpGet(def.url, 8500)];
      if (def.fallbackUrl.isNotEmpty) reqs.add(_httpGet(def.fallbackUrl, 8500));
      final resps = await Future.wait(reqs);
      final out = <MarketIntelItem>[];
      final seenLocal = <String>{};

      if (resps[0].statusCode >= 200 && resps[0].statusCode < 300) {
        final directItems = parseHitOfficialWebPlusHtml(resps[0].body, def, 10);
        _appendUniqueItems(directItems, out, seenLocal);
      }
      if (resps.length > 1 && resps[1].statusCode >= 200 && resps[1].statusCode < 300) {
        final taxNotices = parseTodayHitAnyPage(resps[1].body, def.name);
        final taxItems = _noticesToOfficialItems(taxNotices.take(10).toList(), def);
        _appendUniqueItems(taxItems, out, seenLocal);
      }
      return out.take(14).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<MarketIntelItem>> _fetchCustomOfficialOrRss(String url) async {
    try {
      final resp = await _httpGet(url, 8500);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return [];
      final trimmed = resp.body.trim();
      final host = _extractHost(url);
      if (trimmed.startsWith('<?xml') || trimmed.contains('<rss') || trimmed.contains('<feed')) {
        return parseRssOrAtomXml(resp.body, '自定义 · $host', 'campus')
            .take(10)
            .toList();
      }
      final def = PublicSourceDef(
        'custom_${_hashStr(url)}',
        '自定义 · $host',
        'college',
        'webplus_site',
        url,
        'campus',
        true,
      );
      return parseHitOfficialWebPlusHtml(resp.body, def, 12);
    } catch (_) {
      return [];
    }
  }

  // ==================== 校内全站精准检索 ====================

  static List<String> extractSearchKeywords(String query) {
    final clean = query.trim().replaceAll(RegExp(r'[？?！!，,。；;、（）()【】\[\]]+'), ' ');
    if (clean.isEmpty) return [];
    final out = <String>[];
    final seen = <String>{};
    void add(String kw) {
      final t = kw.trim();
      if (t.length >= 2 && seen.add(t)) out.add(t);
    }

    for (final p in clean.split(RegExp(r'\s+'))) {
      final t = p.trim();
      if (t.length >= 2 && t.length <= 12) add(t);
    }

    const domainTerms = <String>[
      '正心楼', '诚意楼', '致知楼', '格物楼', '理学楼', '主楼', '新技术楼', '科学园', '活动中心', '一校区', '二校区',
      '封楼', '封闭', '暖廊', '停水', '停电', '停暖', '施工', '校车', '放假', '寒假', '暑假', '调课', '教室',
      '考研', '初试', '复试', '四六级', '选课', '成绩', '缓考', '补考',
      '硕士', '博士', '硕博', '研究生', '开题', '中期', '预答辩', '答辩', '盲审', '学位', '毕业', '培养方案', '延期',
      '奖学金', '助学金', '助研', '助教', '津贴', '评优', '公派', '出国', '联培',
      '力学', '机械', '航天', '机电', '材料', '能源', '电气', '电信', '仪器', '计算', '数学', '物理', '土木', '环境', '建筑', '交通', '化工',
      '招聘', '宣讲', '就业', '实习', '研究所', '研究院', '郑州', '重庆', '苏州', '北京',
    ];
    for (final term in domainTerms) {
      if (clean.contains(term)) add(term);
    }

    if (out.isEmpty) add(clean);
    return out.take(6).toList();
  }

  static Future<OfficialSearchResult> searchHitOfficial(
    String query,
    List<MarketIntelItem> cachedNotices,
    List<HitJobItem> cachedJobs,
  ) async {
    final result = OfficialSearchResult()
      ..query = query.trim()
      ..searchedAt = DateTime.now().millisecondsSinceEpoch;
    if (result.query.isEmpty) {
      result.statusNote = '请输入要检索的校内关键词，如“正心楼封楼”“硕博答辩”。';
      return result;
    }

    final keywords = extractSearchKeywords(result.query);
    final searchTasks = <Future<List<GradNoticeItem>>>[];

    final remoteQueries = <String>[];
    if (result.query.length <= 10) remoteQueries.add(result.query);
    for (final kw in keywords) {
      if (remoteQueries.length < 3 && !remoteQueries.contains(kw)) remoteQueries.add(kw);
    }
    for (final q in remoteQueries) {
      searchTasks.add(_fetchTodayHitSearch(q));
    }
    searchTasks.add(GradNoticeService.fetchTodayHitNotices(0));

    final wantsJobs = _isJobOrientedQuery(result.query);
    final jobFuture = wantsJobs
        ? _fetchHitJobZpxx(keywords.isNotEmpty ? keywords[0] : result.query, false, 12)
        : Future<List<HitJobItem>>.value(<HitJobItem>[]);

    final searchBatches = await Future.wait(searchTasks);
    final liveJobs = await jobFuture;

    final poolMap = <String, MarketIntelItem>{};
    void addCandidate(MarketIntelItem it) {
      final key = it.sourceUrl.isNotEmpty ? it.sourceUrl : _normTitleKey(it.title);
      if (key.isNotEmpty && !poolMap.containsKey(key)) poolMap[key] = it;
    }

    for (final n in cachedNotices) {
      addCandidate(n);
    }
    final defaultCoreDef = builtinPublicSources[0];
    for (final batch in searchBatches) {
      final converted = _noticesToOfficialItems(batch, defaultCoreDef);
      for (final it in converted) {
        addCandidate(it);
      }
    }

    final currentYear = DateTime.now().year;
    final candidates = <_ScoredSearchCandidate>[];
    for (final it in poolMap.values) {
      final score = _scoreNoticeForQuery(it, result.query, keywords, currentYear);
      if (score > 0) {
        candidates.add(_ScoredSearchCandidate(it)..score = score);
      }
    }
    candidates.sort((a, b) {
      if (b.score != a.score) return b.score - a.score;
      return _sortableDateKey(b.item.publishedAt).compareTo(_sortableDateKey(a.item.publishedAt));
    });

    final topForBody = candidates.take(6).toList();
    if (topForBody.isNotEmpty) {
      final bodies = await Future.wait([
        for (final c in topForBody) fetchArticleFullText(c.item.sourceUrl),
      ]);
      for (var i = 0; i < topForBody.length; i++) {
        final bodyRes = bodies[i];
        if (bodyRes.plainText.isNotEmpty) {
          topForBody[i].fullText = bodyRes.plainText;
          if (topForBody[i].item.publishedAt.isEmpty && bodyRes.publishedAt.isNotEmpty) {
            topForBody[i].item.publishedAt = bodyRes.publishedAt;
          }
          final bodyBonus = _scoreBodyHits(bodyRes.plainText, result.query, keywords);
          topForBody[i].score += bodyBonus;
          topForBody[i].snippet = extractRelevantSnippet(bodyRes.plainText, keywords, 180);
          if (topForBody[i].snippet.isNotEmpty) {
            topForBody[i].item.summary = topForBody[i].snippet;
          }
        }
      }
      topForBody.sort((a, b) {
        if (b.score != a.score) return b.score - a.score;
        return _sortableDateKey(b.item.publishedAt).compareTo(_sortableDateKey(a.item.publishedAt));
      });
    }

    final finalCandidates = [
      ...topForBody,
      ...candidates.skip(6).take(9),
    ];
    for (final c in finalCandidates) {
      result.matchedNotices.add(c.item);
    }

    for (var i = 0; i < topForBody.length; i++) {
      final sc = topForBody[i];
      result.citations.add(OfficialSearchCitation()
        ..index = i + 1
        ..title = sc.item.title
        ..sourceName = sc.item.sourceName
        ..publishedAt = sc.item.publishedAt
        ..url = sc.item.sourceUrl
        ..snippet = sc.snippet.isNotEmpty ? sc.snippet : sc.item.summary
        ..fullText = sc.fullText
        ..itemType = 'notice');
    }

    final jobSeen = <String>{};
    final combinedJobs = <HitJobItem>[];
    final jobSource = [...liveJobs, ...cachedJobs];
    for (final j in jobSource) {
      final hay = '${j.title} ${j.company} ${j.industry} ${j.summary} ${j.location}'.toLowerCase();
      var matched = hay.contains(result.query.toLowerCase());
      if (!matched) {
        for (final kw in keywords) {
          if (hay.contains(kw.toLowerCase())) {
            matched = true;
            break;
          }
        }
      }
      if (matched) {
        final jk = '${j.kind}::${_normTitleKey(j.title)}';
        if (jobSeen.add(jk)) combinedJobs.add(j);
      }
    }
    result.matchedJobs = combinedJobs.take(12).toList();

    for (final job in result.matchedJobs) {
      if (result.citations.length >= 8) break;
      result.citations.add(OfficialSearchCitation()
        ..index = result.citations.length + 1
        ..title = job.title
        ..sourceName = job.sourceName
        ..publishedAt = job.eventDate.isNotEmpty ? job.eventDate : job.publishDate
        ..url = job.url
        ..snippet = job.summary
        ..fullText = '${job.title}。${job.summary}'
        ..itemType = 'job');
    }

    result.statusNote =
        '已从哈工大官方渠道匹配 ${result.matchedNotices.length} 条通知、${result.matchedJobs.length} 条就业信息'
        '${topForBody.isNotEmpty ? '（已自动读取前 ${topForBody.length} 篇原文正文）' : ''}';
    return result;
  }

  static Future<List<GradNoticeItem>> _fetchTodayHitSearch(String keyword) async {
    try {
      final url = '$_todayBase/search?keys=${Uri.encodeQueryComponent(keyword)}';
      final resp = await _httpGet(url, 8500);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return [];
      return parseTodayHitAnyPage(resp.body, '今日哈工大检索').take(12).toList();
    } catch (_) {
      return [];
    }
  }

  static bool _isJobOrientedQuery(String query) {
    return RegExp(r'招聘|宣讲|就业|岗位|秋招|春招|实习|面试|薪资|研究所|研究院|航天|力学|机械|央企|国企|选调|offer',
            caseSensitive: false)
        .hasMatch(query);
  }

  static int _scoreNoticeForQuery(MarketIntelItem item, String fullQuery, List<String> keywords, int currentYear) {
    final titleLower = item.title.toLowerCase();
    final hayLower =
        '${item.title} ${item.summary} ${item.sourceName} ${item.tags.join(' ')}'.toLowerCase();
    final qLower = fullQuery.toLowerCase();

    var hitCount = 0;
    var score = 0;
    if (titleLower.contains(qLower)) {
      score += 55;
      hitCount += keywords.length;
    } else if (hayLower.contains(qLower)) {
      score += 35;
      hitCount += keywords.length;
    }
    for (final kw in keywords) {
      final k = kw.toLowerCase();
      if (titleLower.contains(k)) {
        score += 24;
        hitCount++;
      } else if (hayLower.contains(k)) {
        score += 12;
        hitCount++;
      }
    }
    if (hitCount == 0) return 0;
    if (keywords.length >= 2 && hitCount >= 2) score += 18;

    final dateKey = _sortableDateKey(item.publishedAt);
    if (dateKey.length >= 4) {
      final yr = int.tryParse(dateKey.substring(0, 4));
      if (yr != null) {
        if (yr >= currentYear) {
          score += 75;
        } else if (yr == currentYear - 1) {
          score += 10;
        } else {
          final penalty = (currentYear - yr) * 12;
          score -= penalty > 40 ? 40 : penalty;
        }
      }
    }

    if (item.category == 'urgent') {
      score += 10;
    } else if (item.category == 'grad') {
      score += 6;
    } else if (item.isRoutine) {
      score -= 15;
    }
    return score < 1 ? 1 : score;
  }

  static int _scoreBodyHits(String bodyText, String fullQuery, List<String> keywords) {
    final lower = bodyText.toLowerCase();
    var bonus = 0;
    if (lower.contains(fullQuery.toLowerCase())) bonus += 35;
    var matchedCount = 0;
    for (final kw in keywords) {
      if (lower.contains(kw.toLowerCase())) {
        bonus += 22;
        matchedCount++;
      }
    }
    if (keywords.length >= 2 && matchedCount == keywords.length) bonus += 30;
    return bonus;
  }

  static String extractRelevantSnippet(String plainText, List<String> keywords, [int maxLen = 180]) {
    final clean = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxLen) return clean;
    var bestIdx = -1;
    final lower = clean.toLowerCase();
    for (final kw in keywords) {
      final idx = lower.indexOf(kw.toLowerCase());
      if (idx >= 0 && (bestIdx < 0 || idx < bestIdx)) bestIdx = idx;
    }
    if (bestIdx < 0) return '${clean.substring(0, maxLen)}…';
    final start = bestIdx - 36 < 0 ? 0 : bestIdx - 36;
    final end = (start + maxLen) > clean.length ? clean.length : start + maxLen;
    return '${start > 0 ? '…' : ''}${clean.substring(start, end)}${end < clean.length ? '…' : ''}';
  }

  // ==================== 官方原文正文提取器 ====================

  static Future<ArticleTextResult> fetchArticleFullText(String url) async {
    final out = ArticleTextResult()..url = url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) return out;
    try {
      final resp = await _httpGet(url, 8500);
      if (resp.statusCode < 200 || resp.statusCode >= 300 || resp.body.isEmpty) return out;
      return extractArticleBodyFromHtml(resp.body, url);
    } catch (_) {
      return out;
    }
  }

  static ArticleTextResult extractArticleBodyFromHtml(String html, String url) {
    final out = ArticleTextResult()..url = url;
    final titleMatch = RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false).firstMatch(html);
    if (titleMatch != null) {
      out.title = stripHtml(titleMatch.group(1) ?? '').split('|').first.trim();
    }

    final urlDate = RegExp(r'/(20\d{2})/(\d{2})/?(\d{2})/').firstMatch(url);
    if (urlDate != null) {
      out.publishedAt = '${urlDate.group(1)}-${urlDate.group(2)}-${urlDate.group(3)}';
    } else {
      final dMatch = RegExp(r'(20\d{2}-\d{1,2}-\d{1,2})').firstMatch(html);
      if (dMatch != null) out.publishedAt = dMatch.group(1)!;
    }

    var rawSection = _extractBalancedDiv(
      html,
      RegExp(
        r'''<div[^>]*class=["'][^"']*(?:wp_articlecontent|v_news_content|article-content|field-name-body|read-content|detail-content)[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (rawSection.length <= 40) {
      final art = RegExp(r'''<article\b[^>]*>([\s\S]*?)<\/article>''', caseSensitive: false).firstMatch(html);
      if (art != null && art.group(1)!.trim().length > 40) {
        rawSection = art.group(1)!;
      }
    }
    if (rawSection.isEmpty) {
      final bodyMatch = RegExp(r'<body\b[^>]*>([\s\S]*?)<\/body>', caseSensitive: false).firstMatch(html);
      rawSection = bodyMatch != null ? bodyMatch.group(1)! : html;
    }

    var cleaned = rawSection
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?<\/script>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?<\/style>', caseSensitive: false), ' ')
        .replaceAll(
            RegExp(r'<(?:nav|header|footer|aside)\b[^>]*>[\s\S]*?<\/(?:nav|header|footer|aside)>',
                caseSensitive: false),
            ' ')
        .replaceAll(RegExp(r'<\/(?:p|div|li|tr|h[1-6]|br)\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<br\s*\/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');

    cleaned = decodeEntities(cleaned);
    final kept = <String>[];
    for (final line in cleaned.split(RegExp(r'\r?\n'))) {
      final t = line.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.length < 2) continue;
      if (RegExp(r'^(?:跳转到主要内容|首页|菜单|返回顶部|版权所有|站内搜索|院部导航|活动预报|访问排行|打印本页|关闭窗口)$')
          .hasMatch(t)) {
        continue;
      }
      kept.add(t);
    }
    final joined = kept.join('\n');
    out.plainText = joined.length > 3000 ? '${joined.substring(0, 3000)}…' : joined;
    return out;
  }

  static String _extractBalancedDiv(String html, RegExp openPattern) {
    final openMatch = openPattern.firstMatch(html);
    if (openMatch == null) return '';
    final contentStart = openMatch.end;
    final tagRe = RegExp(r'<(\/?)div\b[^>]*>', caseSensitive: false);
    var depth = 1;
    for (final m in tagRe.allMatches(html, contentStart)) {
      if (m.group(1) == '/') {
        depth--;
        if (depth == 0) {
          return html.substring(contentStart, m.start);
        }
      } else {
        depth++;
      }
    }
    return html.substring(contentStart);
  }

  // ==================== 栏二：哈工大研究生就业专栏 ====================

  static Future<JobFetchReport> fetchHitGraduateJobs(List<String> majorKeywords, bool masterOnly) async {
    final report = JobFetchReport();
    final cleanedMajors = <String>[
      for (final kw in majorKeywords)
        if (kw.trim().isNotEmpty) kw.trim(),
    ];
    final tasks = <Future<List<HitJobItem>>>[];
    final labels = <String>[];

    labels.add('哈工大就业网 · 最新招聘');
    tasks.add(_fetchHitJobZpxx('', masterOnly, 24));

    final maxTargeted = cleanedMajors.length > 4 ? 4 : cleanedMajors.length;
    for (var i = 0; i < maxTargeted; i++) {
      final kw = cleanedMajors[i];
      labels.add('就业网定向 · $kw');
      tasks.add(_fetchHitJobZpxx(kw, masterOnly, 12));
    }

    labels.add('哈工大就业网 · 专场宣讲');
    tasks.add(_fetchHitJobTalks(20));

    labels.add('哈工大就业网 · 公告通知');
    tasks.add(_fetchHitJobNotices(12));

    labels.add('今日哈工大 · 就业与招聘');
    tasks.add(_fetchTodayHitCareerNotices());

    final batches = await Future.wait(tasks);
    final seen = <String>{};
    final combined = <HitJobItem>[];
    for (var i = 0; i < batches.length; i++) {
      final list = batches[i];
      if (list.isNotEmpty) {
        report.succeededSources.add(labels[i]);
        for (final item in list) {
          final key = '${item.kind}::${_normTitleKey(item.title)}';
          if (seen.add(key)) {
            item.matchedMajors = matchJobMajors(item, cleanedMajors);
            combined.add(item);
          }
        }
      } else {
        report.failedCount++;
      }
    }

    combined.sort((a, b) {
      final ma = a.matchedMajors.isNotEmpty ? 1 : 0;
      final mb = b.matchedMajors.isNotEmpty ? 1 : 0;
      if (ma != mb) return mb - ma;
      if (a.matchedMajors.length != b.matchedMajors.length) {
        return b.matchedMajors.length.compareTo(a.matchedMajors.length);
      }
      final da = a.eventDate.isNotEmpty ? a.eventDate : a.publishDate;
      final db = b.eventDate.isNotEmpty ? b.eventDate : b.publishDate;
      if (da != db) return db.compareTo(da);
      return (b.isDefense ? 1 : 0) - (a.isDefense ? 1 : 0);
    });

    report.items = combined;
    return report;
  }

  static List<String> matchJobMajors(HitJobItem item, List<String> activeMajors) {
    if (activeMajors.isEmpty) return [];
    final hay =
        '${item.title} ${item.company} ${item.industry} ${item.orgType} ${item.summary}'.toLowerCase();
    final hits = <String>[];
    final seen = <String>{};
    for (final kw in activeMajors) {
      final trimmed = kw.trim();
      if (trimmed.isEmpty) continue;
      for (final syn in expandMajorSynonyms(trimmed)) {
        if (hay.contains(syn.toLowerCase())) {
          if (seen.add(trimmed)) hits.add(trimmed);
          break;
        }
      }
    }
    return hits;
  }

  static List<String> expandMajorSynonyms(String keyword) {
    final k = keyword.trim().toLowerCase();
    if (k == '力学') {
      return [
        '力学', '固体力学', '流体力学', '工程力学', '有限元', '仿真', 'cae', '结构强度',
        '振动', '气动', '动力学', '航天', '航空', '飞行器', '火箭', '船舶', '兵器', '中航', '航天科工', '航天科技',
      ];
    }
    if (k == '机械') {
      return [
        '机械', '机电', '智能制造', '装备制造', '精密', '机床', '机器人', '数控', '液压',
        '传动', '轴承', '车辆', '汽车', '工业工程', '自动化', '工艺', '结构工程师', '机械工程师',
      ];
    }
    if (k == '航天') {
      return ['航天', '航空', '飞行器', '空间', '卫星', '火箭', '中航', '航发', '国防', '军工'];
    }
    if (k == '仿真' || k == 'cae') {
      return ['仿真', 'cae', '有限元', 'ansys', 'abaqus', 'fluent', 'cfd', '数值模拟', '力学'];
    }
    if (k == '科研院所') {
      return ['研究所', '研究院', '科研设计', '中国科学院', '中科院', '航天一院', '航天五院', '实验室', '设计院'];
    }
    return [keyword.trim()];
  }

  static Future<List<HitJobItem>> _fetchHitJobZpxx(String keyword, bool masterOnly, int pageSize) async {
    try {
      final payload = <String, dynamic>{
        'zpxxmc': keyword,
        'dwmc': '', 'xz': '', 'dwxz': '', 'dwhy': '',
        'sheng': '', 'shi': '', 'qu': '', 'fbsj': '',
        'bkxlyq': '', 'ssxlyq': masterOnly ? '1' : '', 'bsxlyq': masterOnly ? '1' : '',
        'zplx': '', 'dwgm': '', 'sfcxcy': '', 'sfwbqqy': '', 'sfgzwssyq': '', 'sfgfdw': '',
        'lm1': '', 'lm2': '', 'lm3': '', 'lm4': '', 'lm5': '', 'lm6': '',
        'lx': 1, 'page': 1, 'pageSize': pageSize, 'take': pageSize, 'skip': 0,
      };
      final body = 'info=${Uri.encodeComponent(jsonEncode(payload))}';
      final resp = await _httpPostForm('$jobBase/zhxy-xszyfzpt/zpxx/getZpxxList', body, 10000);
      if (resp.statusCode != 200) return [];
      return parseHitJobZpxxJson(resp.body);
    } catch (_) {
      return [];
    }
  }

  static List<HitJobItem> parseHitJobZpxxJson(String rawJson) {
    final out = <HitJobItem>[];
    try {
      final root = jsonDecode(rawJson);
      if (root is! Map || root['isSuccess'] != true) return out;
      final mod = root['module'];
      final data = mod is Map ? mod['data'] : null;
      if (data is! List) return out;
      for (var i = 0; i < data.length; i++) {
        final r = data[i];
        if (r is! Map) continue;
        final title = _safeStr(r['zpxxmc'] ?? r['dwmc']);
        if (title.isEmpty) continue;
        final rawId = _safeStr(r['zpxxid'] ?? r['id']);
        final item = HitJobItem(
          id: rawId.isNotEmpty ? 'zpxx_$rawId' : generateId('job'),
          kind: 'recruit',
          title: title,
          company: _safeStr(r['dwmc']),
          orgType: _safeStr(r['dwxz']),
          industry: _safeStr(r['dwhy']),
          location: _safeStr(r['gzdd'] ?? r['shimc'] ?? r['shengmc']),
          publishDate: _safeStr(r['fbsj'] ?? r['zpksrq']).length >= 10
              ? _safeStr(r['fbsj'] ?? r['zpksrq']).substring(0, 10)
              : _safeStr(r['fbsj'] ?? r['zpksrq']),
          isDefense: _safeStr(r['sfgfdw']) == '1',
          isCentralSoe: _safeStr(r['sfgzwssyq']) == '1',
          isFortune500: _safeStr(r['sfwbqqy']) == '1',
          url: rawId.isNotEmpty
              ? '$jobBase/zhxy-xszyfzpt/zpxx/zpxxxq?id=${Uri.encodeComponent(rawId)}'
              : '$jobBase/zhxy-xszyfzpt/zpxx?xxfl=0',
          sourceName: '哈工大就业网',
          createdAt: DateTime.now().millisecondsSinceEpoch - i * 10,
        );
        final parts = <String>[];
        if (item.company.isNotEmpty && item.company != item.title) parts.add(item.company);
        if (item.orgType.isNotEmpty) parts.add(item.orgType);
        if (item.industry.isNotEmpty) parts.add(item.industry);
        if (item.location.isNotEmpty) parts.add('地点：${item.location}');
        final endDate = _safeStr(r['zpjsrq']);
        if (endDate.isNotEmpty) parts.add('截止：$endDate');
        item.summary = parts.join(' · ');
        out.add(item);
      }
    } catch (_) {
    }
    return out;
  }

  static Future<List<HitJobItem>> _fetchHitJobTalks(int pageSize) async {
    try {
      final payload = <String, dynamic>{
        'dwmc': '', 'dwxz': '', 'dwhy': '', 'kssj': '', 'jssj': '', 'jbxs': '',
        'zphcd': '', 'xq': '', 'zplx': '', 'dwgm': '', 'sfcxcy': '',
        'sfwbqqy': '', 'sfgzwssyq': '', 'sfgfdw': '',
        'lm1': '', 'lm2': '', 'lm3': '', 'lm4': '', 'lm5': '', 'lm6': '',
        'page': 1, 'pageSize': pageSize, 'take': pageSize, 'skip': 0,
      };
      final body = 'info=${Uri.encodeComponent(jsonEncode(payload))}';
      final resp = await _httpPostForm('$jobBase/zhxy-xszyfzpt/zpxx/getZczpList', body, 10000);
      if (resp.statusCode != 200) return [];
      return parseHitJobTalksJson(resp.body);
    } catch (_) {
      return [];
    }
  }

  static List<HitJobItem> parseHitJobTalksJson(String rawJson) {
    final out = <HitJobItem>[];
    try {
      final root = jsonDecode(rawJson);
      if (root is! Map || root['isSuccess'] != true) return out;
      final mod = root['module'];
      final data = mod is Map ? mod['data'] : null;
      if (data is! List) return out;
      for (var i = 0; i < data.length; i++) {
        final r = data[i];
        if (r is! Map) continue;
        final title = _safeStr(r['zczphmc'] ?? r['dwmc']);
        if (title.isEmpty) continue;
        final rawId = _safeStr(r['zczphid'] ?? r['id']);
        final item = HitJobItem(
          id: rawId.isNotEmpty ? 'zczp_$rawId' : generateId('talk'),
          kind: 'talk',
          title: title,
          company: _safeStr(r['dwmc']),
          orgType: _safeStr(r['dwxz']),
          industry: _safeStr(r['dwhy']),
          campus: _safeStr(r['xqmc']),
          venue: _safeStr(r['zphcd']),
          eventDate: _safeStr(r['zphrq']),
          eventTime: _safeStr(r['zphjtsj']),
          publishDate: _safeStr(r['fbsj']).length >= 10
              ? _safeStr(r['fbsj']).substring(0, 10)
              : _safeStr(r['fbsj']),
          isDefense: _safeStr(r['sfgfdw']) == '1',
          isCentralSoe: _safeStr(r['sfgzwssyq']) == '1',
          isFortune500: _safeStr(r['sfwbqqy']) == '1',
          url: rawId.isNotEmpty
              ? '$jobBase/zhxy-xszyfzpt/zpxx/zczphxq?id=${Uri.encodeComponent(rawId)}'
              : '$jobBase/zhxy-xszyfzpt/zpxx?xxfl=3',
          sourceName: '哈工大专场宣讲',
          createdAt: DateTime.now().millisecondsSinceEpoch - i * 10,
        );
        item.location = item.venue.isNotEmpty ? item.venue : item.campus;
        final parts = <String>[];
        if (item.eventDate.isNotEmpty) {
          parts.add('时间：${item.eventDate}${item.eventTime.isNotEmpty ? ' ${item.eventTime}' : ''}');
        }
        if (item.venue.isNotEmpty) {
          parts.add('地点：${item.venue}');
        } else if (item.campus.isNotEmpty) {
          parts.add('校区：${item.campus}');
        }
        if (item.orgType.isNotEmpty) parts.add(item.orgType);
        item.summary = parts.join(' · ');
        out.add(item);
      }
    } catch (_) {
    }
    return out;
  }

  static Future<List<HitJobItem>> _fetchHitJobNotices(int limit) async {
    try {
      final resp = await _httpPostForm(
          '$jobBase/zhxy-xszyfzpt/listTzgg', 'pageNumber=1&pageSize=$limit', 9000);
      if (resp.statusCode != 200) return [];
      final out = <HitJobItem>[];
      final root = jsonDecode(resp.body);
      if (root is! Map) return out;
      final mod = root['module'];
      if (mod is! List) return out;
      for (var i = 0; i < mod.length && i < limit; i++) {
        final r = mod[i];
        if (r is! Map) continue;
        final title = _safeStr(r['fbxxbt']);
        if (title.isEmpty) continue;
        final rawId = _safeStr(r['id']);
        final extUrl = _safeStr(r['tzurl']);
        final item = HitJobItem(
          id: rawId.isNotEmpty ? 'tzgg_$rawId' : generateId('jnotice'),
          kind: 'notice',
          title: title,
          company: '哈工大就业指导中心',
          orgType: '就业通知',
          publishDate: _safeStr(r['fbsj']).replaceAll('/', '-'),
          url: extUrl.startsWith('http')
              ? extUrl
              : (rawId.isNotEmpty
                  ? '$jobBase/zhxy-xszyfzpt/tzgg/tzggxq?id=${Uri.encodeComponent(rawId)}'
                  : '$jobBase/zhxy-xszyfzpt/tzgg'),
          sourceName: '就业中心公告',
          createdAt: DateTime.now().millisecondsSinceEpoch - i * 10,
        );
        item.summary = '发布日期：${item.publishDate.isNotEmpty ? item.publishDate : '近期'}';
        out.add(item);
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<List<HitJobItem>> _fetchTodayHitCareerNotices() async {
    final out = <HitJobItem>[];
    try {
      final resps = await Future.wait([
        _httpGet('$_todayBase/category/14', 8000),
        _httpGet('$_todayBase/category/13', 8000),
      ]);
      final cat14 = resps[0].statusCode == 200 ? GradNoticeService.parseTodayHit(resps[0].body) : <GradNoticeItem>[];
      final cat13 = resps[1].statusCode == 200 ? GradNoticeService.parseTodayHit(resps[1].body) : <GradNoticeItem>[];
      for (final n in cat13.take(10)) {
        out.add(HitJobItem(
          id: 'today13_${_hashStr(n.url)}',
          kind: 'recruit',
          title: n.title,
          company: n.source,
          orgType: '校内/研究所公开招聘',
          publishDate: n.date,
          url: n.url,
          sourceName: '今日哈工大 · 公开招聘',
          summary: '${n.source}${n.date.isNotEmpty ? ' · ${n.date}' : ''}',
        ));
      }
      for (final n in cat14.take(8)) {
        out.add(HitJobItem(
          id: 'today14_${_hashStr(n.url)}',
          kind: 'notice',
          title: n.title,
          company: n.source,
          orgType: '就业实习动态',
          publishDate: n.date,
          url: n.url,
          sourceName: '今日哈工大 · 就业实习',
          summary: '${n.source}${n.date.isNotEmpty ? ' · ${n.date}' : ''}',
        ));
      }
    } catch (_) {
    }
    return out;
  }

  // ==================== 哈工大官网解析器 ====================

  static String classifyOfficialNotice(String title, PublicSourceDef def) {
    if (RegExp(
            r'(?:心理辅导站|二级心理|职涯辅导站|就业辅导站|预约安排|值班表|消费帮扶|脐橙|自愿认购|先进工会|优秀工会|工会积极分子|模范教职工小家|教代会.*预备会议|述职述廉大会|结对共建活动|党支部.*共建)',
            caseSensitive: false)
        .hasMatch(title)) {
      return 'routine';
    }
    if (RegExp(
            r'(?:封楼|封闭|正心楼|诚意楼|暖廊|停电|停水|停暖|施工|改造|停课|调课|放假通知|放假安排|寒假放假|暑假放假|校车|班车|考场|考研|初试|四六级|安全提示|温馨提示|教室.*占用|临时用于|作息.*调整)',
            caseSensitive: false)
        .hasMatch(title)) {
      return 'urgent';
    }
    if (RegExp(
            r'(?:奖学金|助学金|助研|助教|助管|津贴|评优|国家公派|CSC|基金|项目申报|课题|论坛|讲座|学术报告|大师讲坛|竞赛|大赛|出国|访学|博士后|春雁)',
            caseSensitive: false)
        .hasMatch(title)) {
      return 'award';
    }
    if (RegExp(
            r'(?:硕士|博士|研究生|硕博|培养方案|开题|中期检查|预答辩|答辩|盲审|学位|选课|成绩|补考|缓考|学籍|推免|复试|招生|导师|联培|工程博士|研院|考前提示)',
            caseSensitive: false)
        .hasMatch(title)) {
      return 'grad';
    }
    if (def.group == 'college' || def.defaultCategory == 'college') return 'college';
    if (def.group == 'grad') return 'grad';
    return 'campus';
  }

  static int _heatForCategory(String category) {
    switch (category) {
      case 'urgent':
        return 95;
      case 'grad':
        return 88;
      case 'award':
        return 84;
      case 'college':
        return 80;
      case 'routine':
        return 35;
      default:
        return 74;
    }
  }

  static List<GradNoticeItem> parseTodayHitAnyPage(String html, String fallbackSource) {
    final standard = GradNoticeService.parseTodayHit(html);
    if (standard.isNotEmpty) return standard;
    final out = <GradNoticeItem>[];
    final seen = <String>{};
    final re = RegExp(r'''<a\b[^>]*href=["'](\/article\/[^"']+)["'][^>]*>([\s\S]*?)<\/a>''',
        caseSensitive: false);
    for (final m in re.allMatches(html)) {
      if (out.length >= 24) break;
      final href = m.group(1)!.trim();
      final title = stripHtml(m.group(2) ?? '');
      if (title.length < 4 || !seen.add(href)) continue;
      final dMatch = RegExp(r'/article/(\d{4})/(\d{2})/(\d{2})/').firstMatch(href);
      out.add(GradNoticeItem(
        url: '$_todayBase$href',
        title: title,
        source: fallbackSource,
        date: dMatch != null ? '${dMatch.group(1)}-${dMatch.group(2)}-${dMatch.group(3)}' : '',
      ));
    }
    return out;
  }

  static List<MarketIntelItem> parseHitOfficialWebPlusHtml(
      String html, PublicSourceDef def, [int limit = 12]) {
    final origin = _extractOrigin(def.url.isNotEmpty ? def.url : _hitNewsBase);
    final byUrl = <String, MarketIntelItem>{};
    final aRe = RegExp(r'''<a\b([^>]*)href=["']([^"']*\/page\.htm[^"']*)["']([^>]*)>([\s\S]*?)<\/a>''',
        caseSensitive: false);
    final minYear = DateTime.now().year - 2;
    for (final m in aRe.allMatches(html)) {
      final attrs = '${m.group(1)} ${m.group(3)}';
      final href = m.group(2)!.trim();
      final innerText = stripHtml(m.group(4) ?? '');
      final titleAttr = RegExp(r'''\btitle=["']([^"']+)["']''', caseSensitive: false).firstMatch(attrs);
      var title = titleAttr != null ? decodeEntities(titleAttr.group(1)!).trim() : innerText;
      if (title.length > 68) {
        final spaceSplit = title.indexOf(' ', 20);
        title = spaceSplit > 12 && spaceSplit <= 68
            ? title.substring(0, spaceSplit)
            : '${title.substring(0, 66)}…';
      }
      if (title.length < 6) continue;
      if (RegExp(r'^(?:学院简介|机构简介|基本情况|学科介绍|研究方向|联系我们|历史沿革|现任领导|师资队伍|我的图书馆)$')
          .hasMatch(title)) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (origin + (href.startsWith('/') ? href : '/$href'));

      var pubDate = '';
      final urlDate = RegExp(r'/(20\d{2})/(\d{2})(\d{2})/').firstMatch(fullUrl);
      if (urlDate != null) {
        final yr = int.parse(urlDate.group(1)!);
        if (yr < minYear) continue;
        pubDate = '${urlDate.group(1)}-${urlDate.group(2)}-${urlDate.group(3)}';
      }

      final existing = byUrl[fullUrl];
      if (existing != null && existing.title.length >= title.length) continue;

      final category = classifyOfficialNotice(title, def);
      byUrl[fullUrl] = MarketIntelItem(
        id: '${def.id}_${_hashStr(fullUrl)}',
        channel: 'campus',
        category: category,
        title: title,
        sourceId: def.id,
        sourceName: def.name,
        sourceGroup: def.group,
        sourceUrl: fullUrl,
        publishedAt: pubDate.isNotEmpty ? pubDate : '最新',
        isRoutine: category == 'routine',
        heatScore: _heatForCategory(category),
        summary: '${def.name}${pubDate.isNotEmpty ? ' · 发布于 $pubDate' : ''}。点按可读取官方正文或 AI 划重点。',
        createdAt: DateTime.now().millisecondsSinceEpoch - byUrl.length * 50,
      );
    }

    final list = byUrl.values.toList()
      ..sort((a, b) => _sortableDateKey(b.publishedAt).compareTo(_sortableDateKey(a.publishedAt)));
    return list.take(limit).toList();
  }

  static List<MarketIntelItem> _noticesToOfficialItems(List<GradNoticeItem> notices, PublicSourceDef def) {
    final out = <MarketIntelItem>[];
    for (var i = 0; i < notices.length; i++) {
      final n = notices[i];
      final category = classifyOfficialNotice(n.title, def);
      final issuer = n.source.isNotEmpty ? n.source : def.name;
      out.add(MarketIntelItem(
        id: '${def.id}_${_hashStr(n.url.isNotEmpty ? n.url : n.title)}',
        channel: 'campus',
        category: category,
        title: n.title,
        sourceId: def.id,
        sourceGroup: def.group,
        sourceName: issuer == def.name ? def.name : (def.group == 'core' ? issuer : def.name),
        sourceUrl: n.url,
        publishedAt: n.date.isNotEmpty ? n.date : '最新',
        isRoutine: category == 'routine',
        heatScore: _heatForCategory(category),
        summary: '$issuer${n.date.isNotEmpty ? ' · 发布于 ${n.date}' : ''}。点按可读取官方正文或 AI 划重点。',
        createdAt: DateTime.now().millisecondsSinceEpoch - i * 100,
      ));
    }
    return out;
  }

  static List<MarketIntelItem> parseRssOrAtomXml(
    String xml,
    String sourceName,
    String defaultCategory, {
    String channel = 'campus',
    int baseHeat = 74,
  }) {
    final out = <MarketIntelItem>[];
    final isAtom = xml.contains('<entry') && !xml.contains('<item>');
    final blockRe = isAtom
        ? RegExp(r'<entry\b[^>]*>([\s\S]*?)<\/entry>', caseSensitive: false)
        : RegExp(r'<item\b[^>]*>([\s\S]*?)<\/item>', caseSensitive: false);
    for (final m in blockRe.allMatches(xml)) {
      if (out.length >= 12) break;
      final block = m.group(1) ?? '';
      final title = _extractXmlTag(block, 'title');
      if (title.length < 3) continue;
      var link = _extractXmlTag(block, 'link');
      if (link.isEmpty) {
        final hrefMatch = RegExp(r'''<link\b[^>]*href=["']([^"']+)["']''', caseSensitive: false).firstMatch(block);
        if (hrefMatch != null) link = hrefMatch.group(1)!.trim();
      }
      final descRaw = _extractXmlTag(block, isAtom ? 'summary' : 'description');
      final desc = stripHtml(descRaw.isNotEmpty ? descRaw : _extractXmlTag(block, 'content'));
      final pubDate = _extractXmlTag(block, isAtom ? 'updated' : 'pubDate');

      out.add(MarketIntelItem(
        id: 'rss_${_hashStr(link.isNotEmpty ? link : title)}',
        channel: channel,
        category: defaultCategory,
        title: title,
        summary: desc.isNotEmpty
            ? (desc.length > 120 ? '${desc.substring(0, 120)}…' : desc)
            : '$sourceName 自定义订阅更新。',
        sourceId: 'custom_rss',
        sourceName: sourceName,
        sourceGroup: 'custom',
        sourceUrl: link,
        publishedAt: pubDate.isNotEmpty ? pubDate.substring(0, pubDate.length >= 10 ? 10 : pubDate.length) : '最新',
        heatScore: baseHeat,
        createdAt: DateTime.now().millisecondsSinceEpoch - out.length * 1000,
      ));
    }
    return out;
  }

  // ==================== HTTP 与文本工具 ====================

  static Future<_HttpResp> _httpGet(String url, int timeoutMs) async {
    try {
      final resp = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': desktopUa,
          'Accept': 'application/json, application/xml, text/xml, text/html, */*',
        },
      ).timeout(Duration(milliseconds: timeoutMs));
      return _HttpResp(resp.statusCode, utf8.decode(resp.bodyBytes, allowMalformed: true));
    } catch (_) {
      return _HttpResp(0, '');
    }
  }

  static Future<_HttpResp> _httpPostForm(String url, String formBody, int timeoutMs) async {
    try {
      final resp = await http.post(
        Uri.parse(url),
        headers: {
          'User-Agent': desktopUa,
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/plain, */*',
        },
        body: formBody,
      ).timeout(Duration(milliseconds: timeoutMs));
      return _HttpResp(resp.statusCode, utf8.decode(resp.bodyBytes, allowMalformed: true));
    } catch (_) {
      return _HttpResp(0, '');
    }
  }

  static String _sortableDateKey(String publishedAt) {
    final m = RegExp(r'(20\d{2})-(\d{1,2})-(\d{1,2})').firstMatch(publishedAt);
    if (m != null) {
      final mm = m.group(2)!.padLeft(2, '0');
      final dd = m.group(3)!.padLeft(2, '0');
      return '${m.group(1)}-$mm-$dd';
    }
    return '0000-00-00';
  }

  static String _extractOrigin(String url) {
    final m = RegExp(r'^(https?://[^/]+)', caseSensitive: false).firstMatch(url);
    return m != null ? m.group(1)! : _hitNewsBase;
  }

  static String _extractXmlTag(String block, String tag) {
    final m = RegExp('<$tag\\b[^>]*>([\\s\\S]*?)</$tag>', caseSensitive: false).firstMatch(block);
    if (m == null) return '';
    var val = m.group(1)!.trim();
    final cdata = RegExp(r'^<!\[CDATA\[([\s\S]*?)\]\]>$').firstMatch(val);
    if (cdata != null) val = cdata.group(1)!.trim();
    return decodeEntities(val).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String stripHtml(String raw) {
    return decodeEntities(raw.replaceAll(RegExp(r'<[^>]+>'), ''))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String decodeEntities(String raw) {
    return raw
        .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
        .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
        .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>')
        .replaceAll(RegExp(r'&quot;', caseSensitive: false), '"')
        .replaceAll(RegExp(r'&#39;', caseSensitive: false), "'")
        .replaceAll(RegExp(r'&apos;', caseSensitive: false), "'");
  }

  static String _normTitleKey(String title) {
    final cleaned = title
        .replaceAll(RegExp(r'''[\s,.;:!?，。；：！？、~·\-—_/\\'"()\[\]【】（）《》<>“”‘’]+'''), '')
        .toLowerCase();
    return cleaned.length > 36 ? cleaned.substring(0, 36) : cleaned;
  }

  static String _extractHost(String url) {
    final m = RegExp(r'^https?://([^/]+)', caseSensitive: false).firstMatch(url);
    return m != null ? m.group(1)! : url.substring(0, url.length > 24 ? 24 : url.length);
  }

  static String _hashStr(String s) {
    var h = 0;
    for (var i = 0; i < s.length; i++) {
      h = ((h << 5) - h + s.codeUnitAt(i)) & 0x7fffffff;
    }
    return h.toRadixString(36);
  }

  static String _safeStr(Object? v) {
    if (v == null) return '';
    return v.toString().trim();
  }
}
