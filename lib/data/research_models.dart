import 'json_helpers.dart';
import 'models.dart';

const hitThesisLatexUrl = 'https://github.com/hithesis/hithesis';
const hitThesisTypstUrl = 'https://github.com/chosertech/HIT-Thesis-Typst';
const hitCwcUrl = 'https://cwc.hit.edu.cn/WFManager/home3.jsp';

class TrackOption {
  const TrackOption({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.creditGoal,
    required this.talkTarget,
    required this.desc,
  });

  final String id;
  final String label;
  final String shortLabel;
  final int creditGoal;
  final int talkTarget;
  final String desc;
}

class BaseOption {
  const BaseOption({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.cityKey,
    required this.officialUrl,
    required this.officialName,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String cityKey;
  final String officialUrl;
  final String officialName;
}

const gradTrackOptions = <TrackOption>[
  TrackOption(
    id: 'master_academic',
    label: '学术硕士',
    shortLabel: '学硕',
    creditGoal: 32,
    talkTarget: 6,
    desc: '校本部课程+科研双轨培养',
  ),
  TrackOption(
    id: 'master_prof',
    label: '专业硕士',
    shortLabel: '专硕',
    creditGoal: 32,
    talkTarget: 6,
    desc: '课程学习+工程专业实践',
  ),
  TrackOption(
    id: 'phd_academic',
    label: '学术博士',
    shortLabel: '学博',
    creditGoal: 14,
    talkTarget: 10,
    desc: '学科综合考·开题·中期·盲审全周期',
  ),
  TrackOption(
    id: 'phd_nsee',
    label: '工程博士 / 卓工专项',
    shortLabel: '卓工专项',
    creditGoal: 14,
    talkTarget: 10,
    desc: '校企双导师·入企实践·多元实践成果',
  ),
  TrackOption(
    id: 'phd_direct',
    label: '直博生',
    shortLabel: '直博',
    creditGoal: 38,
    talkTarget: 12,
    desc: '硕博贯通学分+博士全周期培养',
  ),
];

const gradBaseOptions = <BaseOption>[
  BaseOption(
    id: 'harbin',
    label: '哈尔滨校本部',
    shortLabel: '哈尔滨本部',
    cityKey: 'harbin',
    officialUrl: 'https://hitgs.hit.edu.cn/',
    officialName: '哈工大研究生院',
  ),
  BaseOption(
    id: 'zhengzhou',
    label: '郑州高等研究院',
    shortLabel: '郑州高研院',
    cityKey: 'zhengzhou',
    officialUrl: 'https://zri.hit.edu.cn/',
    officialName: '郑州高等研究院官网',
  ),
  BaseOption(
    id: 'chongqing',
    label: '重庆研究院',
    shortLabel: '重庆研究院',
    cityKey: 'chongqing',
    officialUrl: 'https://cri.hit.edu.cn/',
    officialName: '重庆研究院官网',
  ),
  BaseOption(
    id: 'suzhou',
    label: '苏州高等研究院',
    shortLabel: '苏州高研院',
    cityKey: 'suzhou',
    officialUrl: 'https://sri.hit.edu.cn/',
    officialName: '苏州高等研究院官网',
  ),
  BaseOption(
    id: 'beijing',
    label: '北京研究院',
    shortLabel: '北京研究院',
    cityKey: 'beijing',
    officialUrl: 'https://today.hit.edu.cn/taxonomy/term/40662',
    officialName: '北京研究院通知栏',
  ),
  BaseOption(
    id: 'enterprise',
    label: '企业联培基地',
    shortLabel: '企业基地',
    cityKey: 'beijing',
    officialUrl: 'http://nsee.hit.edu.cn/',
    officialName: '国家卓越工程师学院',
  ),
];

const enterpriseCityKeys = <String>[
  'beijing',
  'shanghai',
  'shenzhen',
  'zhengzhou',
  'chongqing',
  'suzhou',
  'harbin',
  'weihai',
];

const enterpriseCityLabels = <String>[
  '北京',
  '上海',
  '深圳',
  '郑州',
  '重庆',
  '苏州',
  '哈尔滨',
  '威海',
];

class GradProfileConfig {
  String track;
  String baseId;
  String enterpriseCityKey;
  String customBaseName;
  int talkTarget;
  String schoolAdvisor;
  String enterpriseAdvisor;
  bool configured;

  GradProfileConfig({
    this.track = 'master_academic',
    this.baseId = 'harbin',
    this.enterpriseCityKey = 'beijing',
    this.customBaseName = '',
    this.talkTarget = 6,
    this.schoolAdvisor = '',
    this.enterpriseAdvisor = '',
    this.configured = false,
  });

  GradProfileConfig copyWith({
    String? track,
    String? baseId,
    String? enterpriseCityKey,
    String? customBaseName,
    int? talkTarget,
    String? schoolAdvisor,
    String? enterpriseAdvisor,
    bool? configured,
  }) =>
      GradProfileConfig(
        track: track ?? this.track,
        baseId: baseId ?? this.baseId,
        enterpriseCityKey: enterpriseCityKey ?? this.enterpriseCityKey,
        customBaseName: customBaseName ?? this.customBaseName,
        talkTarget: talkTarget ?? this.talkTarget,
        schoolAdvisor: schoolAdvisor ?? this.schoolAdvisor,
        enterpriseAdvisor: enterpriseAdvisor ?? this.enterpriseAdvisor,
        configured: configured ?? this.configured,
      );

  Map<String, dynamic> toJson() => {
        'track': track,
        'baseId': baseId,
        'enterpriseCityKey': enterpriseCityKey,
        'customBaseName': customBaseName,
        'talkTarget': talkTarget,
        'schoolAdvisor': schoolAdvisor,
        'enterpriseAdvisor': enterpriseAdvisor,
        'configured': configured,
      };

  factory GradProfileConfig.fromJson(Map<String, dynamic> m) => GradProfileConfig(
        track: ResearchHubHelper.normalizeTrackId(asString(m['track'], 'master_academic')),
        baseId: asString(m['baseId'], 'harbin'),
        enterpriseCityKey: asString(m['enterpriseCityKey'], 'beijing'),
        customBaseName: asString(m['customBaseName']),
        talkTarget: asInt(m['talkTarget'], 6).clamp(1, 100),
        schoolAdvisor: asString(m['schoolAdvisor']),
        enterpriseAdvisor: asString(m['enterpriseAdvisor']),
        configured: asBool(m['configured']),
      );
}

class MilestoneCheckItem {
  String id;
  String text;
  bool done;

  MilestoneCheckItem({
    String? id,
    this.text = '',
    this.done = false,
  }) : id = (id != null && id.isNotEmpty) ? id : generateId('chk');

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'done': done,
      };

  factory MilestoneCheckItem.fromJson(Map<String, dynamic> m) => MilestoneCheckItem(
        id: asString(m['id']),
        text: asString(m['text']),
        done: asBool(m['done']),
      );
}

class CultivationMilestone {
  String id;
  String title;
  String stage;

