import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/json_helpers.dart';
import '../data/market_models.dart';
import 'market_service.dart';

class HitDeptOption {
  const HitDeptOption(this.id, this.name, this.group);

  final String id;
  final String name;
  final String group; // 'all' | 'institute' | 'college'
}

const quickHitDepts = <HitDeptOption>[
  HitDeptOption('', '全校院系', 'all'),
  HitDeptOption('000001', '航天学院', 'college'),
  HitDeptOption('000002', '电子与信息工程学院', 'college'),
  HitDeptOption('000003', '机电工程学院', 'college'),
  HitDeptOption('000004', '材料科学与工程学院', 'college'),
  HitDeptOption('000005', '能源科学与工程学院', 'college'),
  HitDeptOption('000006', '电气工程及自动化学院', 'college'),
  HitDeptOption('000007', '仪器科学与工程学院', 'college'),
  HitDeptOption('000009', '土木工程学院', 'college'),
  HitDeptOption('000025', '计算学部', 'college'),
  HitDeptOption('700001', '郑州高等研究院', 'institute'),
  HitDeptOption('700002', '重庆研究院', 'institute'),
];

const hitTitleFilters = <String>[
  '全部职称',
  '教授',
  '副教授',
  '研究员',
  '副研究员',
  '讲师',
];

class HitPersonCard {
  HitPersonCard({
    this.id = '',
    this.name = '',
    this.englishName = '',
    this.department = '',
    this.deptId = '',
    this.urlSlug = '',
    this.homepageUrl = '',
    this.avatarUrl = '',
    this.browseCount = 0,
    this.browseMonth = 0,
    this.shortDesc = '',
    this.title = '',
    this.email = '',
  });

  String id;
  String name;
  String englishName;
  String department;
  String deptId;
  String urlSlug;
  String homepageUrl;
  String avatarUrl;
  int browseCount;
  int browseMonth;
  String shortDesc;
  String title;
  String email;
}

class HitProfileSection {
  const HitProfileSection({required this.title, required this.content});

  final String title;
  final String content;
}

class HitPersonDetail {
  HitPersonDetail({
    required this.card,
    this.title = '',
    this.email = '',
    this.phone = '',
    this.office = '',
    List<HitProfileSection>? sections,
    this.plainText = '',
    int? fetchedAtMs,
  })  : sections = sections ?? <HitProfileSection>[],
        fetchedAtMs = fetchedAtMs ?? DateTime.now().millisecondsSinceEpoch;

  final HitPersonCard card;
  String title;
  String email;
  String phone;
  String office;
  List<HitProfileSection> sections;
  String plainText;
  int fetchedAtMs;
}

class HitAcademicPaper {
  const HitAcademicPaper({
    required this.title,
    required this.venue,
    required this.year,
    required this.citedBy,
    required this.doi,
    required this.doiUrl,
    required this.authors,
  });

  final String title;
  final String venue;
  final int year;
  final int citedBy;
  final String doi;
  final String doiUrl;
  final List<String> authors;
}

class HitAcademicYearCount {
  const HitAcademicYearCount(this.year, this.count);
  final int year;
  final int count;
}

class HitAcademicProfile {
  HitAcademicProfile({
    this.queryName = '',
    this.matchedPaperCount = 0,
    this.totalCitations = 0,
    List<HitAcademicYearCount>? yearlyCounts,
    List<String>? topVenues,
    List<String>? coAuthors,
    List<HitAcademicPaper>? papers,
    this.statusNote = '',
  })  : yearlyCounts = yearlyCounts ?? <HitAcademicYearCount>[],
        topVenues = topVenues ?? <String>[],
        coAuthors = coAuthors ?? <String>[],
        papers = papers ?? <HitAcademicPaper>[];

  String queryName;
  int matchedPaperCount;
  int totalCitations;
  List<HitAcademicYearCount> yearlyCounts;
  List<String> topVenues;
  List<String> coAuthors;
  List<HitAcademicPaper> papers;
  String statusNote;
}

class HitPersonAiReport {
  HitPersonAiReport({
    this.oneLineTag = '',
    List<String>? researchFocus,
    List<String>? highlights,
    this.advisorFit = '',
    this.contactAdvice = '',
    this.aiGenerated = false,
    this.modelName = '',
  })  : researchFocus = researchFocus ?? <String>[],
        highlights = highlights ?? <String>[];

  String oneLineTag;
  List<String> researchFocus;
  List<String> highlights;
  String advisorFit;
  String contactAdvice;
  bool aiGenerated;
  String modelName;
}

class HitPersonWebItem {
  const HitPersonWebItem({
    required this.category,
    required this.title,
    required this.url,
    required this.snippet,
    required this.sourceDomain,
    this.dateText = '',
  });

  final String category; // 'campus' | 'background' | 'reputation'
  final String title;
  final String url;
  final String snippet;
  final String sourceDomain;
  final String dateText;
}

class HitPersonWebIntelReport {
  HitPersonWebIntelReport({
    this.backgroundSummary = '',
    List<String>? latestUpdates,
    this.reputationSummary = '',
    this.overallAdvice = '',
    List<HitPersonWebItem>? citations,
    this.aiGenerated = false,
    this.modelName = '',
    this.retrievedCount = 0,
    this.statusNote = '',
  })  : latestUpdates = latestUpdates ?? <String>[],
        citations = citations ?? <HitPersonWebItem>[];

  String backgroundSummary;
  List<String> latestUpdates;
  String reputationSummary;
  String overallAdvice;
  List<HitPersonWebItem> citations;
  bool aiGenerated;
  String modelName;
  int retrievedCount;
  String statusNote;
}

