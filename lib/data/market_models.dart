import 'json_helpers.dart';
import 'models.dart';

class MarketCategoryMeta {
  const MarketCategoryMeta(
    this.code,
    this.label,
    this.shortLabel,
    this.accentColor,
    this.softBgColor,
    this.darkAccentColor,
    this.darkSoftBgColor,
    this.darkFillColor,
  );

  final String code;
  final String label;
  final String shortLabel;
  final String accentColor;
  final String softBgColor;
  final String darkAccentColor;
  final String darkSoftBgColor;
  final String darkFillColor;

  String accentHex(bool isDark) => isDark ? darkAccentColor : accentColor;
  String softBgHex(bool isDark) => isDark ? darkSoftBgColor : softBgColor;
  String fillHex(bool isDark) => isDark ? darkFillColor : accentColor;
}

const marketCategories = <MarketCategoryMeta>[
  MarketCategoryMeta('urgent', '封楼/紧急', '紧急', '#DC2626', '#FEF2F2', '#F87171', '#3A181C', '#DC2626'),
  MarketCategoryMeta('grad', '硕博培养', '硕博', '#0A4DA2', '#EBF3FF', '#60A5FA', '#162742', '#2563EB'),
  MarketCategoryMeta('award', '奖助/学术', '奖助', '#059669', '#ECFDF5', '#34D399', '#123328', '#059669'),
  MarketCategoryMeta('college', '学院/院所', '学院', '#7C3AED', '#F5F3FF', '#A78BFA', '#261C42', '#7C3AED'),
  MarketCategoryMeta('campus', '校级综合', '校级', '#2563EB', '#EFF6FF', '#60A5FA', '#172844', '#2563EB'),
  MarketCategoryMeta('routine', '例行/值班', '例行', '#64748B', '#F1F5F9', '#94A3B8', '#1F2937', '#475569'),
];

/// 栏一（校内官方通知）主筛选分类（不含默认折叠的 routine，routine 由独立开关控制）
const campusFilterCodes = <String>['urgent', 'grad', 'award', 'college', 'campus'];

MarketCategoryMeta getMarketCategoryMeta(String code) {
  for (final m in marketCategories) {
    if (m.code == code) return m;
  }
  return marketCategories[4];
}