  /// 'todo' | 'doing' | 'done'
  String status;
  String targetDateYmd;
  String note;
  List<MilestoneCheckItem> checklist;
  String templateLabel;
  String templateUrl;
  String linkedNoticeUrl;

  CultivationMilestone({
    String? id,
    this.title = '',
    this.stage = '',
    this.status = 'todo',
    this.targetDateYmd = '',
    this.note = '',
    List<MilestoneCheckItem>? checklist,
    this.templateLabel = '',
    this.templateUrl = '',
    this.linkedNoticeUrl = '',
  })  : id = (id != null && id.isNotEmpty) ? id : generateId('ms'),
        checklist = checklist ?? <MilestoneCheckItem>[];

  bool get completed => status == 'done';
  set completed(bool v) => status = v ? 'done' : 'todo';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'stage': stage,
        'status': status,
        'targetDateYmd': targetDateYmd,
        'note': note,
        'checklist': checklist.map((e) => e.toJson()).toList(),
        'templateLabel': templateLabel,
        'templateUrl': templateUrl,
        'linkedNoticeUrl': linkedNoticeUrl,
      };

  factory CultivationMilestone.fromJson(Map<String, dynamic> m) {
    var st = asString(m['status']);
    if (st != 'todo' && st != 'doing' && st != 'done') {
      st = asBool(m['completed']) ? 'done' : 'todo';
    }
    final target = asString(m['targetDateYmd']).isNotEmpty
        ? asString(m['targetDateYmd'])
        : asString(m['dueText']);
    return CultivationMilestone(
      id: asString(m['id']),
      title: asString(m['title']),
      stage: asString(m['stage']),
      status: st,
      targetDateYmd: ResearchHubHelper.parseYmdMs(target) > 0 ? target : '',
      note: asString(m['note']),
      checklist: m['checklist'] is List
          ? (m['checklist'] as List).map((e) => MilestoneCheckItem.fromJson(asMap(e))).toList()
          : <MilestoneCheckItem>[],
      templateLabel: asString(m['templateLabel']),
      templateUrl: asString(m['templateUrl']),
      linkedNoticeUrl: asString(m['linkedNoticeUrl']),
    );
  }
}

class AcademicTalkItem {
  String id;
  String title;
  String dateYmd;
  String speaker;
  String location;
  String sourceUrl;
  int createdAt;