class HitPeopleService {
  static const _base = 'https://homepage.hit.edu.cn';
  static const _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';
  static const _postHeaders = {
    'User-Agent': _ua,
    'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
    'Accept': 'application/json, text/plain, */*',
    'Referer': 'https://homepage.hit.edu.cn/search-teacher-by-phoneticize',
  };

  static const _knownHeaders = <String>[
    '基本信息',
    '研究领域',
    '研究方向',
    '教育经历',
    '工作经历',
    '荣誉称号',
    '主要任职',
    '科学研究',
    '科研项目',
    '论文专著',
    '论著成果',
    '代表性论文',
    '获奖情况',
    '讲授课程',
    '招生信息',
    '团队成员',
    '社会兼职',
  ];

  static List<HitDeptOption>? _cachedDepts;

  /// 解码哈工大教师主页 EmailText 反转防爬邮箱（兼容已正常顺序的邮箱）
  static String decodeReversedEmail(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    final emailRe = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (emailRe.hasMatch(clean) &&
        RegExp(r'\.(cn|com|edu|org)$', caseSensitive: false).hasMatch(clean)) {
      return clean;
    }
    final reversed = String.fromCharCodes(clean.codeUnits.reversed);
    if (emailRe.hasMatch(reversed)) return reversed;
    return clean;
  }

  static Future<List<HitDeptOption>> fetchDepartments({bool demoMode = false}) async {
    if (demoMode) return quickHitDepts;
    if (_cachedDepts != null && _cachedDepts!.length > 3) return _cachedDepts!;
    try {
      final results = await Future.wait([
        _postText('$_base/sysBrowseShow/executeBrowseAllOfSchoolDepartYjy.do', ''),
        _postText('$_base/sysBrowseShow/executeBrowseAllOfSchoolDepartNew.do', ''),
      ]);
      final seen = <String>{};
      final out = <HitDeptOption>[const HitDeptOption('', '全校院系', 'all')];
      void addList(String raw, String group) {
        if (raw.isEmpty) return;
        try {
          final obj = jsonDecode(raw);
          if (obj is Map && obj['list'] is List) {
            for (final row in obj['list'] as List) {
              if (row is! Map) continue;
              final id = asString(row['id']).trim();
              final name = asString(row['deptname']).trim();
              if (id.isNotEmpty && name.isNotEmpty && seen.add(id)) {
                out.add(HitDeptOption(id, name, group));
              }
            }
          }
        } catch (_) {}
      }

      addList(results[0], 'institute');
      addList(results[1], 'college');
      if (out.length > 3) {
        _cachedDepts = out;
        return out;
      }
    } catch (_) {}
    return quickHitDepts;
  }

  static List<HitPersonCard> parseSearchResponse(String rawJson) {
    final out = <HitPersonCard>[];
    final seen = <String>{};
    try {
      final obj = jsonDecode(rawJson);
      final rows = (obj is Map ? (obj['rows'] ?? obj['data']) : obj);
      if (rows is! List) return out;
      for (final row in rows) {
        if (row is! Map) continue;
        final id = asString(row['id']).trim();
        final name = asString(row['userName']).isNotEmpty
            ? asString(row['userName']).trim()
            : asString(row['name']).trim();
        if (name.isEmpty) continue;
        final key = id.isNotEmpty ? id : '$name@${asString(row['department'])}';
        if (!seen.add(key)) continue;
        final rawSlug = asString(row['url']).trim();
        final urlSlug = rawSlug.startsWith('http')
            ? Uri.tryParse(rawSlug)?.path.replaceFirst(RegExp(r'^/'), '') ?? ''
            : rawSlug.replaceFirst(RegExp(r'^/'), '');
        final homepageUrl = rawSlug.startsWith('http')
            ? rawSlug
            : (urlSlug.isNotEmpty ? '$_base/$urlSlug' : _base);
        final rawDesc = asString(row['shortDescription']).isNotEmpty
            ? asString(row['shortDescription']).trim()
            : asString(row['research']).trim();
        final shortDesc = rawDesc == 'null' ? '' : rawDesc;
        final rawEmail = asString(row['email']).trim();
        out.add(HitPersonCard(
          id: id,
          name: name,
          englishName: asString(row['englishName']).trim() == 'null'
              ? ''
              : asString(row['englishName']).trim(),
          department: asString(row['department']).trim(),
          deptId: asString(row['deptId']).trim(),
          urlSlug: urlSlug,
          homepageUrl: homepageUrl,
          avatarUrl: id.isNotEmpty
              ? '$_base/file/showHP.do?d=${Uri.encodeComponent(id)}&w=84&h=84'
              : '',
          browseCount: asInt(row['browse']),
          browseMonth: asInt(row['browsemonth']),
          shortDesc: shortDesc,
          title: asString(row['title']).trim(),
          email: decodeReversedEmail(rawEmail),
        ));
      }
    } catch (_) {}
    return out;
  }

  static Future<List<HitPersonCard>> searchPeople({
    String query = '',
    String deptId = '',
    String titleFilter = '全部职称',
    bool sortByBrowse = true,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      return _demoSearchPeople(query: query, deptId: deptId);
    }
    final cleanTitle = titleFilter == '全部职称' ? '' : titleFilter.trim();
    final orderBy = sortByBrowse ? 'u.browse desc' : 'u.modify_time desc';
    final form = <String, String>{
      'userName': query.trim(),
      'userChina': '',
      'deptId': deptId.trim(),
      'userTitle': cleanTitle,
      'orderByCause': orderBy,
    };
    final body = form.entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final raw = await _postText('$_base/hompage/findTeachersByName.do', body);
    if (raw.isEmpty) return const [];
    return parseSearchResponse(raw);
  }