class MarketIntelItem {
  MarketIntelItem({
    String? id,
    this.channel = 'campus',
    this.category = 'campus',
    this.title = '',
    this.summary = '',
    List<String>? highlights,
    List<String>? tags,
    this.sourceId = '',
    this.sourceName = '今日哈工大',
    this.sourceGroup = 'core',
    this.sourceUrl = '',
    this.publishedAt = '',
    this.heatScore = 74,
    this.favorite = false,
    this.isRoutine = false,
    this.aiSummarized = false,
    int? createdAt,
  })  : id = id ?? generateId('notice'),
        highlights = highlights ?? <String>[],
        tags = tags ?? <String>[],
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  String id;
  String channel;
  String category;
  String title;
  String summary;
  List<String> highlights;
  List<String> tags;
  String sourceId;
  String sourceName;
  String sourceGroup;
  String sourceUrl;
  String publishedAt;
  int heatScore;
  bool favorite;
  bool isRoutine;
  bool aiSummarized;
  int createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'channel': channel,
        'category': category,
        'title': title,
        'summary': summary,
        'highlights': highlights,
        'tags': tags,
        'sourceId': sourceId,
        'sourceName': sourceName,
        'sourceGroup': sourceGroup,
        'sourceUrl': sourceUrl,
        'publishedAt': publishedAt,
        'heatScore': heatScore,
        'favorite': favorite,
        'isRoutine': isRoutine,
        'aiSummarized': aiSummarized,
        'createdAt': createdAt,
      };

  factory MarketIntelItem.fromJson(Map<String, dynamic> j) => MarketIntelItem(
        id: asString(j['id']).isEmpty ? generateId('notice') : asString(j['id']),
        channel: asString(j['channel'], 'campus'),
        category: asString(j['category'], 'campus'),
        title: asString(j['title']),
        summary: asString(j['summary']),
        highlights: asStringList(j['highlights']),
        tags: asStringList(j['tags']),
        sourceId: asString(j['sourceId']),
        sourceName: asString(j['sourceName'], '今日哈工大'),
        sourceGroup: asString(j['sourceGroup'], 'core'),
        sourceUrl: asString(j['sourceUrl']),
        publishedAt: asString(j['publishedAt']),
        heatScore: asInt(j['heatScore'], 74),
        favorite: asBool(j['favorite']),
        isRoutine: asBool(j['isRoutine']) || asString(j['category']) == 'routine',
        aiSummarized: asBool(j['aiSummarized']),
        createdAt: asInt(j['createdAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class MarketFeedMeta {
  String digestSummary = '';
  int updatedAt = 0;
  String sourceLabel = '';
  int totalFetched = 0;

  MarketFeedMeta();

  Map<String, dynamic> toJson() => {
        'digestSummary': digestSummary,
        'updatedAt': updatedAt,
        'sourceLabel': sourceLabel,
        'totalFetched': totalFetched,
      };

  factory MarketFeedMeta.fromJson(Map<String, dynamic> j) => MarketFeedMeta()
    ..digestSummary = asString(j['digestSummary'])
    ..updatedAt = asInt(j['updatedAt'])
    ..sourceLabel = asString(j['sourceLabel'])
    ..totalFetched = asInt(j['totalFetched']);
}

class HitJobItem {
  HitJobItem({
    String? id,
    this.kind = 'recruit',
    this.title = '',
    this.company = '',
    this.orgType = '',
    this.industry = '',
    this.location = '',
    this.publishDate = '',
    this.eventDate = '',
    this.eventTime = '',
    this.venue = '',
    this.campus = '',
    this.url = '',
    this.sourceName = '哈工大就业网',
    this.isDefense = false,
    this.isCentralSoe = false,
    this.isFortune500 = false,
    List<String>? matchedMajors,
    this.summary = '',
    this.favorite = false,
    int? createdAt,
  })  : id = id ?? generateId('job'),
        matchedMajors = matchedMajors ?? <String>[],
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  String id;
  String kind;
  String title;
  String company;
  String orgType;
  String industry;
  String location;
  String publishDate;
  String eventDate;
  String eventTime;
  String venue;
  String campus;
  String url;
  String sourceName;
  bool isDefense;
  bool isCentralSoe;
  bool isFortune500;
  List<String> matchedMajors;
  String summary;
  bool favorite;
  int createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'company': company,
        'orgType': orgType,
        'industry': industry,
        'location': location,
        'publishDate': publishDate,
        'eventDate': eventDate,
        'eventTime': eventTime,
        'venue': venue,
        'campus': campus,
        'url': url,
        'sourceName': sourceName,
        'isDefense': isDefense,
        'isCentralSoe': isCentralSoe,
        'isFortune500': isFortune500,
        'matchedMajors': matchedMajors,
        'summary': summary,
        'favorite': favorite,
        'createdAt': createdAt,
      };

  factory HitJobItem.fromJson(Map<String, dynamic> j) => HitJobItem(
        id: asString(j['id']).isEmpty ? generateId('job') : asString(j['id']),
        kind: asString(j['kind'], 'recruit'),
        title: asString(j['title']),
        company: asString(j['company']),
        orgType: asString(j['orgType']),
        industry: asString(j['industry']),
        location: asString(j['location']),
        publishDate: asString(j['publishDate']),
        eventDate: asString(j['eventDate']),
        eventTime: asString(j['eventTime']),
        venue: asString(j['venue']),
        campus: asString(j['campus']),
        url: asString(j['url']),
        sourceName: asString(j['sourceName'], '哈工大就业网'),
        isDefense: asBool(j['isDefense']),
        isCentralSoe: asBool(j['isCentralSoe']),
        isFortune500: asBool(j['isFortune500']),
        matchedMajors: asStringList(j['matchedMajors']),
        summary: asString(j['summary']),
        favorite: asBool(j['favorite']),
        createdAt: asInt(j['createdAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class OfficialSearchCitation {
  int index = 1;
  String title = '';
  String sourceName = '';
  String publishedAt = '';
  String url = '';
  String snippet = '';
  String fullText = '';
  String itemType = 'notice';
}

class OfficialSearchResult {
  String query = '';
  bool usedAi = false;
  String aiAnswer = '';
  List<String> keyPoints = [];
  List<OfficialSearchCitation> citations = [];
  List<MarketIntelItem> matchedNotices = [];
  List<HitJobItem> matchedJobs = [];
  int searchedAt = DateTime.now().millisecondsSinceEpoch;
  String statusNote = '';
}

class ArticleDetailDigest {
  String url = '';
  String title = '';
  String sourceName = '';
  String publishedAt = '';
  String plainText = '';
  String aiSummary = '';
  String targetAudience = '';
  String deadlineOrTime = '';
  String locationOrScope = '';
  List<String> keyPoints = [];
  bool aiGenerated = false;
}

class SourceGroupMeta {
  const SourceGroupMeta(this.code, this.label, this.desc);

  final String code;
  final String label;
  final String desc;
}

const sourceGroups = <SourceGroupMeta>[
  SourceGroupMeta('core', '校级核心官方', '今日哈工大（多页）、研究生院总通知、研招网、后勤、图书馆'),
  SourceGroupMeta('grad', '研究生院硕博专项', '课程考试、培养开题中期、毕业答辩学位、奖助学金、出国与工程博士'),
  SourceGroupMeta('college', '全部学部与学院官网', '哈工大 32 个学部/学院官网及校内院部频道，按需勾选本学院或全选'),
  SourceGroupMeta('office', '全校职能部处与异地研究院', '学工、科研院、国际合作、保卫、财务、网信、校医院及郑/渝/苏/京研究院'),
];

class PublicSourceDef {
  const PublicSourceDef(
    this.id,
    this.name,
    this.group,
    this.kind,
    this.url,
    this.defaultCategory,
    this.defaultEnabled, [
    this.fallbackUrl = '',
  ]);

  final String id;
  final String name;
  final String group;
  final String kind;
  final String url;
  final String defaultCategory;
  final bool defaultEnabled;
  final String fallbackUrl;
}

const builtinPublicSources = <PublicSourceDef>[
  PublicSourceDef('today_hit_notice', '今日哈工大 · 公告公示', 'core', 'today_category', 'https://today.hit.edu.cn/category/10', 'campus', true),
  PublicSourceDef('today_hit_news', '今日哈工大 · 新闻快讯', 'core', 'today_category', 'https://today.hit.edu.cn/category/11', 'campus', true),
  PublicSourceDef('hitgs_notice', '研究生院 · 通知公告', 'core', 'hitgs_list', 'https://hitgs.hit.edu.cn/tzgg/list.htm', 'grad', true, 'https://today.hit.edu.cn/taxonomy/term/64'),
  PublicSourceDef('yzb_notice', '哈工大研招网', 'core', 'webplus_site', 'https://yzb.hit.edu.cn/', 'grad', true),
  PublicSourceDef('hqjt_notice', '总务处 / 后勤集团', 'core', 'webplus_site', 'https://hqjt.hit.edu.cn/', 'campus', true, 'https://today.hit.edu.cn/taxonomy/term/90'),
  PublicSourceDef('lib_notice', '哈工大图书馆', 'core', 'webplus_site', 'https://lib.hit.edu.cn/', 'campus', true, 'https://today.hit.edu.cn/taxonomy/term/84'),
  PublicSourceDef('hit_news', '哈工大新闻网', 'core', 'hit_news', 'https://news.hit.edu.cn/', 'campus', false),
  PublicSourceDef('hitgs_course', '研院 · 课程/考试/成绩', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2088/list.htm', 'grad', true),
  PublicSourceDef('hitgs_cultivate', '研院 · 培养/开题/中期', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2089/list.htm', 'grad', true),
  PublicSourceDef('hitgs_degree', '研院 · 毕业/答辩/学位', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2091/list.htm', 'grad', true),
  PublicSourceDef('hitgs_award', '研院 · 奖助学金/三助', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2090/list.htm', 'award', true),
  PublicSourceDef('hitgs_status', '研院 · 入学/注册/学籍', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2087/list.htm', 'grad', false),
  PublicSourceDef('hitgs_academic', '研院 · 学术交流/活动', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2092/list.htm', 'award', false),
  PublicSourceDef('hitgs_intl', '研院 · 国际交流/出国', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2093/list.htm', 'grad', false),
  PublicSourceDef('hitgs_engdoc', '研院 · 工程博士专项', 'grad', 'hitgs_list', 'https://hitgs.hit.edu.cn/2108/list.htm', 'grad', false),
  PublicSourceDef('col_sa', '航天学院', 'college', 'webplus_site', 'http://sa.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/87'),
  PublicSourceDef('col_sme', '机电工程学院', 'college', 'webplus_site', 'http://sme.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/50'),
  PublicSourceDef('col_mse', '材料科学与工程学院', 'college', 'webplus_site', 'http://mse.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/52'),
  PublicSourceDef('col_power', '能源科学与工程学院', 'college', 'webplus_site', 'http://power.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/54'),
  PublicSourceDef('col_hitee', '电气工程及自动化学院', 'college', 'webplus_site', 'http://hitee.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/56'),
  PublicSourceDef('col_seie', '电子与信息工程学院', 'college', 'webplus_site', 'http://seie.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/111'),
  PublicSourceDef('col_ise', '仪器科学与工程学院', 'college', 'webplus_site', 'http://ise.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/25311'),
  PublicSourceDef('col_computing', '计算学部', 'college', 'webplus_site', 'http://computing.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/60'),
  PublicSourceDef('col_sai', '人工智能学院', 'college', 'webplus_site', 'http://sai.hit.edu.cn/', 'college', false),
  PublicSourceDef('col_cys', '网络空间安全学院', 'college', 'webplus_site', 'http://cys.hit.edu.cn/', 'college', false),
  PublicSourceDef('col_math', '数学学院', 'college', 'webplus_site', 'http://math.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/58'),
  PublicSourceDef('col_physics', '物理学院', 'college', 'webplus_site', 'http://physics.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/25882'),
  PublicSourceDef('col_chemeng', '化工与化学学院', 'college', 'webplus_site', 'http://chemeng.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/121'),
  PublicSourceDef('col_life', '生命科学和医学学部', 'college', 'webplus_site', 'http://life.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/22966'),
  PublicSourceDef('col_med', '医学与健康学院', 'college', 'webplus_site', 'http://med.hit.edu.cn/', 'college', false),
  PublicSourceDef('col_civil', '土木工程学院', 'college', 'webplus_site', 'http://civil.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/53'),
  PublicSourceDef('col_env', '环境学院', 'college', 'webplus_site', 'http://env.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/22975'),
  PublicSourceDef('col_arch', '建筑与设计学院', 'college', 'webplus_site', 'http://arch.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/57'),
  PublicSourceDef('col_jtxy', '交通科学与工程学院', 'college', 'webplus_site', 'http://jtxy.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/59'),
  PublicSourceDef('col_som', '经济与管理学院', 'college', 'webplus_site', 'http://som.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/49'),
  PublicSourceDef('col_hbs', '商学院', 'college', 'webplus_site', 'http://hbs.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/33927'),
  PublicSourceDef('col_rwsk', '人文社科学部', 'college', 'webplus_site', 'http://rwskxb.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/35753'),
  PublicSourceDef('col_marx', '马克思主义学院', 'college', 'webplus_site', 'http://marx.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/22970'),
  PublicSourceDef('col_future', '未来技术学院', 'college', 'webplus_site', 'http://future.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/33139'),
  PublicSourceDef('col_nsee', '国家卓越工程师学院', 'college', 'webplus_site', 'http://nsee.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/40344'),
  PublicSourceDef('col_kt', '空天学院', 'college', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/40485', 'college', false),
  PublicSourceDef('col_wlg', '未来工学院', 'college', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/33270', 'college', false),
  PublicSourceDef('col_cie', '国际教育学院', 'college', 'webplus_site', 'http://cie.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/106'),
  PublicSourceDef('col_sce', '继续教育学院', 'college', 'webplus_site', 'http://sce.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/63'),
  PublicSourceDef('col_sisd', '深圳国际设计学院', 'college', 'webplus_site', 'http://sisd.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/33313'),
  PublicSourceDef('col_cxcy', '创新创业学院', 'college', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/40591', 'college', false),
  PublicSourceDef('col_tyb', '体育部', 'college', 'webplus_site', 'http://tyb.hit.edu.cn/', 'college', false, 'https://today.hit.edu.cn/taxonomy/term/61'),
  PublicSourceDef('off_xgb', '学生工作部（处）', 'office', 'webplus_site', 'https://xgb.hit.edu.cn/', 'campus', false, 'https://today.hit.edu.cn/taxonomy/term/74'),
  PublicSourceDef('off_keyan', '科学与工业技术研究院', 'office', 'webplus_site', 'http://keyan.hit.edu.cn/', 'award', false, 'https://today.hit.edu.cn/taxonomy/term/69'),
  PublicSourceDef('off_intl', '国际合作部（港澳台办）', 'office', 'webplus_site', 'http://international.hit.edu.cn/', 'grad', false, 'https://today.hit.edu.cn/taxonomy/term/31431'),
  PublicSourceDef('off_hituc', '本科生院', 'office', 'webplus_site', 'http://hituc.hit.edu.cn/', 'campus', false, 'https://today.hit.edu.cn/taxonomy/term/70'),
  PublicSourceDef('off_bwc', '保卫处', 'office', 'webplus_site', 'http://bwc.hit.edu.cn/', 'urgent', false, 'https://today.hit.edu.cn/taxonomy/term/76'),
  PublicSourceDef('off_cwc', '计划财务处', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/72', 'campus', false),
  PublicSourceDef('off_nic', '网络安全和信息化办公室', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/65', 'campus', false),
  PublicSourceDef('off_xyy', '校医院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/119', 'campus', false),
  PublicSourceDef('off_tw', '团委', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/92', 'campus', false),
  PublicSourceDef('off_hitcam', '分析测试中心', 'office', 'webplus_site', 'http://hitcam.hit.edu.cn/', 'award', false, 'https://today.hit.edu.cn/taxonomy/term/22974'),
  PublicSourceDef('off_lab', '实验室与设备管理处', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/25606', 'campus', false),
  PublicSourceDef('off_gzc', '国有资产与实验室管理部', 'office', 'webplus_site', 'https://gs.hit.edu.cn/', 'campus', false, 'https://today.hit.edu.cn/taxonomy/term/99'),
  PublicSourceDef('off_jjc', '基建处', 'office', 'webplus_site', 'http://cco.hit.edu.cn/', 'urgent', false, 'https://today.hit.edu.cn/taxonomy/term/82'),
  PublicSourceDef('off_office', '学校办公室', 'office', 'webplus_site', 'http://office.hit.edu.cn/', 'campus', false, 'https://today.hit.edu.cn/taxonomy/term/73'),
  PublicSourceDef('off_rsc', '人事处', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/67', 'campus', false),
  PublicSourceDef('off_dag', '档案馆', 'office', 'webplus_site', 'http://dag.hit.edu.cn/', 'campus', false, 'https://today.hit.edu.cn/taxonomy/term/78'),
  PublicSourceDef('off_xxgk', '信息公开网', 'office', 'webplus_site', 'http://xxgk.hit.edu.cn/', 'campus', false),
  PublicSourceDef('off_zz', '郑州高等研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/37771', 'college', false),
  PublicSourceDef('off_cq', '重庆高等研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/40409', 'college', false),
  PublicSourceDef('off_sz', '苏州高等研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/40571', 'college', false),
  PublicSourceDef('off_bj', '北京研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/40662', 'college', false),
  PublicSourceDef('off_space', '空间环境与物质科学研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/22971', 'college', false),
  PublicSourceDef('off_aero_inst', '航空研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/31085', 'college', false),
  PublicSourceDef('off_iat', '先进技术研究院', 'office', 'today_taxonomy', 'https://today.hit.edu.cn/taxonomy/term/36256', 'college', false),
];

List<String> getDefaultEnabledSourceIds() => [
      for (final s in builtinPublicSources)
        if (s.defaultEnabled) s.id,
    ];

List<String> getSourceIdsByGroup(String group) => [
      for (final s in builtinPublicSources)
        if (s.group == group) s.id,
    ];

PublicSourceDef? findPublicSourceById(String id) {
  for (final s in builtinPublicSources) {
    if (s.id == id) return s;
  }
  return null;
}

List<String> sanitizeEnabledSourceIds(List<String> rawIds) {
  final validSet = {for (final s in builtinPublicSources) s.id};
  final kept = <String>[];
  final seen = <String>{};
  for (final raw in rawIds) {
    final id = raw.trim();
    if (validSet.contains(id) && seen.add(id)) kept.add(id);
  }
  return kept.isNotEmpty ? kept : getDefaultEnabledSourceIds();
}

class MarketAiPreset {
  const MarketAiPreset(this.name, this.baseUrl, this.model, this.hint);

  final String name;
  final String baseUrl;
  final String model;
  final String hint;
}

const marketAiPresets = <MarketAiPreset>[
  MarketAiPreset('DeepSeek', 'https://api.deepseek.com/v1', 'deepseek-chat', '性价比高，中文官方公文提炼准确'),
  MarketAiPreset('通义千问 (百炼)', 'https://dashscope.aliyuncs.com/compatible-mode/v1', 'qwen-plus', '阿里云百炼 OpenAI 兼容接口'),
  MarketAiPreset('硅基流动', 'https://api.siliconflow.cn/v1', 'Qwen/Qwen2.5-72B-Instruct', '支持多种开源中文大模型'),
  MarketAiPreset('火山方舟', 'https://ark.cn-beijing.volces.com/api/v3', 'doubao-1-5-pro-32k-250115', '请将 Model ID 替换为你的推理接入点或模型名'),
  MarketAiPreset('Gemini (兼容)', 'https://generativelanguage.googleapis.com/v1beta/openai', 'gemini-2.5-flash', '需具备对应网络环境'),
  MarketAiPreset('OpenAI', 'https://api.openai.com/v1', 'gpt-4o-mini', '标准 OpenAI 接口'),
];

class MarketWebPreset {
  const MarketWebPreset(this.label, this.url);

  final String label;
  final String url;
}

const marketWebPresets = <MarketWebPreset>[
  MarketWebPreset('今日哈工大', 'https://today.hit.edu.cn/category/10'),
  MarketWebPreset('哈工大研究生院', 'https://hitgs.hit.edu.cn/tzgg/list.htm'),
  MarketWebPreset('哈工大就业网', 'https://job.hit.edu.cn/'),
  MarketWebPreset('哈工大研招网', 'https://yzb.hit.edu.cn/'),
  MarketWebPreset('后勤集团', 'https://hqjt.hit.edu.cn/'),
  MarketWebPreset('哈工大图书馆', 'https://lib.hit.edu.cn/'),
];

const quickSearchPresets = <String>[
  '正心楼封楼',
  '硕博答辩',
  '奖助学金',
  '寒假放假',
  '开题中期',
  '停水停电',
];

const defaultMarketWatchKeywords = <String>[
  '封楼',
  '正心楼',
  '硕士',
  '博士',
  '答辩',
  '开题',
  '奖学金',
  '放假',
  '招聘',
  '宣讲',
];

const defaultJobMajors = <String>[];

const defaultMarketPromptHint =
    '仅依据哈尔滨工业大学官方原文提炼信息，重点突出涉及硕博研究生、封楼/教室变动、培养答辩、奖助学金及招聘岗位的具体时间、地点、对象与截止日期。';

class MarketAiConfig {
  String baseUrl;
  String apiKey;
  String model;
  String feedUrl;
  String feedAuthHeader;
  String marketWebUrl;
  List<String> watchKeywords;
  String customPromptHint;
  List<String> enabledSourceIds;
  List<String> customRssUrls;
  List<String> jobMajorKeywords;
  bool jobMasterOnly;
  bool hideRoutineNotices;
  bool enableAiSearch;

  MarketAiConfig({
    this.baseUrl = 'https://api.deepseek.com/v1',
    this.apiKey = '',
    this.model = 'deepseek-chat',
    this.feedUrl = '',
    this.feedAuthHeader = '',
    this.marketWebUrl = 'https://today.hit.edu.cn/category/10',
    List<String>? watchKeywords,
    this.customPromptHint = defaultMarketPromptHint,
    List<String>? enabledSourceIds,
    List<String>? customRssUrls,
    List<String>? jobMajorKeywords,
    this.jobMasterOnly = true,
    this.hideRoutineNotices = true,
    this.enableAiSearch = true,
  })  : watchKeywords = watchKeywords ?? [...defaultMarketWatchKeywords],
        enabledSourceIds = enabledSourceIds ?? getDefaultEnabledSourceIds(),
        customRssUrls = customRssUrls ?? <String>[],
        jobMajorKeywords = jobMajorKeywords ?? <String>[];

  bool hasAiReady() =>
      baseUrl.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty &&
      model.trim().isNotEmpty;

  bool hasFeedUrl() {
    final u = feedUrl.trim();
    return u.startsWith('http://') || u.startsWith('https://');
  }

  bool isSourceEnabled(String sourceId) => enabledSourceIds.contains(sourceId);

  Map<String, dynamic> toJson() => {
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'feedUrl': feedUrl,
        'feedAuthHeader': feedAuthHeader,
        'marketWebUrl': marketWebUrl,
        'watchKeywords': watchKeywords,
        'customPromptHint': customPromptHint,
        'enabledSourceIds': enabledSourceIds,
        'customRssUrls': customRssUrls,
        'jobMajorKeywords': jobMajorKeywords,
        'jobMasterOnly': jobMasterOnly,
        'hideRoutineNotices': hideRoutineNotices,
        'enableAiSearch': enableAiSearch,
      };

  factory MarketAiConfig.fromJson(Map<String, dynamic> j) {
    final cfg = MarketAiConfig();
    final baseUrl = asString(j['baseUrl']).trim();
    if (baseUrl.isNotEmpty) cfg.baseUrl = baseUrl;
    cfg.apiKey = asString(j['apiKey']);
    final model = asString(j['model']).trim();
    if (model.isNotEmpty) cfg.model = model;
    cfg.feedUrl = asString(j['feedUrl']);
    cfg.feedAuthHeader = asString(j['feedAuthHeader']);
    final webUrl = asString(j['marketWebUrl']).trim();
    if (webUrl.isNotEmpty && !webUrl.contains('zanao.com')) {
      cfg.marketWebUrl = webUrl;
    }
    final hint = asString(j['customPromptHint']).trim();
    if (hint.isNotEmpty) cfg.customPromptHint = hint;
    final rawKw = j['watchKeywords'];
    if (rawKw is List && rawKw.isNotEmpty) {
      cfg.watchKeywords = asStringList(rawKw);
    }
    final rawSources = j['enabledSourceIds'];
    if (rawSources is List) {
      cfg.enabledSourceIds = sanitizeEnabledSourceIds(asStringList(rawSources));
    }
    final rawCustomRss = j['customRssUrls'];
    if (rawCustomRss is List) {
      cfg.customRssUrls = asStringList(rawCustomRss);
    }
    final rawJobMajors = j['jobMajorKeywords'];
    if (rawJobMajors is List) {
      cfg.jobMajorKeywords = asStringList(rawJobMajors);
    }
    if (j['jobMasterOnly'] is bool) cfg.jobMasterOnly = j['jobMasterOnly'] == true;
    if (j['hideRoutineNotices'] is bool) {
      cfg.hideRoutineNotices = j['hideRoutineNotices'] == true;
    }
    if (j['enableAiSearch'] is bool) cfg.enableAiSearch = j['enableAiSearch'] == true;
    return cfg;
  }
}