  AcademicTalkItem({
    String? id,
    this.title = '',
    this.dateYmd = '',
    this.speaker = '',
    this.location = '',
    this.sourceUrl = '',
    int? createdAt,
  })  : id = (id != null && id.isNotEmpty) ? id : generateId('talk'),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dateYmd': dateYmd,
        'speaker': speaker,
        'location': location,
        'sourceUrl': sourceUrl,
        'createdAt': createdAt,
      };

  factory AcademicTalkItem.fromJson(Map<String, dynamic> m) => AcademicTalkItem(
        id: asString(m['id']),
        title: asString(m['title']),
        dateYmd: asString(m['dateYmd']).isNotEmpty ? asString(m['dateYmd']) : asString(m['dateText']),
        speaker: asString(m['speaker']),
        location: asString(m['location']),
        sourceUrl: asString(m['sourceUrl']),
        createdAt: asInt(m['createdAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class ResearchOutputItem {
  String id;

  /// 'paper' | 'patent' | 'report' | 'prototype'
  String kind;
  String title;
  String venue;
  String rankTag;

  /// 'idea' | 'writing' | 'submitted' | 'rebuttal' | 'accepted'
  String status;
  String abstractDdlYmd;
  String fullDdlYmd;
  String rebuttalDdlYmd;
  String note;
  int updatedAt;

  ResearchOutputItem({
    String? id,
    this.kind = 'paper',
    this.title = '',
    this.venue = '',
    this.rankTag = '',
    this.status = 'writing',
    this.abstractDdlYmd = '',
    this.fullDdlYmd = '',
    this.rebuttalDdlYmd = '',
    this.note = '',
    int? updatedAt,
  })  : id = (id != null && id.isNotEmpty) ? id : generateId('out'),
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'venue': venue,
        'rankTag': rankTag,
        'status': status,
        'abstractDdlYmd': abstractDdlYmd,
        'fullDdlYmd': fullDdlYmd,
        'rebuttalDdlYmd': rebuttalDdlYmd,
        'note': note,
        'updatedAt': updatedAt,
      };

  factory ResearchOutputItem.fromJson(Map<String, dynamic> m) {
    var st = asString(m['status']);
    if (st.isEmpty) {
      final legacy = asString(m['stage'], 'writing');
      st = legacy == 'drafting' ? 'writing' : legacy;
    }
    if (!const ['idea', 'writing', 'submitted', 'rebuttal', 'accepted'].contains(st)) {
      st = 'writing';
    }
    var kd = asString(m['kind'], 'paper');
    if (!const ['paper', 'patent', 'report', 'prototype'].contains(kd)) {
      kd = 'paper';
    }
    return ResearchOutputItem(
      id: asString(m['id']),
      kind: kd,
      title: asString(m['title']),
      venue: asString(m['venue']),
      rankTag: asString(m['rankTag']),
      status: st,
      abstractDdlYmd: asString(m['abstractDdlYmd']),
      fullDdlYmd: asString(m['fullDdlYmd']).isNotEmpty ? asString(m['fullDdlYmd']) : asString(m['deadline']),
      rebuttalDdlYmd: asString(m['rebuttalDdlYmd']),
      note: asString(m['note']),
      updatedAt: asInt(m['updatedAt'], DateTime.now().millisecondsSinceEpoch),
    );
  }
}

class DeadlinePresetItem {
  const DeadlinePresetItem({
    required this.id,
    required this.title,
    required this.fullName,
    required this.domain,
    required this.rankTag,
    required this.typicalCycle,
    required this.defaultAbstractYmd,
    required this.defaultFullYmd,
    required this.defaultRebuttalYmd,
    required this.url,
  });

  final String id;
  final String title;
  final String fullName;
  final String domain;
  final String rankTag;
  final String typicalCycle;
  final String defaultAbstractYmd;
  final String defaultFullYmd;
  final String defaultRebuttalYmd;
  final String url;
}

const curatedDeadlinePresets = <DeadlinePresetItem>[
  DeadlinePresetItem(
    id: 'icra',
    title: 'ICRA',
    fullName: 'IEEE Intl. Conf. on Robotics and Automation',
    domain: '机器人/机电',
    rankTag: '顶会 · Robotics',
    typicalCycle: '每年 9 月截稿 · 次年 5 月开会',
    defaultAbstractYmd: '',
    defaultFullYmd: '2027-09-15',
    defaultRebuttalYmd: '2028-01-20',
    url: 'https://www.ieee-ras.org/conferences-workshops/fully-sponsored/icra',
  ),
  DeadlinePresetItem(
    id: 'iros',
    title: 'IROS',
    fullName: 'IEEE/RSJ Intl. Conf. on Intelligent Robots and Systems',
    domain: '机器人/机电',
    rankTag: '顶会 · Robotics',
    typicalCycle: '每年 3 月截稿 · 10 月开会',
    defaultAbstractYmd: '',
    defaultFullYmd: '2027-03-01',
    defaultRebuttalYmd: '2027-06-25',
    url: 'https://www.ieee-ras.org/conferences-workshops/financially-co-sponsored/iros',
  ),
  DeadlinePresetItem(
    id: 'cdc',
    title: 'IEEE CDC',
    fullName: 'IEEE Conference on Decision and Control',
    domain: '控制/航天',
    rankTag: '顶会 · Control',
    typicalCycle: '每年 3 月截稿 · 12 月开会',
    defaultAbstractYmd: '',
    defaultFullYmd: '2027-03-20',
    defaultRebuttalYmd: '',
    url: 'https://ieeecss.org/conferences/cdc',
  ),
  DeadlinePresetItem(
    id: 'scitech',
    title: 'AIAA SciTech',
    fullName: 'AIAA SciTech Forum (Aerospace)',
    domain: '航天/力学',
    rankTag: '顶会 · Aerospace',
    typicalCycle: '每年 5 月摘要 · 11 月全文',
    defaultAbstractYmd: '2027-05-20',
    defaultFullYmd: '2027-11-15',
    defaultRebuttalYmd: '',
    url: 'https://www.aiaa.org/SciTech',
  ),
  DeadlinePresetItem(
    id: 'cvpr',
    title: 'CVPR',
    fullName: 'IEEE/CVF Computer Vision and Pattern Recognition',
    domain: 'AI/视觉',
    rankTag: 'CCF-A',
    typicalCycle: '每年 11 月截稿 · 1 月 Rebuttal',
    defaultAbstractYmd: '2027-11-08',
    defaultFullYmd: '2027-11-15',
    defaultRebuttalYmd: '2028-01-25',
    url: 'https://ccfddl.com/',
  ),
  DeadlinePresetItem(
    id: 'icml',
    title: 'ICML',
    fullName: 'International Conference on Machine Learning',
    domain: 'AI/机器学习',
    rankTag: 'CCF-A',
    typicalCycle: '每年 1 月底截稿 · 3 月 Rebuttal',
    defaultAbstractYmd: '2027-01-25',
    defaultFullYmd: '2027-02-01',
    defaultRebuttalYmd: '2027-03-28',
    url: 'https://ccfddl.com/',
  ),
  DeadlinePresetItem(
    id: 'neurips',
    title: 'NeurIPS',
    fullName: 'Neural Information Processing Systems',
    domain: 'AI/机器学习',
    rankTag: 'CCF-A',
    typicalCycle: '每年 5 月截稿 · 8 月 Rebuttal',
    defaultAbstractYmd: '2027-05-12',
    defaultFullYmd: '2027-05-18',
    defaultRebuttalYmd: '2027-08-05',
    url: 'https://ccfddl.com/',
  ),
  DeadlinePresetItem(
    id: 'acl',
    title: 'ACL / ARR',
    fullName: 'Association for Computational Linguistics',
    domain: 'NLP/计算',
    rankTag: 'CCF-A',
    typicalCycle: 'ARR 滚动截稿（2/4/6/8/10/12 月）',
    defaultAbstractYmd: '',
    defaultFullYmd: '2027-02-15',
    defaultRebuttalYmd: '2027-03-25',
    url: 'https://ccfddl.com/',
  ),
  DeadlinePresetItem(
    id: 'ccs',
    title: 'ACM CCS',
    fullName: 'Computer and Communications Security',
    domain: '网安/系统',
    rankTag: 'CCF-A',
    typicalCycle: '每年 1 月 / 4 月两轮截稿',
    defaultAbstractYmd: '2027-01-08',
    defaultFullYmd: '2027-01-15',
    defaultRebuttalYmd: '2027-03-10',
    url: 'https://ccfddl.com/',
  ),
  DeadlinePresetItem(
    id: 'nsfc_phd',
    title: '国自然博士生项目',
    fullName: '国家自然科学基金青年学生基础研究项目（博士生）',
    domain: '基金/专项',
    rankTag: '国家级基金',
    typicalCycle: '校内通常 9-10 月遴选申报',
    defaultAbstractYmd: '',
    defaultFullYmd: '2027-10-15',
    defaultRebuttalYmd: '',
    url: 'https://hitgs.hit.edu.cn/',
  ),
];

class PracticeLogEntry {
  String id;
  String dateYmd;
  String periodLabel;
  String workDone;
  String issues;
  String advisorFeedback;
  int createdAt;

  PracticeLogEntry({
    String? id,
    this.dateYmd = '',
    this.periodLabel = '',
    this.workDone = '',
    this.issues = '',
    this.advisorFeedback = '',
    int? createdAt,
  })  : id = (id != null && id.isNotEmpty) ? id : generateId('plog'),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateYmd': dateYmd,
        'periodLabel': periodLabel,
        'workDone': workDone,
        'issues': issues,
        'advisorFeedback': advisorFeedback,
        'createdAt': createdAt,
      };

  factory PracticeLogEntry.fromJson(Map<String, dynamic> m) => PracticeLogEntry(
        id: asString(m['id']),
        dateYmd: asString(m['dateYmd']).isNotEmpty ? asString(m['dateYmd']) : asString(m['dateText']),
        periodLabel: asString(m['periodLabel']).isNotEmpty ? asString(m['periodLabel']) : asString(m['company']),
        workDone: asString(m['workDone']).isNotEmpty ? asString(m['workDone']) : asString(m['summary']),
        issues: asString(m['issues']),
        advisorFeedback: asString(m['advisorFeedback']),
        createdAt: asInt(m['createdAt'], DateTime.now().millisecondsSinceEpoch),
      );
}