  static Future<HitPersonDetail> fetchPersonDetail(
    HitPersonCard card, {
    bool demoMode = false,
  }) async {
    if (demoMode) return _demoPersonDetail(card);
    final detail = HitPersonDetail(card: card, title: card.title, email: card.email);
    final bodyFuture = card.id.isNotEmpty
        ? _postText(
            '$_base/TeacherHome/teacherBody.do',
            'id=${Uri.encodeQueryComponent(card.id)}&lang=zh',
          )
        : Future.value('');
    final cleanSlug = card.urlSlug.trim().replaceFirst(RegExp(r'^/+'), '');
    final pageFuture = cleanSlug.isNotEmpty
        ? _getText(
            '$_base/${cleanSlug.split('/').map(Uri.encodeComponent).join('/')}',
          )
        : (card.homepageUrl.startsWith('http') ? _getText(card.homepageUrl) : Future.value(''));

    final results = await Future.wait([bodyFuture, pageFuture]);
    final sections = parseTeacherBodyHtml(results[0]);
    if (results[1].isNotEmpty) {
      extractProfileContactFromHtml(results[1], detail);
    }
    detail.sections = sections;

    final buf = StringBuffer()
      ..writeln('姓名：${card.name}${card.englishName.isNotEmpty ? ' (${card.englishName})' : ''}')
      ..writeln('院系：${card.department}');
    if (detail.title.isNotEmpty) buf.writeln('职称：${detail.title}');
    if (detail.email.isNotEmpty) buf.writeln('邮箱：${detail.email}');
    if (detail.office.isNotEmpty) buf.writeln('办公地点：${detail.office}');
    if (detail.phone.isNotEmpty) buf.writeln('电话：${detail.phone}');
    for (final s in sections) {
      buf.writeln('\n【${s.title}】\n${s.content}');
    }
    final text = buf.toString().trim();
    detail.plainText = text.length > 12000 ? text.substring(0, 12000) : text;
    return detail;
  }

  static void extractProfileContactFromHtml(String html, HitPersonDetail detail) {
    final emailM = RegExp(r'''class=["'][^"']*EmailText[^"']*["'][^>]*>([^<]+)<''',
            caseSensitive: false)
        .firstMatch(html);
    if (emailM != null) {
      final decoded = decodeReversedEmail(emailM.group(1)!);
      if (decoded.contains('@')) detail.email = decoded;
    } else if (detail.email.isEmpty) {
      final fb = RegExp(r'[a-zA-Z0-9._%+-]+@hit\.edu\.cn').firstMatch(html);
      if (fb != null) detail.email = fb.group(0)!;
    }

    final officeM = RegExp(
      r'邮箱[\s\S]{0,300}?地址</em>\s*<div[^>]*>\s*<p[^>]*>([\s\S]*?)</p>',
      caseSensitive: false,
    ).firstMatch(html) ??
        RegExp(r'地址</em>\s*<div[^>]*>\s*<p[^>]*>([\s\S]*?)</p>', caseSensitive: false)
            .firstMatch(html);
    if (officeM != null) {
      detail.office = _stripTags(officeM.group(1)!);
    }

    final phoneM =
        RegExp(r'电话</em>\s*<div[^>]*>\s*<p[^>]*>([\s\S]*?)</p>', caseSensitive: false)
            .firstMatch(html);
    if (phoneM != null) {
      detail.phone = _stripTags(phoneM.group(1)!);
    }

    if (detail.title.isEmpty) {
      final plainHead = _stripTags(html.length > 12000 ? html.substring(0, 12000) : html);
      final titleM = RegExp(
        r'(教授[，,/\s]*博士生导师|副教授[，,/\s]*博士生导师|研究员[，,/\s]*博士生导师|博士生导师|硕士生导师|正高级工程师|教授|副教授|研究员|副研究员|助理研究员|讲师)',
      ).firstMatch(plainHead);
      if (titleM != null) detail.title = titleM.group(1)!;
    }
  }

