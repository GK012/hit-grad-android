import 'json_helpers.dart';

class ResearchMilestone {
  String id = '';
  String title = '';
  String stage = '';
  String dueText = '';
  String note = '';
  bool completed = false;

  ResearchMilestone();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'stage': stage,
        'dueText': dueText,
        'note': note,
        'completed': completed,
      };

  static ResearchMilestone fromJson(Map<String, dynamic> m) => ResearchMilestone()
    ..id = asString(m['id'])
    ..title = asString(m['title'])
    ..stage = asString(m['stage'])
    ..dueText = asString(m['dueText'])
    ..note = asString(m['note'])
    ..completed = asBool(m['completed']);
}

class AcademicTalkEntry {
  String id = '';
  String title = '';
  String speaker = '';
  String dateText = '';
  String location = '';

  AcademicTalkEntry();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'speaker': speaker,
        'dateText': dateText,
        'location': location,
      };

  static AcademicTalkEntry fromJson(Map<String, dynamic> m) => AcademicTalkEntry()
    ..id = asString(m['id'])
    ..title = asString(m['title'])
    ..speaker = asString(m['speaker'])
    ..dateText = asString(m['dateText'])
    ..location = asString(m['location']);
}

class ResearchOutputItem {
  String id = '';
  String title = '';
  String kind = 'paper'; // paper | patent | standard | award
  String venue = '';
  String stage = 'drafting'; // drafting | submitted | rebuttal | accepted
  String deadline = '';

  ResearchOutputItem();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind,
        'venue': venue,
        'stage': stage,
        'deadline': deadline,
      };

  static ResearchOutputItem fromJson(Map<String, dynamic> m) => ResearchOutputItem()
    ..id = asString(m['id'])
    ..title = asString(m['title'])
    ..kind = asString(m['kind'], 'paper')
    ..venue = asString(m['venue'])
    ..stage = asString(m['stage'], 'drafting')
    ..deadline = asString(m['deadline']);
}

class PracticeLogItem {
  String id = '';
  String dateText = '';
  String company = '';
  String summary = '';
  double expenseYuan = 0;

  PracticeLogItem();

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateText': dateText,
        'company': company,
        'summary': summary,
        'expenseYuan': expenseYuan,
      };

  static PracticeLogItem fromJson(Map<String, dynamic> m) => PracticeLogItem()
    ..id = asString(m['id'])
    ..dateText = asString(m['dateText'])
    ..company = asString(m['company'])
    ..summary = asString(m['summary'])
    ..expenseYuan = asDouble(m['expenseYuan']);
}

class CampusCardRecord {
  String id = '';
  String title = '';
  String dateText = '';
  double amountYuan = 0; // negative = spend, positive = recharge

  CampusCardRecord();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dateText': dateText,
        'amountYuan': amountYuan,
      };

  static CampusCardRecord fromJson(Map<String, dynamic> m) => CampusCardRecord()
    ..id = asString(m['id'])
    ..title = asString(m['title'])
    ..dateText = asString(m['dateText'])
    ..amountYuan = asDouble(m['amountYuan']);
}

class ResearchHubState {
  String track = 'master'; // master | phd_academic | phd_special
  String baseName = '哈尔滨本部';
  int targetTalks = 6;
  List<ResearchMilestone> milestones = [];
  List<AcademicTalkEntry> talks = [];
  List<ResearchOutputItem> outputs = [];
  List<PracticeLogItem> practiceLogs = [];
  double cardBalanceYuan = 0;
  List<CampusCardRecord> cardRecords = [];

  ResearchHubState();

  String get trackTitle {
    switch (track) {
      case 'phd_academic':
        return '学术博士';
      case 'phd_special':
        return '卓工专项/工程博';
      default:
        return '硕士研究生';
    }
  }

  static ResearchHubState createDefault({String track = 'master'}) {
    final s = ResearchHubState()
      ..track = track
      ..targetTalks = track == 'phd_academic' ? 10 : (track == 'phd_special' ? 8 : 6)
      ..milestones = defaultMilestonesForTrack(track);
    return s;
  }