class ReimbursementItem {
  String id;
  String title;

  /// '补贴' | '差旅' | '测试费' | '版面费' | '耗材'
  String category;
  double amountYuan;

  /// 'pending' | 'processing' | 'paid'
  String status;
  String dateYmd;
  String voucherNo;
  String note;

  ReimbursementItem({
    String? id,
    this.title = '',
    this.category = '差旅',
    this.amountYuan = 0,
    this.status = 'pending',
    this.dateYmd = '',
    this.voucherNo = '',
    this.note = '',
  }) : id = (id != null && id.isNotEmpty) ? id : generateId('reimb');

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amountYuan': amountYuan,
        'status': status,
        'dateYmd': dateYmd,
        'voucherNo': voucherNo,
        'note': note,
      };

  factory ReimbursementItem.fromJson(Map<String, dynamic> m) => ReimbursementItem(
        id: asString(m['id']),
        title: asString(m['title']),
        category: asString(m['category'], '差旅'),
        amountYuan: asDouble(m['amountYuan']),
        status: const ['pending', 'processing', 'paid'].contains(asString(m['status']))
            ? asString(m['status'])
            : 'pending',
        dateYmd: asString(m['dateYmd']),
        voucherNo: asString(m['voucherNo']),
        note: asString(m['note']),
      );
}

class OutputDeadlineInfo {
  const OutputDeadlineInfo({
    required this.label,
    required this.ymd,
    required this.days,
  });

  final String label;
  final String ymd;
  final int days;
}

class ResearchHeroSummary {
  const ResearchHeroSummary({
    required this.hasFocus,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.countdownText,
    required this.isUrgent,
    required this.targetTab,
    required this.doneMilestones,
    required this.totalMilestones,
  });

  final bool hasFocus;
  final String badge;
  final String title;
  final String subtitle;
  final String countdownText;
  final bool isUrgent;
  final int targetTab; // 0=timeline, 1=talks, 2=outputs, 3=practice
  final int doneMilestones;
  final int totalMilestones;
}

class ReimbursementSummary {
  const ReimbursementSummary({
    required this.pendingTotal,
    required this.processingTotal,
    required this.paidTotal,
    required this.pendingCount,
  });

  final double pendingTotal;
  final double processingTotal;
  final double paidTotal;
  final int pendingCount;
}

class ResearchHubState {
  String initializedTrack;
  List<CultivationMilestone> milestones;
  List<AcademicTalkItem> talks;
  List<ResearchOutputItem> outputs;
  List<PracticeLogEntry> practiceLogs;
  List<ReimbursementItem> reimbursements;

  ResearchHubState({
    this.initializedTrack = '',
    List<CultivationMilestone>? milestones,
    List<AcademicTalkItem>? talks,
    List<ResearchOutputItem>? outputs,
    List<PracticeLogEntry>? practiceLogs,
    List<ReimbursementItem>? reimbursements,
  })  : milestones = milestones ?? <CultivationMilestone>[],
        talks = talks ?? <AcademicTalkItem>[],
        outputs = outputs ?? <ResearchOutputItem>[],
        practiceLogs = practiceLogs ?? <PracticeLogEntry>[],
        reimbursements = reimbursements ?? <ReimbursementItem>[];

  String get track => initializedTrack.isNotEmpty ? initializedTrack : 'master_academic';
  String get trackTitle => ResearchHubHelper.trackLabel(track);

  static ResearchHubState createDefault({String track = 'master_academic'}) {
    final normalized = ResearchHubHelper.normalizeTrackId(track);
    return ResearchHubState(
      initializedTrack: normalized,
      milestones: ResearchHubHelper.defaultMilestonesForTrack(normalized),
    );
  }

  Map<String, dynamic> toJson() => {
        'initializedTrack': initializedTrack,
        'milestones': milestones.map((e) => e.toJson()).toList(),
        'talks': talks.map((e) => e.toJson()).toList(),
        'outputs': outputs.map((e) => e.toJson()).toList(),
        'practiceLogs': practiceLogs.map((e) => e.toJson()).toList(),
        'reimbursements': reimbursements.map((e) => e.toJson()).toList(),
      };

  factory ResearchHubState.fromJson(Map<String, dynamic> m) {
    final rawTrack = asString(m['initializedTrack']).isNotEmpty
        ? asString(m['initializedTrack'])
        : asString(m['track'], 'master_academic');
    final normTrack = ResearchHubHelper.normalizeTrackId(rawTrack);
    final ms = m['milestones'] is List
        ? (m['milestones'] as List).map((e) => CultivationMilestone.fromJson(asMap(e))).toList()
        : <CultivationMilestone>[];
    return ResearchHubState(
      initializedTrack: normTrack,
      milestones: ms.isNotEmpty ? ms : ResearchHubHelper.defaultMilestonesForTrack(normTrack),
      talks: m['talks'] is List
          ? (m['talks'] as List).map((e) => AcademicTalkItem.fromJson(asMap(e))).toList()
          : <AcademicTalkItem>[],
      outputs: m['outputs'] is List
          ? (m['outputs'] as List).map((e) => ResearchOutputItem.fromJson(asMap(e))).toList()
          : <ResearchOutputItem>[],
      practiceLogs: m['practiceLogs'] is List
          ? (m['practiceLogs'] as List).map((e) => PracticeLogEntry.fromJson(asMap(e))).toList()
          : <PracticeLogEntry>[],
      reimbursements: m['reimbursements'] is List
          ? (m['reimbursements'] as List).map((e) => ReimbursementItem.fromJson(asMap(e))).toList()
          : <ReimbursementItem>[],
    );
  }
}

class ResearchHubHelper {
  static String normalizeTrackId(String raw) {
    switch (raw.trim()) {
      case 'master':
      case 'master_academic':
        return 'master_academic';
      case 'master_prof':
        return 'master_prof';
      case 'phd_academic':
        return 'phd_academic';
      case 'phd_special':
      case 'phd_nsee':
        return 'phd_nsee';
      case 'phd_direct':
        return 'phd_direct';
      default:
        return 'master_academic';
    }
  }

  static TrackOption trackOption(String id) {
    final norm = normalizeTrackId(id);
    for (final o in gradTrackOptions) {
      if (o.id == norm) return o;
    }
    return gradTrackOptions.first;
  }

  static BaseOption baseOption(String id) {
    for (final b in gradBaseOptions) {
      if (b.id == id) return b;
    }
    return gradBaseOptions.first;
  }