  static List<HitProfileSection> parseTeacherBodyHtml(String rawResp) {
    var html = rawResp.trim();
    if (html.isEmpty) return const [];
    if (html.startsWith('"') && html.endsWith('"')) {
      try {
        final decoded = jsonDecode(html);
        if (decoded is String) html = decoded;
      } catch (_) {}
    }
    if (html.isEmpty || html.toLowerCase().contains('user not login')) return const [];

    final cleaned = html
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<div[^>]*id=["\x27]teacherTabs["\x27][^>]*>[\s\S]*?</div>\s*</div>', caseSensitive: false), '')
        .replaceAll(RegExp(r'</(?:p|div|li|tr|h[1-4])>|<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"');

    const noise = {'名称', '暂无填写', '新建主栏目', '展开', '收起'};
    final lines = <String>[];
    for (final rawLine in cleaned.split('\n')) {
      final l = rawLine.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (l.length < 2 || noise.contains(l)) continue;
      if (lines.isNotEmpty && lines.last == l) continue;
      lines.add(l);
    }
    if (lines.isEmpty) return const [];

    final sections = <HitProfileSection>[];
    var curTitle = '主页概览';
    var curLines = <String>[];

    void flush() {
      if (curLines.isEmpty || sections.length >= 12) return;
      final body = curLines.join('\n').trim();
      if (body.isNotEmpty) {
        sections.add(HitProfileSection(
          title: curTitle,
          content: body.length > 1800 ? '${body.substring(0, 1800)}…' : body,
        ));
      }
      curLines = <String>[];
    }

    for (final line in lines) {
      if (_knownHeaders.contains(line)) {
        flush();
        curTitle = line;
      } else {
        curLines.add(line);
      }
    }
    flush();
    return sections;
  }

  static HitPersonAiReport buildLocalSummary(HitPersonDetail detail) {
    final tagParts = [
      detail.card.department.isNotEmpty ? detail.card.department : '哈尔滨工业大学',
      detail.title.isNotEmpty ? detail.title : '在校教职工/学者',
    ];
    final researchSec = detail.sections.cast<HitProfileSection?>().firstWhere(
          (s) => s != null && (s.title.contains('研究') || s.title.contains('科学')),
          orElse: () => null,
        );
    var focus = <String>[];
    if (researchSec != null) {
      focus = researchSec.content
          .split(RegExp(r'[\n；;。]'))
          .map((e) => e.trim())
          .where((e) => e.length >= 3)
          .take(4)
          .toList();
    }
    if (focus.isEmpty && detail.card.shortDesc.isNotEmpty) {
      focus = [detail.card.shortDesc];
    }
    if (focus.isEmpty) {
      focus = ['主页暂未单独列出研究方向，建议查看下方全文或官方主页'];
    }

    final hiSec = detail.sections.cast<HitProfileSection?>().firstWhere(
          (s) => s != null && (s.title.contains('论文') || s.title.contains('论著') || s.title.contains('获奖')),
          orElse: () => null,
        );
    var highlights = <String>[];
    if (hiSec != null) {
      highlights = hiSec.content
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.length >= 4)
          .take(3)
          .toList();
    } else if (detail.sections.isNotEmpty) {
      final raw = detail.sections.first.content;
      highlights = [raw.length > 140 ? '${raw.substring(0, 140)}…' : raw];
    }

    final recruitSec = detail.sections.cast<HitProfileSection?>().firstWhere(
          (s) => s != null && s.title.contains('招生'),
          orElse: () => null,
        );
    final advisorFit = recruitSec != null
        ? '主页公开招生信息：${recruitSec.content.length > 120 ? '${recruitSec.content.substring(0, 120)}…' : recruitSec.content}'
        : '配置 AI 密钥后，可一键深度提炼该学者的方向契合度、代表成果与硕博联系/邀请评审建议。';
    final contactAdvice = detail.email.isNotEmpty
        ? '公开邮箱：${detail.email}${detail.office.isNotEmpty ? ' · 办公地点：${detail.office}' : ''}'
        : '主页未公开邮箱，可点击「打开官方主页」核对最新联系方式。';

    return HitPersonAiReport(
      oneLineTag: tagParts.join(' · '),
      researchFocus: focus,
      highlights: highlights,
      advisorFit: advisorFit,
      contactAdvice: contactAdvice,
      aiGenerated: false,
      modelName: '本地结构化速览',
    );
  }

  static Future<HitPersonAiReport> analyzePersonWithAi(
    HitPersonDetail detail,
    MarketAiConfig config, {
    String userTrackLabel = '研究生',
  }) async {
    if (!config.hasAiReady()) {
      throw MarketServiceError('请先在「筛选与 AI 设置」中填写 API Key');
    }
    final sysPrompt = '你是哈尔滨工业大学研究生的学术导师与专家调研助手。请严格依据提供的哈工大教师官方公开主页（homepage.hit.edu.cn）文本，'
        '面向「$userTrackLabel」输出一份简洁、客观、有信息密度的结构化 JSON 研报，绝不可编造原文未提及的论文、头衔或联系方式；'
        '若主页未提及某项信息，请明确写“主页未公开”。\n'
        '严格返回合法 JSON 对象：\n'
        '{\n'
        '  "oneLineTag": "15~28字一句话精准画像（院系+职称+核心方向）",\n'
        '  "researchFocus": ["核心研究方向1", "核心研究方向2", "核心研究方向3"],\n'
        '  "highlights": ["学术背景/重大项目/代表性成果亮点1", "亮点2", "亮点3"],\n'
        '  "advisorFit": "80~140字客观分析：适合哪些方向硕博合作、开题/预答辩评审邀请或卓工联培契合点",\n'
        '  "contactAdvice": "40~80字联系建议（引用主页公开邮箱/办公地点及沟通前建议准备的材料）"\n'
        '}';
    final userBody = detail.plainText.isNotEmpty
        ? detail.plainText
        : '姓名：${detail.card.name}，院系：${detail.card.department}';
    final reply = await MarketIntelService.runCustomChatPrompt(
      sysPrompt,
      '以下为哈工大官方主页抓取原文：\n\n$userBody',
      config,
    );
    final jsonStr = MarketIntelService.extractJsonFromAiReply(reply);
    final obj = jsonDecode(jsonStr);
    if (obj is! Map) throw MarketServiceError('AI 返回格式无法解析');
    return HitPersonAiReport(
      oneLineTag: asString(obj['oneLineTag']),
      researchFocus: asStringList(obj['researchFocus']).take(5).toList(),
      highlights: asStringList(obj['highlights']).take(5).toList(),
      advisorFit: asString(obj['advisorFit']),
      contactAdvice: asString(obj['contactAdvice']),
      aiGenerated: true,
      modelName: config.model,
    );
  }