  static List<ResearchMilestone> defaultMilestonesForTrack(String track) {
    if (track == 'phd_academic') {
      return [
        ResearchMilestone()
          ..id = 'm_phd_1'
          ..title = '博士生开题报告与文献综述'
          ..stage = '培养节点'
          ..dueText = '第 3 学期'
          ..note = '完成国内外文献综述并通过学院开题答辩',
        ResearchMilestone()
          ..id = 'm_phd_2'
          ..title = '博士中期检查与综合考试'
          ..stage = '培养节点'
          ..dueText = '第 5 学期'
          ..note = '核查阶段性论文成果与实验数据',
        ResearchMilestone()
          ..id = 'm_phd_3'
          ..title = '学位论文预答辩与盲审六项自查'
          ..stage = '学位盲审'
          ..dueText = '毕业前 3 个月'
          ..note = '隐去作者/导师/课题组/致谢/基金号/PDF元数据（推荐 hithesis）',
      ];
    }
    if (track == 'phd_special') {
      return [
        ResearchMilestone()
          ..id = 'm_sp_1'
          ..title = '校企双导师培养计划与入企安全协议'
          ..stage = '卓工专项'
          ..dueText = '第 2 学期'
          ..note = '明确校内与企业双导师课题分工',
        ResearchMilestone()
          ..id = 'm_sp_2'
          ..title = '企业工程实践阶段考核与专利/标准交付'
          ..stage = '企业实践'
          ..dueText = '第 3–4 学期'
          ..note = '按月汇总实践日志并核对差旅报销',
        ResearchMilestone()
          ..id = 'm_sp_3'
          ..title = '工程成果评价与学位论文盲审自查'
          ..stage = '学位盲审'
          ..dueText = '毕业前 3 个月'
          ..note = '隐去企业涉密参数及个人/导师信息',
      ];
    }
    return [
      ResearchMilestone()
        ..id = 'm_ms_1'
        ..title = '硕士生培养计划制定与课程学分修读'
        ..stage = '培养节点'
        ..dueText = '研一学年'
        ..note = '核对公共必修、专业核心与选修学分要求',
      ResearchMilestone()
        ..id = 'm_ms_2'
        ..title = '硕士开题报告与中期检查'
        ..stage = '培养节点'
        ..dueText = '研二上学期'
        ..note = '按学院时间节点完成开题系统填报与答辩',
      ResearchMilestone()
        ..id = 'm_ms_3'
        ..title = '毕业论文查重、盲审六项自查与答辩'
        ..stage = '学位盲审'
        ..dueText = '研二/研三下学期'
        ..note = '检查匿名处理、图表规范与 hithesis/Typst 排版格式',
    ];
  }

  static String exportPracticeMarkdown(List<PracticeLogItem> logs, String baseName) {
    final buf = StringBuffer('# 企业实践日志汇总（$baseName）\n\n');
    double totalExpense = 0;
    for (final l in logs) {
      totalExpense += l.expenseYuan;
      buf.writeln('## ${l.dateText} · ${l.company}');
      buf.writeln('- 工作内容：${l.summary}');
      if (l.expenseYuan > 0) {
        buf.writeln('- 关联报销：¥${l.expenseYuan.toStringAsFixed(2)}');
      }
      buf.writeln();
    }
    buf.writeln('---\n累计记录 ${logs.length} 条，关联报销合计 ¥${totalExpense.toStringAsFixed(2)}。');
    return buf.toString();
  }

  Map<String, dynamic> toJson() => {
        'track': track,
        'baseName': baseName,
        'targetTalks': targetTalks,
        'milestones': milestones.map((e) => e.toJson()).toList(),
        'talks': talks.map((e) => e.toJson()).toList(),
        'outputs': outputs.map((e) => e.toJson()).toList(),
        'practiceLogs': practiceLogs.map((e) => e.toJson()).toList(),
        'cardBalanceYuan': cardBalanceYuan,
        'cardRecords': cardRecords.map((e) => e.toJson()).toList(),
      };

  static ResearchHubState fromJson(Map<String, dynamic> m) {
    final track = asString(m['track'], 'master');
    final s = ResearchHubState()
      ..track = track
      ..baseName = asString(m['baseName'], '哈尔滨本部')
      ..targetTalks = asInt(m['targetTalks'], 6)
      ..cardBalanceYuan = asDouble(m['cardBalanceYuan']);
    if (m['milestones'] is List) {
      s.milestones = (m['milestones'] as List).map((e) => ResearchMilestone.fromJson(asMap(e))).toList();
    }
    if (s.milestones.isEmpty) {
      s.milestones = defaultMilestonesForTrack(track);
    }
    if (m['talks'] is List) {
      s.talks = (m['talks'] as List).map((e) => AcademicTalkEntry.fromJson(asMap(e))).toList();
    }
    if (m['outputs'] is List) {
      s.outputs = (m['outputs'] as List).map((e) => ResearchOutputItem.fromJson(asMap(e))).toList();
    }
    if (m['practiceLogs'] is List) {
      s.practiceLogs = (m['practiceLogs'] as List).map((e) => PracticeLogItem.fromJson(asMap(e))).toList();
    }
    if (m['cardRecords'] is List) {
      s.cardRecords = (m['cardRecords'] as List).map((e) => CampusCardRecord.fromJson(asMap(e))).toList();
    }
    return s;
  }
}