  static String trackLabel(String id) => trackOption(id).label;
  static String trackShortLabel(String id) => trackOption(id).shortLabel;

  static String baseLabel(GradProfileConfig p) {
    if (p.baseId == 'enterprise' && p.customBaseName.trim().isNotEmpty) {
      return p.customBaseName.trim();
    }
    return baseOption(p.baseId).label;
  }

  static String baseShortLabel(GradProfileConfig p) {
    if (p.baseId == 'enterprise' && p.customBaseName.trim().isNotEmpty) {
      final s = p.customBaseName.trim();
      return s.length > 8 ? '${s.substring(0, 8)}…' : s;
    }
    return baseOption(p.baseId).shortLabel;
  }

  static String profileBadgeText(GradProfileConfig p) =>
      '${trackShortLabel(p.track)} · ${baseShortLabel(p)}';

  static String effectiveWeatherCityKey(GradProfileConfig p) =>
      p.baseId == 'enterprise' ? p.enterpriseCityKey : baseOption(p.baseId).cityKey;

  static bool isPhdOrSpecial(String track) {
    final n = normalizeTrackId(track);
    return n == 'phd_academic' || n == 'phd_nsee' || n == 'phd_direct';
  }

  static bool isRemoteBase(String baseId) => baseId != 'harbin';

  static int recommendedCreditGoal(String track) => trackOption(track).creditGoal;
  static int recommendedTalkTarget(String track) => trackOption(track).talkTarget;

  static List<String> recommendedMarketSourceIds(GradProfileConfig profile) {
    final ids = <String>['hitgs_notice', 'hitgs_cultivate', 'hitgs_degree', 'hitgs_award'];
    if (isPhdOrSpecial(profile.track)) {
      ids.addAll(['hitgs_academic', 'off_hitcam', 'off_keyan']);
    }
    if (normalizeTrackId(profile.track) == 'phd_nsee') {
      ids.addAll(['col_nsee', 'hitgs_engdoc']);
    }
    switch (profile.baseId) {
      case 'zhengzhou':
        ids.addAll(['off_zz', 'off_cwc']);
        break;
      case 'chongqing':
        ids.addAll(['off_cq', 'off_cwc']);
        break;
      case 'suzhou':
        ids.addAll(['off_sz', 'off_cwc']);
        break;
      case 'beijing':
        ids.addAll(['off_bj', 'off_cwc']);
        break;
      case 'enterprise':
        ids.addAll(['col_nsee', 'hitgs_engdoc', 'off_cwc']);
        break;
    }
    return ids.toSet().toList();
  }

  static List<String> recommendedRadarKeywords(GradProfileConfig profile) {
    final kws = <String>['开题', '中期', '答辩', '奖学金'];
    if (isPhdOrSpecial(profile.track)) {
      kws.addAll(['盲审', '预答辩', '学术报告', '博士']);
    }
    if (normalizeTrackId(profile.track) == 'phd_nsee') {
      kws.addAll(['卓越工程师', '工程硕博', '入企实践', '实践成果']);
    }
    if (isRemoteBase(profile.baseId)) {
      kws.addAll(['补贴', '报销', '离校备案', '请销假']);
    }
    return kws.toSet().toList();
  }

  static List<MilestoneCheckItem> blindReviewChecklist() => [
        MilestoneCheckItem(id: 'br_1', text: '封面与扉页已去除作者姓名、学号及导师姓名'),
        MilestoneCheckItem(id: 'br_2', text: '页眉/页脚与正文已去除“本人导师”“XX教授课题组”等可识别信息'),
        MilestoneCheckItem(id: 'br_3', text: '已去除资助项目基金号（如国家自然科学基金号、企业横向编号）'),
        MilestoneCheckItem(id: 'br_4', text: '攻读学位期间发表论文列表已隐去作者姓名（仅保留第几作者）'),
        MilestoneCheckItem(id: 'br_5', text: '盲审版已删去致谢页、个人简历及独创性声明签名页'),
        MilestoneCheckItem(id: 'br_6', text: '已清理 PDF 文档属性中的作者/单位元数据并核查查重报告'),
      ];