  static List<HitPersonWebItem> parseTodayHitPersonHtml(String html, String personName) {
    final re = RegExp(
      r'''<a[^>]+href=["'](/article/(\d{4})/(\d{2})/(\d{2})/[^"']+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );
    final seen = <String>{};
    final out = <HitPersonWebItem>[];
    for (final m in re.allMatches(html)) {
      if (out.length >= 6) break;
      final path = m.group(1)!;
      if (!seen.add(path)) continue;
      final title = _stripTags(m.group(5)!);
      if (title.length < 4) continue;
      out.add(HitPersonWebItem(
        category: 'campus',
        title: title,
        url: 'https://today.hit.edu.cn$path',
        snippet: '今日哈工大校内官方动态（涉及 $personName）',
        sourceDomain: 'today.hit.edu.cn',
        dateText: '${m.group(2)}-${m.group(3)}-${m.group(4)}',
      ));
    }
    return out;
  }

  static List<HitPersonWebItem> parseSo360SearchHtml(
    String html,
    String personName,
    String category,
  ) {
    final liRe = RegExp(r'''<li[^>]*class=["'][^"']*res-list[^"']*["'][^>]*>([\s\S]*?)</li>''',
        caseSensitive: false);
    final out = <HitPersonWebItem>[];
    for (final m in liRe.allMatches(html)) {
      if (out.length >= 8) break;
      final block = m.group(1)!;
      final linkM = RegExp(r'''<h3[^>]*>[\s\S]*?<a[^>]*href=["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
              caseSensitive: false)
          .firstMatch(block);
      if (linkM == null) continue;
      var url = linkM.group(1)!.trim();
      final mdM = RegExp(r'''data-mdurl=["']([^"']+)["']''', caseSensitive: false).firstMatch(block);
      if (mdM != null && mdM.group(1)!.startsWith('http')) {
        url = mdM.group(1)!.trim();
      }
      final title = _stripTags(linkM.group(2)!);
      if (title.length < 4 || !url.startsWith('http')) continue;

      final sumM = RegExp(r'''<span[^>]*class=["'][^"']*res-list-summary[^"']*["'][^>]*>([\s\S]*?)</span>''',
              caseSensitive: false)
          .firstMatch(block) ??
          RegExp(r'''<p[^>]*class=["'][^"']*res-desc[^"']*["'][^>]*>([\s\S]*?)</p>''',
                  caseSensitive: false)
              .firstMatch(block);
      var snippet = sumM != null ? _stripTags(sumM.group(1)!).replaceAll('+', ' ') : '';
      if (snippet.length > 260) snippet = '${snippet.substring(0, 260)}…';

      if (personName.length >= 2 && !title.contains(personName) && !snippet.contains(personName)) {
        continue;
      }

      final dateM = RegExp(r'''<span[^>]*class=["'][^"']*g-c-gray[^"']*["'][^>]*>([\s\S]*?)</span>''',
              caseSensitive: false)
          .firstMatch(block);
      var dateText = dateM != null ? _stripTags(dateM.group(1)!).replaceAll(RegExp(r'[\s-]+$'), '') : '';
      if (dateText.length > 24) dateText = dateText.substring(0, 24);

      final citeM = RegExp(r'<cite[^>]*>([\s\S]*?)</cite>', caseSensitive: false).firstMatch(block);
      var domain = citeM != null ? _stripTags(citeM.group(1)!) : (Uri.tryParse(url)?.host ?? '');
      if (domain.length > 40) domain = domain.substring(0, 40);

      out.add(HitPersonWebItem(
        category: category,
        title: title,
        url: url,
        snippet: snippet,
        sourceDomain: domain,
        dateText: dateText,
      ));
    }
    return out;
  }

  static Future<List<HitPersonWebItem>> fetchWebIntelSources(
    HitPersonCard card, {
    bool demoMode = false,
  }) async {
    if (demoMode) return _demoWebIntelItems(card.name);
    final deptShort = card.department.replaceAll(RegExp(r'学院|学部|研究院'), '').trim();
    final urls = [
      'https://today.hit.edu.cn/search?keys=${Uri.encodeQueryComponent(card.name)}',
      'https://www.so.com/s?q=${Uri.encodeQueryComponent('哈尔滨工业大学 ${card.name} $deptShort 科研 获奖 最新')}',
      'https://www.so.com/s?q=${Uri.encodeQueryComponent('哈工大 ${card.name} 导师 评价 知乎 课题组')}',
    ];
    final htmls = await Future.wait(urls.map(_getText));
    final campus = parseTodayHitPersonHtml(htmls[0], card.name);
    final bg = parseSo360SearchHtml(htmls[1], card.name, 'background');
    final rep = parseSo360SearchHtml(htmls[2], card.name, 'reputation');

    final seenUrl = <String>{};
    final seenTitle = <String>{};
    final merged = <HitPersonWebItem>[];
    for (final it in [...campus, ...rep, ...bg]) {
      final normTitle = it.title.replaceAll(RegExp(r'\s+'), '').toLowerCase();
      final prefix = normTitle.length > 28 ? normTitle.substring(0, 28) : normTitle;
      if (!seenUrl.add(it.url) || !seenTitle.add(prefix)) continue;
      merged.add(it);
      if (merged.length >= 14) break;
    }
    return merged;
  }

  static HitPersonWebIntelReport buildLocalWebIntelReport(List<HitPersonWebItem> citations) {
    final campus = citations.where((c) => c.category == 'campus').toList();
    final rep = citations.where((c) => c.category == 'reputation').toList();
    final bg = citations.where((c) => c.category == 'background').toList();

    final bgText = bg.isNotEmpty
        ? bg.take(2).map((b) => '${b.title}：${b.snippet}').join('\n')
        : '暂未检索到更多外部背景报道，建议点击下方「百度学术」或官方主页进一步核查。';
    final updates = campus.isNotEmpty
        ? campus.take(4).map((c) => '[${c.dateText.isNotEmpty ? c.dateText : '校内'}] ${c.title}').toList()
        : bg.take(3).map((b) => '[${b.dateText.isNotEmpty ? b.dateText : '公开'}] ${b.title}').toList();
    final repText = rep.isNotEmpty
        ? rep.take(2).map((r) => '【${r.sourceDomain}】${r.title} — ${r.snippet}').join('\n')
        : '暂未检索到明确的公开网络评价条目，建议点击下方「知乎直搜」或向课题组在读硕博同学核实。';

    return HitPersonWebIntelReport(
      backgroundSummary: bgText,
      latestUpdates: updates,
      reputationSummary: repText,
      overallAdvice: '所有外部线索均附原文链接，建议结合个人主页最新论文与在读学生一线反馈交叉判断。',
      citations: citations,
      aiGenerated: false,
      modelName: '公开检索速览',
      retrievedCount: citations.length,
      statusNote: '已实时检索到 ${citations.length} 条全网与校内公开线索（配置 AI 密钥可生成深度研报）',
    );
  }

  static Future<HitPersonWebIntelReport> runWebIntelSearchAndAi(
    HitPersonDetail detail,
    MarketAiConfig config, {
    String userTrackLabel = '研究生',
    bool demoMode = false,
  }) async {
    final citations = await fetchWebIntelSources(detail.card, demoMode: demoMode);
    final local = buildLocalWebIntelReport(citations);
    if (!config.hasAiReady() || citations.isEmpty) return local;

    final sysPrompt = '你是哈尔滨工业大学「$userTrackLabel」的导师与校内学者背景尽调助手。'
        '请严格基于下方实时检索到的校内动态、媒体报道、公开评价线索以及该学者的官方主页摘要，输出一份客观、克制、带引用编号（如 [1][2]）的 JSON 研报。\n'
        '核心纪律：\n'
        '1) 严禁编造任何未出现在原文中的评价、头衔、奖项或负面传闻；\n'
        '2) 若检索结果中没有明确的学生评价/风评信息，reputationSummary 必须如实写“当前全网公开检索未见明确学生风评，建议私下联系课题组在读硕博或通过知乎/导师评价渠道进一步核实”，不得胡猜；\n'
        '3) 严格区分“官方客观事实（职称/获奖/校内讲座）”与“网络公开讨论/主观评价”。\n'
        '严格返回合法 JSON 对象：\n'
        '{\n'
        '  "backgroundSummary": "80~140字：综合官方主页与全网报道概括背景实力、学术地位、所在团队与工程/科研风格（带 [编号]）",\n'
        '  "latestUpdates": ["[年份/校内] 最新动态、近期讲座、获奖或科研进展1", "动态2", "动态3"],\n'
        '  "reputationSummary": "70~130字：客观提炼全网公开讨论中的导学风格、组内口碑或师生报道；无公开评价则如实说明",\n'
        '  "overallAdvice": "50~90字：给硕博选导/套磁/卓工双导师对接或邀请开题预答辩专家的实操核实建议"\n'
        '}';

    final homeExcerpt =
        detail.plainText.length > 2600 ? detail.plainText.substring(0, 2600) : detail.plainText;
    final clues = <String>[];
    for (var i = 0; i < citations.length; i++) {
      final c = citations[i];
      final catLabel = c.category == 'campus'
          ? '校内动态'
          : (c.category == 'reputation' ? '公开讨论/评价' : '全网背景/报道');
      clues.add('[${i + 1}] ($catLabel · ${c.sourceDomain}${c.dateText.isNotEmpty ? ' · ${c.dateText}' : ''}) ${c.title}\n摘要：${c.snippet}');
    }
    final userPrompt = '目标学者：${detail.card.name}（${detail.card.department} · ${detail.title}）\n\n'
        '【官方主页摘录】\n$homeExcerpt\n\n'
        '【实时检索到的全网与校内线索（共 ${citations.length} 条）】\n${clues.join('\n\n')}';

    try {
      final reply = await MarketIntelService.runCustomChatPrompt(sysPrompt, userPrompt, config);
      final obj = jsonDecode(MarketIntelService.extractJsonFromAiReply(reply));
      if (obj is Map) {
        return HitPersonWebIntelReport(
          backgroundSummary: asString(obj['backgroundSummary'], local.backgroundSummary),
          latestUpdates: asStringList(obj['latestUpdates']).take(6).toList(),
          reputationSummary: asString(obj['reputationSummary'], local.reputationSummary),
          overallAdvice: asString(obj['overallAdvice'], local.overallAdvice),
          citations: citations,
          aiGenerated: true,
          modelName: config.model,
          retrievedCount: citations.length,
          statusNote: 'AI 已综合 ${citations.length} 条校内动态与全网公开线索生成研报',
        );
      }
    } catch (_) {}
    return local;
  }

  static Future<String> _postText(String url, String body) async {
    try {
      final resp = await http
          .post(Uri.parse(url), headers: _postHeaders, body: body)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return utf8.decode(resp.bodyBytes, allowMalformed: true);
      }
    } catch (_) {}
    return '';
  }

  static Future<String> _getText(String url) async {
    try {
      final resp = await http
          .get(Uri.parse(url), headers: const {'User-Agent': _ua})
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return utf8.decode(resp.bodyBytes, allowMalformed: true);
      }
    } catch (_) {}
    return '';
  }

  static String _stripTags(String raw) => raw
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String resolveAcademicAuthorQuery(HitPersonCard card, HitPersonDetail? detail) {
    final en = card.englishName.replaceAll(RegExp(r'[^a-zA-Z\s-]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (en.length >= 3 && en.contains(' ')) return en;
    final email = detail?.email ?? '';
    final emailPrefix = email.contains('@') ? email.split('@').first.replaceAll(RegExp(r'[^a-zA-Z._-]'), '') : '';
    final cleanEmail = emailPrefix.replaceAll(RegExp(r'[._-]+'), ' ').trim();
    if (cleanEmail.length >= 4 && cleanEmail.contains(' ')) return cleanEmail;
    if (en.length >= 3) return en;
    final slug = card.urlSlug.replaceAll(RegExp(r'[^a-zA-Z_-]'), ' ').replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return slug.length >= 3 ? slug : '';
  }

  /// 基于 Crossref 官方免 Key 公开论文库检索哈工大署名论文，生成导师学术画像。
  static Future<HitAcademicProfile> fetchAcademicProfile(
    HitPersonCard card, {
    HitPersonDetail? detail,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      final curYear = DateTime.now().year;
      final qName = card.englishName.isNotEmpty ? card.englishName : 'Zhiyuan Zhang';
      return HitAcademicProfile(
        queryName: qName,
        matchedPaperCount: 12,
        totalCitations: 326,
        yearlyCounts: [
          HitAcademicYearCount(curYear - 5, 1),
          HitAcademicYearCount(curYear - 4, 2),
          HitAcademicYearCount(curYear - 3, 2),
          HitAcademicYearCount(curYear - 2, 3),
          HitAcademicYearCount(curYear - 1, 3),
          HitAcademicYearCount(curYear, 1),
        ],
        topVenues: const [
          'IEEE Transactions on Industrial Electronics',
          'IEEE/ASME Transactions on Mechatronics',
          'Mechanical Systems and Signal Processing',
        ],
        coAuthors: const ['Minghao Li', 'Wei Chen', 'Yufeng Sun', 'Haoran Liu'],
        papers: [
          HitAcademicPaper(
            title: 'High-Precision Robust Control for Intelligent Aerospace Actuators (本地示例)',
            venue: 'IEEE Transactions on Industrial Electronics',
            year: curYear - 1,
            citedBy: 48,
            doi: '10.1109/tie.demo.2026',
            doiUrl: 'https://doi.org/',
            authors: [qName, 'Minghao Li', 'Wei Chen'],
          ),
          HitAcademicPaper(
            title: 'Digital Twin Modeling and Health Monitoring of Complex Structures (本地示例)',
            venue: 'Mechanical Systems and Signal Processing',
            year: curYear - 2,
            citedBy: 64,
            doi: '10.1016/j.ymssp.demo.2025',
            doiUrl: 'https://doi.org/',
            authors: ['Wei Chen', qName, 'Yufeng Sun'],
          ),
        ],
        statusNote: '本地示例模式下的模拟学术画像（正式模式自动直连 Crossref 公开论文库）',
      );
    }

    final authorQuery = resolveAcademicAuthorQuery(card, detail);
    if (authorQuery.isEmpty) {
      return HitAcademicProfile(
        queryName: '',
        statusNote: '该教师主页未标注英文拼写，暂无法自动匹配 Crossref 国际论文库',
      );
    }

    try {
      final uri = Uri.parse(
        'https://api.crossref.org/works?query.author=${Uri.encodeQueryComponent(authorQuery)}'
        '&query.affiliation=Harbin+Institute+of+Technology&rows=25'
        '&select=DOI,title,published,container-title,author,is-referenced-by-count',
      );
      final resp = await http.get(uri, headers: const {
        'User-Agent': 'HITGrad/2.0 (mailto:hitgrad@hitgrad.online)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 12));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return HitAcademicProfile(
          queryName: authorQuery,
          statusNote: 'Crossref 学术库请求失败（HTTP ${resp.statusCode}），请稍后重试',
        );
      }

      final root = asMap(jsonDecode(utf8.decode(resp.bodyBytes)));
      final msg = asMap(root['message']);
      final items = msg['items'] is List ? msg['items'] as List : const [];
      final tokens = authorQuery.toLowerCase().split(RegExp(r'\s+')).where((t) => t.length >= 2).toList();
      final yearMap = <int, int>{};
      final venueMap = <String, int>{};
      final coAuthorMap = <String, int>{};
      final papers = <HitAcademicPaper>[];
      var totalCitations = 0;

      for (final rawItem in items) {
        final it = asMap(rawItem);
        final authorsRaw = it['author'] is List ? it['author'] as List : const [];
        var matchedAuthor = false;
        final paperAuthors = <String>[];

        for (final rawA in authorsRaw) {
          final a = asMap(rawA);
          final full = '${asString(a['given']).trim()} ${asString(a['family']).trim()}'.trim();
          if (full.isNotEmpty) paperAuthors.add(full);
          final lowerFull = full.toLowerCase();
          final affs = a['affiliation'] is List ? a['affiliation'] as List : const [];
          final affText = affs.map((x) => asString(asMap(x)['name'])).join(' ');
          final isHit = RegExp(r'harbin\s+inst|\bhit\b', caseSensitive: false).hasMatch(affText);
          final nameHit = tokens.length >= 2
              ? tokens.every((tk) => lowerFull.contains(tk))
              : (tokens.length == 1 && lowerFull.contains(tokens.first));
          if (nameHit && isHit) matchedAuthor = true;
        }
        if (!matchedAuthor) continue;

        final titles = it['title'] is List ? it['title'] as List : const [];
        final title = titles.isNotEmpty
            ? titles.first.toString().replaceAll(RegExp(r'<[^>]+>'), '').replaceAll(RegExp(r'\s+'), ' ').trim()
            : '';
        if (title.isEmpty) continue;
        final venues = it['container-title'] is List ? it['container-title'] as List : const [];
        final venue = venues.isNotEmpty ? venues.first.toString().trim() : '';
        final doi = asString(it['DOI']).trim();
        final cited = asInt(it['is-referenced-by-count']);
        var year = 0;
        final pub = asMap(it['published']);
        final dp = pub['date-parts'];
        if (dp is List && dp.isNotEmpty && dp.first is List && (dp.first as List).isNotEmpty) {
          year = asInt((dp.first as List).first);
        }

        papers.add(
          HitAcademicPaper(
            title: title,
            venue: venue,
            year: year,
            citedBy: cited,
            doi: doi,
            doiUrl: doi.isNotEmpty ? 'https://doi.org/$doi' : '',
            authors: paperAuthors.take(6).toList(),
          ),
        );
        totalCitations += cited;
        if (year >= 2000) yearMap[year] = (yearMap[year] ?? 0) + 1;
        if (venue.isNotEmpty) venueMap[venue] = (venueMap[venue] ?? 0) + 1;
        for (final co in paperAuthors) {
          final coLower = co.toLowerCase();
          final isSelf = tokens.length >= 2 && tokens.every((tk) => coLower.contains(tk));
          if (!isSelf && co.length >= 3) {
            coAuthorMap[co] = (coAuthorMap[co] ?? 0) + 1;
          }
        }
      }

      papers.sort((a, b) => b.year != a.year ? b.year.compareTo(a.year) : b.citedBy.compareTo(a.citedBy));
      final curYear = DateTime.now().year;
      final yearly = [for (var y = curYear - 5; y <= curYear; y++) HitAcademicYearCount(y, yearMap[y] ?? 0)];
      final topVenues = (venueMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .take(5)
          .map((e) => e.key)
          .toList();
      final coAuthors = (coAuthorMap.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .take(6)
          .map((e) => e.key)
          .toList();

      return HitAcademicProfile(
        queryName: authorQuery,
        matchedPaperCount: papers.length,
        totalCitations: totalCitations,
        yearlyCounts: yearly,
        topVenues: topVenues,
        coAuthors: coAuthors,
        papers: papers.take(12).toList(),
        statusNote: papers.isNotEmpty
            ? 'Crossref 严格核验哈工大署名论文 ${papers.length} 篇（检索名：$authorQuery）'
            : '暂未在 Crossref 匹配到「$authorQuery」的哈工大英文署名论文（可能以中文期刊或涉密项目为主）',
      );
    } catch (_) {
      return HitAcademicProfile(
        queryName: authorQuery,
        statusNote: 'Crossref 学术库连接超时，请检查网络后重试',
      );
    }
  }

  static List<HitPersonCard> _demoSearchPeople({String query = '', String deptId = ''}) {
    final all = [
      HitPersonCard(
        id: 'demo_1',
        name: '张志远',
        englishName: 'Zhiyuan Zhang',
        department: '航天学院',
        deptId: '000001',
        urlSlug: 'zhangzhiyuan',
        homepageUrl: 'https://homepage.hit.edu.cn/',
        browseCount: 28410,
        shortDesc: '空间机器人动力学与智能控制、航天器在轨服务（本地示例）',
      ),
      HitPersonCard(
        id: 'demo_2',
        name: '李明浩',
        englishName: 'Minghao Li',
        department: '计算学部',
        deptId: '000025',
        urlSlug: 'liminghao',
        homepageUrl: 'https://homepage.hit.edu.cn/',
        browseCount: 41920,
        shortDesc: '多模态大模型推理优化、具身智能规划（本地示例）',
      ),
      HitPersonCard(
        id: 'demo_3',
        name: '王思远',
        englishName: 'Siyuan Wang',
        department: '郑州高等研究院',
        deptId: '700001',
        urlSlug: 'wangsiyuan',
        homepageUrl: 'https://homepage.hit.edu.cn/',
        browseCount: 12350,
        shortDesc: '智能制造装备、校企卓工联培专项方向（本地示例）',
      ),
    ];
    final q = query.trim().toLowerCase();
    return all.where((c) {
      if (deptId.isNotEmpty && c.deptId != deptId) return false;
      if (q.isNotEmpty &&
          !c.name.toLowerCase().contains(q) &&
          !c.department.toLowerCase().contains(q) &&
          !c.shortDesc.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  static HitPersonDetail _demoPersonDetail(HitPersonCard card) {
    final sections = [
      HitProfileSection(title: '基本信息', content: '${card.name}，${card.department}教授，博士生导师（本地示例档案）。'),
      HitProfileSection(title: '研究领域', content: card.shortDesc),
      const HitProfileSection(title: '招生信息', content: '每年招收博士生 2 名、硕士生 3 名，欢迎机电/控制/计算背景同学邮件联系。'),
    ];
    return HitPersonDetail(
      card: card,
      title: '教授，博士生导师',
      email: 'demo.faculty@hit.edu.cn',
      office: '哈尔滨市南岗区科学园 2H 栋（示例）',
      sections: sections,
      plainText: sections.map((s) => '【${s.title}】\n${s.content}').join('\n\n'),
    );
  }

  static List<HitPersonWebItem> _demoWebIntelItems(String name) => [
        HitPersonWebItem(
          category: 'campus',
          title: '【示例】$name 教授团队在顶刊发表最新研究成果',
          url: 'https://today.hit.edu.cn/',
          snippet: '今日哈工大校内官方动态示例，展示近期科研与学术报告记录。',
          sourceDomain: 'today.hit.edu.cn',
          dateText: '2026-12-18',
        ),
        HitPersonWebItem(
          category: 'reputation',
          title: '【示例】关于哈工大 $name 课题组科研氛围与导学方式讨论',
          url: 'https://www.zhihu.com/',
          snippet: '组内每周固定组会交流，注重实验验证与论文写作训练，支持学生参加国内外顶会。',
          sourceDomain: 'zhihu.com',
          dateText: '2026-10-05',
        ),
        HitPersonWebItem(
          category: 'background',
          title: '【示例】$name 获批国家自然科学基金重点项目资助',
          url: 'https://hitgs.hit.edu.cn/',
          snippet: '长期从事工程装备与智能控制方向研究，承担多项国家级重点课题。',
          sourceDomain: 'hitgs.hit.edu.cn',
          dateText: '2026-09-12',
        ),
      ];
}