  static List<CultivationMilestone> defaultMilestonesForTrack(String track) {
    final norm = normalizeTrackId(track);
    if (norm == 'phd_academic' || norm == 'phd_direct') {
      final isDirect = norm == 'phd_direct';
      return [
        CultivationMilestone(
          id: 'phd_plan',
          title: '制定个人培养计划',
          stage: '第1学期',
          note: '与导师确认学位课与跨学科选修课清单，在 yjsgl 提交审核',
        ),
        CultivationMilestone(
          id: 'phd_credit',
          title: isDirect ? '修满直博学分（参考 38 学分）' : '修满博士学分（参考 14 学分）',
          stage: '第1-2学年',
          note: '核对公共必修、学科基础与专业课学分是否达标',
        ),
        CultivationMilestone(
          id: 'phd_qualify',
          title: '学科综合考试 / 资格考核',
          stage: '第2-3学期',
          note: '完成学科笔试/口试考核，记录考核成绩与专家意见',
          checklist: [
            MilestoneCheckItem(id: 'q_1', text: '确认学院综合考试大纲与时间表'),
            MilestoneCheckItem(id: 'q_2', text: '整理近 3 年核心领域文献综述笔记'),
          ],
        ),
        CultivationMilestone(
          id: 'phd_proposal',
          title: '博士学位论文开题报告',
          stage: '第2学年末前',
          note: '选题需明确创新点与可行性，在系统提交开题报告并组织专家评审',
          checklist: [
            MilestoneCheckItem(id: 'p_1', text: '完成国内外研究现状调研与技术路线图'),
            MilestoneCheckItem(id: 'p_2', text: '导师审阅签字并在研究生管理系统提交申请'),
            MilestoneCheckItem(id: 'p_3', text: '完成开题答辩并按专家意见修订归档'),
          ],
          templateLabel: 'hithesis 哈工大官方 LaTeX 模板',
          templateUrl: hitThesisLatexUrl,
        ),
        CultivationMilestone(
          id: 'phd_midterm',
          title: '博士中期检查与年度进展',
          stage: '第3学年',
          note: '汇报阶段性科研成果、论文发表进度及后续攻关计划',
          checklist: [
            MilestoneCheckItem(id: 'm_1', text: '整理已发表/在投论文及实验数据支撑'),
            MilestoneCheckItem(id: 'm_2', text: '准备中期考核 PPT 并提交年度进展报告'),
          ],
        ),
        CultivationMilestone(
          id: 'phd_talks',
          title: '学术活动与前沿报告达标',
          stage: '全周期',
          note: '在「学术报告」页累计打卡并按学院要求提交考核记录',
        ),
        CultivationMilestone(
          id: 'phd_predef',
          title: '博士学位论文预答辩',
          stage: '答辩前3-6个月',
          note: '邀请本学科专家全面把关论文结构、创新点与图表规范',
          checklist: [
            MilestoneCheckItem(id: 'pd_1', text: '论文初稿完整成文并通过导师审阅'),
            MilestoneCheckItem(id: 'pd_2', text: '逐条记录预答辩专家修改意见并形成修改对照表'),
          ],
          templateLabel: 'HIT-Thesis-Typst 现代排版模板',
          templateUrl: hitThesisTypstUrl,
        ),
        CultivationMilestone(
          id: 'phd_blind',
          title: '查重与双盲送审（隐名自检）',
          stage: '答辩前2-3个月',
          note: '通过系统查重与双盲评审，务必逐项核对下方隐名自检清单',
          checklist: blindReviewChecklist(),
          templateLabel: 'hithesis 盲审配置参考',
          templateUrl: hitThesisLatexUrl,
        ),
        CultivationMilestone(
          id: 'phd_defense',
          title: '正式答辩、学位申请与离校归档',
          stage: '毕业季',
          note: '完成正式答辩、最终版论文图书馆提交与离校审批',
        ),
      ];
    }

    if (norm == 'phd_nsee') {
      return [
        CultivationMilestone(
          id: 'nsee_advisors',
          title: '校企双导师确认与联合培养协议',
          stage: '第1学期',
          note: '明确校内导师与企业/基地导师分工，同步签署保密与联培协议',
          checklist: [
            MilestoneCheckItem(id: 'na_1', text: '确认校内导师与企业/基地导师联系方式'),
            MilestoneCheckItem(id: 'na_2', text: '完成国家卓越工程师学院培养计划录入'),
          ],
        ),
        CultivationMilestone(
          id: 'nsee_credit',
          title: '校内课程学分达标（参考 14 学分）',
          stage: '第1学年',
          note: '集中完成学位课与工程前沿课程，为入企实践做好准备',
        ),
        CultivationMilestone(
          id: 'nsee_enter',
          title: '入企/入基地专业实践报到',
          stage: '第2学年起',
          note: '完成学工离校备案、基地报到、安全保密培训与工位对接',
          checklist: [
            MilestoneCheckItem(id: 'ne_1', text: '在学工平台完成离校/入企实践备案'),
            MilestoneCheckItem(id: 'ne_2', text: '对接基地/企业补贴发放银行卡与财务报销流程'),
          ],
        ),
        CultivationMilestone(
          id: 'nsee_proposal',
          title: '工程实践选题与开题报告',
          stage: '入企后半年内',
          note: '选题须源自企业重大工程/卡脖子技术难题，评审专家组须含企业专家',
          checklist: [
            MilestoneCheckItem(id: 'np_1', text: '校企双导师共同签字确认工程选题来源'),
            MilestoneCheckItem(id: 'np_2', text: '邀请企业行业专家参与开题评审'),
            MilestoneCheckItem(id: 'np_3', text: '提交开题报告并完成涉密/脱密审查'),
          ],
          templateLabel: 'hithesis 哈工大论文模板',
          templateUrl: hitThesisLatexUrl,
        ),
        CultivationMilestone(
          id: 'nsee_midterm',
          title: '中期检查与入企实践阶段考核',
          stage: '第3学年',
          note: '提交入企实践月报汇总、企业导师鉴定意见与工程阶段成果',
          checklist: [
            MilestoneCheckItem(id: 'nm_1', text: '导出「实践与报销」中的阶段实践报告给双导师审阅'),
            MilestoneCheckItem(id: 'nm_2', text: '整理专利、技术报告、系统样机等阶段证据链'),
          ],
        ),
        CultivationMilestone(
          id: 'nsee_talks',
          title: '学术交流与工程前沿讲座达标',
          stage: '全周期',
          note: '累计完成规定次数的校内/基地前沿报告打卡',
        ),
        CultivationMilestone(
          id: 'nsee_practice_out',
          title: '多元实践成果认定 / 论文定稿',
          stage: '答辩前半年',
          note: '支持以高水平工程技术报告、发明专利、核心系统/样机或行业标准申请学位',
        ),
        CultivationMilestone(
          id: 'nsee_predef',
          title: '预答辩与脱密审查',
          stage: '答辩前3-6个月',
          note: '完成校企联合预答辩，确保公开发表与送审材料已完成企业脱密审批',
        ),
        CultivationMilestone(
          id: 'nsee_blind',
          title: '查重与双盲送审（隐名自检）',
          stage: '答辩前2-3个月',
          note: '逐项核对隐名盲审规范，特别注意去除企业内部项目编号与署名',
          checklist: blindReviewChecklist(),
          templateLabel: 'HIT-Thesis-Typst 排版模板',
          templateUrl: hitThesisTypstUrl,
        ),
        CultivationMilestone(
          id: 'nsee_defense',
          title: '正式答辩、基地结项与学位授予',
          stage: '毕业季',
          note: '完成企业实践考核归档、正式答辩与离校手续',
        ),
      ];
    }

    final isProf = norm == 'master_prof';
    return [
      CultivationMilestone(
        id: 'ms_plan',
        title: '培养计划与选课确认',
        stage: '研一上',
        note: '核对学位课与选修课，确保学分结构满足毕业要求',
      ),
      CultivationMilestone(
        id: 'ms_credit',
        title: '修满硕士课程学分（参考 32 学分）',
        stage: '研一',
        note: '在成绩页核对分类学分与加权成绩',
      ),
      CultivationMilestone(
        id: 'ms_proposal',
        title: '硕士学位论文开题报告',
        stage: '研一下/研二上',
        note: '完成文献调研、实验设计并在系统提交开题材料',
        checklist: [
          MilestoneCheckItem(id: 'mp_1', text: '完成文献综述与研究方案'),
          MilestoneCheckItem(id: 'mp_2', text: '导师审阅并在研究生管理系统提交'),
        ],
        templateLabel: 'hithesis 哈工大论文模板',
        templateUrl: hitThesisLatexUrl,
      ),
      CultivationMilestone(
        id: 'ms_midterm',
        title: isProf ? '中期检查与专业实践考核' : '硕士中期检查',
        stage: '研二',
        note: isProf ? '提交专业实践总结、实践单位考核表及论文进展' : '汇报实验进展与论文撰写计划',
      ),
      CultivationMilestone(
        id: 'ms_blind',
        title: '查重与双盲送审（隐名自检）',
        stage: '毕业学期初',
        note: '对照盲审隐名自检清单逐项排查后上传送审 PDF',
        checklist: blindReviewChecklist(),
        templateLabel: 'HIT-Thesis-Typst 排版模板',
        templateUrl: hitThesisTypstUrl,
      ),
      CultivationMilestone(
        id: 'ms_defense',
        title: '硕士正式答辩与毕业归档',
        stage: '毕业季',
        note: '完成论文终稿修订、图书馆归档与离校手续',
      ),
    ];
  }

  static int parseYmdMs(String ymd) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(ymd.trim());
    if (m == null) return 0;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return 0;
    return DateTime(y, mo, d).millisecondsSinceEpoch;
  }

  static int? daysUntilYmd(String ymd, [int? nowMs]) {
    final target = parseYmdMs(ymd);
    if (target <= 0) return null;
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    return ((target - todayStart) / 86400000).round();
  }

  static String formatDaysLeft(int? days) {
    if (days == null) return '未设日期';
    if (days < 0) return '已过 ${-days} 天';
    if (days == 0) return '就是今天';
    if (days == 1) return '明天截止';
    return '剩 $days 天';
  }

  static String todayYmd([int? nowMs]) {
    final d = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String offsetYmd(int deltaDays, [int? nowMs]) {
    final base = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final d = DateTime(base.year, base.month, base.day + deltaDays);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String outputKindLabel(String kind) {
    switch (kind) {
      case 'patent':
        return '发明专利';
      case 'report':
        return '工程报告/标准';
      case 'prototype':
        return '系统/样机';
      default:
        return '学术论文';
    }
  }

  static String outputStatusLabel(String status) {
    switch (status) {
      case 'idea':
        return '构思/实验';
      case 'writing':
        return '撰写中';
      case 'submitted':
        return '在投/实审';
      case 'rebuttal':
        return '返修中';
      case 'accepted':
        return '已录用/授权';
      default:
        return '撰写中';
    }
  }

  static String nextOutputStatus(String status) {
    const seq = ['idea', 'writing', 'submitted', 'rebuttal', 'accepted'];
    final idx = seq.indexOf(status);
    return seq[(idx + 1) % seq.length];
  }

  static String nextMilestoneStatus(String status) {
    if (status == 'todo') return 'doing';
    if (status == 'doing') return 'done';
    return 'todo';
  }

  static String nextReimbursementStatus(String status) {
    if (status == 'pending') return 'processing';
    if (status == 'processing') return 'paid';
    return 'pending';
  }

  static String reimbursementStatusLabel(String status) {
    switch (status) {
      case 'processing':
        return '审批中';
      case 'paid':
        return '已到账';
      default:
        return '待报销';
    }
  }

  static OutputDeadlineInfo? activeOutputDeadline(ResearchOutputItem item, [int? nowMs]) {
    if (item.status == 'accepted') return null;
    final candidates = <(String, String)>[
      ('Rebuttal', item.rebuttalDdlYmd),
      ('正文截稿', item.fullDdlYmd),
      ('摘要截稿', item.abstractDdlYmd),
    ];
    OutputDeadlineInfo? best;
    for (final c in candidates) {
      final days = daysUntilYmd(c.$2, nowMs);
      if (days == null || days < -3) continue;
      if (best == null || days < best.days) {
        best = OutputDeadlineInfo(label: c.$1, ymd: c.$2.trim(), days: days);
      }
    }
    return best;
  }

  static ResearchHeroSummary buildHeroSummary(
    ResearchHubState state,
    GradProfileConfig profile, [
    int? nowMs,
  ]) {
    final doneMs = state.milestones.where((m) => m.status == 'done').length;
    final totalMs = state.milestones.length;

    // 优先级 1：45 天内的论文/专利/返修截稿 DDL
    ResearchOutputItem? closestOut;
    OutputDeadlineInfo? closestDdl;
    for (final out in state.outputs) {
      final d = activeOutputDeadline(out, nowMs);
      if (d != null && d.days <= 45) {
        if (closestDdl == null || d.days < closestDdl.days) {
          closestOut = out;
          closestDdl = d;
        }
      }
    }
    if (closestOut != null && closestDdl != null) {
      return ResearchHeroSummary(
        hasFocus: true,
        badge: '${outputKindLabel(closestOut.kind)} · ${closestDdl.label}',
        title: closestOut.title,
        subtitle: '${closestOut.venue.isNotEmpty ? closestOut.venue : '科研成果'} · ${closestDdl.ymd}',
        countdownText: formatDaysLeft(closestDdl.days),
        isUrgent: closestDdl.days <= 7,
        targetTab: 2,
        doneMilestones: doneMs,
        totalMilestones: totalMs,
      );
    }

    // 优先级 2：已设定目标日期且未完成的培养节点
    CultivationMilestone? closestMs;
    int? closestMsDays;
    for (final m in state.milestones) {
      if (m.status == 'done') continue;
      final d = daysUntilYmd(m.targetDateYmd, nowMs);
      if (d == null) continue;
      if (closestMsDays == null || d < closestMsDays) {
        closestMs = m;
        closestMsDays = d;
      }
    }
    if (closestMs != null && closestMsDays != null) {
      return ResearchHeroSummary(
        hasFocus: true,
        badge: '培养节点 · ${closestMs.stage}',
        title: closestMs.title,
        subtitle: '目标日期 ${closestMs.targetDateYmd} · 已完成 $doneMs/$totalMs 项',
        countdownText: formatDaysLeft(closestMsDays),
        isUrgent: closestMsDays <= 14,
        targetTab: 0,
        doneMilestones: doneMs,
        totalMilestones: totalMs,
      );
    }

    // 优先级 3：第一个推进中或未完成节点
    CultivationMilestone? nextMs;
    for (final m in state.milestones) {
      if (m.status == 'doing') {
        nextMs = m;
        break;
      }
    }
    nextMs ??= state.milestones.cast<CultivationMilestone?>().firstWhere(
          (m) => m != null && m.status != 'done',
          orElse: () => null,
        );
    if (nextMs != null) {
      return ResearchHeroSummary(
        hasFocus: true,
        badge: profileBadgeText(profile),
        title: nextMs.title,
        subtitle: '${nextMs.stage} · 培养进度 $doneMs/$totalMs · 报告 ${state.talks.length}/${profile.talkTarget}',
        countdownText: nextMs.status == 'doing' ? '推进中' : '去设置DDL',
        isUrgent: false,
        targetTab: 0,
        doneMilestones: doneMs,
        totalMilestones: totalMs,
      );
    }

    return ResearchHeroSummary(
      hasFocus: false,
      badge: profileBadgeText(profile),
      title: '全部培养节点已完成',
      subtitle: '学术报告 ${state.talks.length}/${profile.talkTarget} 次 · 成果 ${state.outputs.length} 项',
      countdownText: '已达标',
      isUrgent: false,
      targetTab: 0,
      doneMilestones: doneMs,
      totalMilestones: totalMs,
    );
  }

  static ReimbursementSummary computeReimbursementSummary(List<ReimbursementItem> items) {
    double pending = 0;
    double processing = 0;
    double paid = 0;
    var pendingCount = 0;
    for (final it in items) {
      if (it.status == 'paid') {
        paid += it.amountYuan;
      } else if (it.status == 'processing') {
        processing += it.amountYuan;
      } else {
        pending += it.amountYuan;
        pendingCount++;
      }
    }
    double r2(double v) => (v * 100).round() / 100;
    return ReimbursementSummary(
      pendingTotal: r2(pending),
      processingTotal: r2(processing),
      paidTotal: r2(paid),
      pendingCount: pendingCount,
    );
  }

  static String exportPracticeReportMarkdown(
    List<PracticeLogEntry> logs,
    GradProfileConfig profile,
  ) {
    final buf = StringBuffer()
      ..writeln('# 入企/基地专业实践阶段汇报')
      ..writeln()
      ..writeln('- **培养类别**：${trackLabel(profile.track)}')
      ..writeln('- **实践基地**：${baseLabel(profile)}')
      ..writeln('- **校内导师**：${profile.schoolAdvisor.isNotEmpty ? profile.schoolAdvisor : '（待填写）'}')
      ..writeln('- **企业/基地导师**：${profile.enterpriseAdvisor.isNotEmpty ? profile.enterpriseAdvisor : '（待填写）'}')
      ..writeln('- **导出日期**：${todayYmd()}')
      ..writeln();
    if (logs.isEmpty) {
      buf.writeln('> 暂无实践记录，请在「实践与报销」中添加本周工程进展。');
      return buf.toString();
    }
    for (final l in logs) {
      buf.writeln('## ${l.periodLabel.isNotEmpty ? l.periodLabel : l.dateYmd}');
      if (l.dateYmd.isNotEmpty) buf.writeln('- **日期**：${l.dateYmd}');
      buf.writeln('- **核心工程进展**：${l.workDone}');
      if (l.issues.trim().isNotEmpty) {
        buf.writeln('- **存在问题与攻关点**：${l.issues.trim()}');
      }
      if (l.advisorFeedback.trim().isNotEmpty) {
        buf.writeln('- **导师指导意见**：${l.advisorFeedback.trim()}');
      }
      buf.writeln();
    }
    return buf.toString();
  }

  static String exportTalksSummaryText(List<AcademicTalkItem> talks, int target) {
    final buf = StringBuffer('【哈工大研究生学术报告听讲记录】已累计 ${talks.length} / 目标 $target 次\n');
    for (var i = 0; i < talks.length; i++) {
      final t = talks[i];
      final parts = <String>[
        '${i + 1}. [${t.dateYmd.isNotEmpty ? t.dateYmd : '未填日期'}] ${t.title}',
        if (t.speaker.isNotEmpty) '主讲：${t.speaker}',
        if (t.location.isNotEmpty) '地点：${t.location}',
      ];
      buf.writeln(parts.join(' · '));
    }
    return buf.toString().trim();
  }

  static ResearchHubState createDemoHubState({String track = 'phd_nsee'}) {
    final norm = normalizeTrackId(track);
    final ms = defaultMilestonesForTrack(norm);
    if (ms.isNotEmpty) ms[0].status = 'done';
    if (ms.length > 1) ms[1].status = 'done';
    if (ms.length > 2) {
      ms[2].status = 'doing';
      ms[2].targetDateYmd = offsetYmd(18);
    }
    if (ms.length > 3) {
      ms[3].targetDateYmd = offsetYmd(65);
    }
    return ResearchHubState(
      initializedTrack: norm,
      milestones: ms,
      talks: [
        AcademicTalkItem(
          title: '智能装备非线性动力学与精密控制前沿报告',
          dateYmd: offsetYmd(-5),
          speaker: '机电学院 / 航天联合论坛',
          location: '科学园 2H 栋学术报告厅',
        ),
        AcademicTalkItem(
          title: '国家卓越工程师学院工程硕博实践成果认定解读',
          dateYmd: offsetYmd(-16),
          speaker: '研究生院 / 卓工学院',
          location: '一校区活动中心 301',
        ),
      ],
      outputs: [
        ResearchOutputItem(
          kind: 'paper',
          title: 'Adaptive Vibration Suppression for Flexible Space Manipulators',
          venue: 'IEEE TCST / ICRA',
          rankTag: 'SCI 一区',
          status: 'rebuttal',
          rebuttalDdlYmd: offsetYmd(9),
          note: '审稿人 2 要求补充三组不同载荷工况下的对比实验曲线',
        ),
        ResearchOutputItem(
          kind: 'patent',
          title: '一种面向复杂工况的多模态自适应减振控制装置及方法',
          venue: '国家知识产权局（发明专利）',
          rankTag: '发明专利',
          status: 'submitted',
          fullDdlYmd: offsetYmd(40),
          note: '已完成实质审查意见一审答复',
        ),
      ],
      practiceLogs: [
        PracticeLogEntry(
          dateYmd: offsetYmd(-3),
          periodLabel: '本月第 4 周实践记录',
          workDone: '完成振动台多通道采样闭环联调，稳态残余振幅降低 38%，并整理交付工程测试报告初稿。',
          issues: '高频激励下传感器零点漂移需补充温度补偿模型。',
          advisorFeedback: '企业导师建议下周补测 -20°C~50°C 温箱标定数据，同步准备专利交底书。',
        ),
      ],
      reimbursements: [
        ReimbursementItem(
          title: '基地调研与联调往返高铁差旅费',
          category: '差旅',
          amountYuan: 786,
          status: 'pending',
          dateYmd: offsetYmd(-4),
          voucherNo: 'CWC-2026-0819',
          note: '含电子行程单与住宿发票',
        ),
        ReimbursementItem(
          title: '高频加速度传感器标定测试费',
          category: '测试费',
          amountYuan: 1200,
          status: 'processing',
          dateYmd: offsetYmd(-12),
          voucherNo: 'CWC-2026-0742',
          note: '已提交财务处审核',
        ),
      ],
    );
  }
}
