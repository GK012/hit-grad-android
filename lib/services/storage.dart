import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/demo_data.dart';
import '../data/json_helpers.dart';
import '../data/market_models.dart';
import '../data/models.dart';
import '../data/research_models.dart';
import 'campus_link_engine.dart';
import 'campus_map.dart';
import 'card_service.dart';
import 'friend_protocol.dart';
import 'rain_classroom_service.dart';

/// 本地持久化存储（单 JSON 文件），管理会话、课表、成绩、考试、待办、外观、培养画像、科研台账、校园卡账本、好友课表与校内通知缓存。
class AppStore extends ChangeNotifier {
  AppStore._();

  static final AppStore instance = AppStore._();

  bool initialized = false;
  File? _file;
  Future<void> _persistChain = Future<void>.value();

  GradSession? session;
  List<GradTimetable> timetables = [];
  List<TimetableHistoryEntry> timetableHistory = [];
  String activeTimetableId = '';
  List<GradExamItem> exams = [];
  List<GradTaskItem> tasks = [];
  GradGradeResult? gradesCache;
  GradGradeResult? prevGradesCache;
  bool privacyAccepted = false;
  GradAppearanceConfig appearance = GradAppearanceConfig();
  MarketAiConfig marketConfig = MarketAiConfig();
  List<MarketIntelItem> marketItems = [];
  MarketFeedMeta marketMeta = MarketFeedMeta();
  List<HitJobItem> jobItems = [];
  MarketFeedMeta jobMeta = MarketFeedMeta();
  GradProfileConfig profile = GradProfileConfig();
  ResearchHubState researchHub = ResearchHubState.createDefault();
  CardSnapshot? cardSnapshot;
  List<SavedFriendEntry> friendEntries = [];
  RainSyncReport? rainReport;
  bool liveNotificationEnabled = false;

  GradTimetable? get activeTimetable {
    if (timetables.isEmpty) return null;
    for (final t in timetables) {
      if (t.id == activeTimetableId) return t;
    }
    return timetables.first;
  }

  Future<void> init() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      _file = File('${dir.path}/hit_grad_store.json');
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        if (raw.trim().isNotEmpty) {
          _loadFromJson(asMap(jsonDecode(raw)));
        }
      }
    } catch (_) {
      // 损坏的数据文件不影响首次启动
    }
    initialized = true;
    notifyListeners();
  }

  void _loadFromJson(Map<String, dynamic> obj) {
    try {
      final s = obj['session'];
      if (s is Map) {
        session = GradSession.fromJson(asMap(s));
      }
      if (obj['timetables'] is List) {
        timetables = (obj['timetables'] as List)
            .map((e) => GradTimetable.fromJson(asMap(e)))
            .toList();
      }
      if (obj['timetableHistory'] is List) {
        timetableHistory = (obj['timetableHistory'] as List)
            .map((e) => TimetableHistoryEntry.fromJson(asMap(e)))
            .toList();
      }
      activeTimetableId = asString(obj['activeTimetableId']);
      if (obj['exams'] is List) {
        exams = (obj['exams'] as List)
            .map((e) => GradExamItem.fromJson(asMap(e)))
            .toList();
      }
      if (obj['tasks'] is List) {
        tasks = (obj['tasks'] as List)
            .map((e) => GradTaskItem.fromJson(asMap(e)))
            .toList();
      }
      if (obj['gradesCache'] is Map) {
        gradesCache = GradGradeResult.fromJson(asMap(obj['gradesCache']));
      }
      if (obj['prevGradesCache'] is Map) {
        prevGradesCache = GradGradeResult.fromJson(asMap(obj['prevGradesCache']));
      }
      privacyAccepted = asBool(obj['privacyAccepted']);
      if (obj['appearance'] is Map) {
        appearance = GradAppearanceConfig.fromJson(asMap(obj['appearance']));
      }
      if (obj['marketConfig'] is Map) {
        marketConfig = MarketAiConfig.fromJson(asMap(obj['marketConfig']));
      }
      if (obj['marketItems'] is List) {
        marketItems = (obj['marketItems'] as List)
            .map((e) => MarketIntelItem.fromJson(asMap(e)))
            .toList();
      }
      if (obj['marketMeta'] is Map) {
        marketMeta = MarketFeedMeta.fromJson(asMap(obj['marketMeta']));
      }
      if (obj['jobItems'] is List) {
        jobItems = (obj['jobItems'] as List)
            .map((e) => HitJobItem.fromJson(asMap(e)))
            .toList();
      }
      if (obj['jobMeta'] is Map) {
        jobMeta = MarketFeedMeta.fromJson(asMap(obj['jobMeta']));
      }
      if (obj['profile'] is Map) {
        profile = GradProfileConfig.fromJson(asMap(obj['profile']));
      }
      if (obj['researchHub'] is Map) {
        researchHub = ResearchHubState.fromJson(asMap(obj['researchHub']));
      }
      if (obj['cardSnapshot'] is Map) {
        cardSnapshot = CardSnapshot.fromJson(asMap(obj['cardSnapshot']));
      }
      if (obj['friendEntries'] is List) {
        friendEntries = (obj['friendEntries'] as List)
            .map((e) => SavedFriendEntry.fromJson(asMap(e)))
            .whereType<SavedFriendEntry>()
            .toList();
      }
      if (obj['rainReport'] is Map) {
        rainReport = RainSyncReport.fromJson(asMap(obj['rainReport']));
      }
      liveNotificationEnabled = asBool(obj['liveNotificationEnabled']);
    } catch (_) {}
  }

  Map<String, dynamic> _toJson() => {
        'session': session?.toJson(),
        'timetables': timetables.map((e) => e.toJson()).toList(),
        'timetableHistory': timetableHistory.map((e) => e.toJson()).toList(),
        'activeTimetableId': activeTimetableId,
        'exams': exams.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'gradesCache': gradesCache?.toJson(),
        'prevGradesCache': prevGradesCache?.toJson(),
        'privacyAccepted': privacyAccepted,
        'appearance': appearance.toJson(),
        'marketConfig': marketConfig.toJson(),
        'marketItems': marketItems.map((e) => e.toJson()).toList(),
        'marketMeta': marketMeta.toJson(),
        'jobItems': jobItems.map((e) => e.toJson()).toList(),
        'jobMeta': jobMeta.toJson(),
        'profile': profile.toJson(),
        'researchHub': researchHub.toJson(),
        'cardSnapshot': cardSnapshot?.toJson(),
        'friendEntries': friendEntries.map((e) => e.toJson()).toList(),
        'rainReport': rainReport?.toJson(),
        'liveNotificationEnabled': liveNotificationEnabled,
      };

  void syncWidgetAndLiveBoard() {
    try {
      final snap = CampusLinkEngine.buildWidgetSnapshotJson(
        timetable: activeTimetable,
        exams: exams,
        tasks: tasks,
        rainReport: rainReport,
        hub: researchHub,
        notices: marketItems,
        cardSnap: cardSnapshot,
        isDemo: session?.demoMode == true,
      );
      NativeBridge.syncWidgetSnapshot(snap);
    } catch (_) {}
  }

  Future<void> _persist() {
    notifyListeners();
    syncWidgetAndLiveBoard();
    final target = _file;
    if (target == null) return Future<void>.value();
    final payload = jsonEncode(_toJson());
    _persistChain = _persistChain.then((_) async {
      try {
        await target.parent.create(recursive: true);
        final tmp = File('${target.path}.tmp');
        await tmp.writeAsString(payload, flush: true);
        await tmp.rename(target.path);
      } catch (_) {
        try {
          await target.writeAsString(payload, flush: true);
        } catch (_) {}
      }
    });
    return _persistChain;
  }

  Future<void> saveSession(GradSession? s) async {
    session = s;
    await _persist();
  }

  Future<void> clearSession() async {
    session = null;
    await _persist();
  }

  Future<void> saveTimetables(List<GradTimetable> list) async {
    timetables = list;
    await _persist();
  }

  void _pushTimetableSnapshot(GradTimetable snap, String action) {
    final cloned = GradTimetable.fromJson(snap.toJson());
    timetableHistory.insert(
      0,
      TimetableHistoryEntry(
        timetableId: cloned.id,
        timetableName: cloned.name.isEmpty ? '未命名课表' : cloned.name,
        action: action,
        snapshot: cloned,
      ),
    );
    if (timetableHistory.length > 20) {
      timetableHistory = timetableHistory.sublist(0, 20);
    }
  }

  Future<void> upsertTimetable(
    GradTimetable tt, {
    bool setActive = true,
    bool preserveOldManual = true,
    String historyAction = '',
  }) async {
    var replaced = false;
    for (var i = 0; i < timetables.length; i++) {
      final existing = timetables[i];
      if (existing.id == tt.id ||
          (tt.termCode.isNotEmpty && existing.termCode == tt.termCode)) {
        if (historyAction.isNotEmpty) {
          _pushTimetableSnapshot(existing, historyAction);
        }
        if (preserveOldManual) {
          final manualCourses = existing.courses.where((c) => c.manual).toList();
          if (!tt.courses.any((c) => c.manual) && manualCourses.isNotEmpty) {
            tt.courses.addAll(manualCourses);
          }
        }
        tt.id = existing.id;
        timetables[i] = tt;
        replaced = true;
        break;
      }
    }
    if (!replaced) timetables.insert(0, tt);
    if (setActive) activeTimetableId = tt.id;
    await _persist();
  }

  Future<bool> restoreTimetableHistory(String historyId) async {
    final idx = timetableHistory.indexWhere((e) => e.id == historyId);
    if (idx < 0) return false;
    final entry = timetableHistory[idx];
    final current = activeTimetable;
    if (current != null) {
      _pushTimetableSnapshot(current, '回滚前自动备份');
    }
    final restored = GradTimetable.fromJson(entry.snapshot.toJson())
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;
    await upsertTimetable(
      restored,
      setActive: true,
      preserveOldManual: false,
      historyAction: '',
    );
    return true;
  }

  Future<void> clearTimetableHistory() async {
    timetableHistory = [];
    await _persist();
  }

  Future<void> deleteTimetable(String id) async {
    timetables.removeWhere((t) => t.id == id);
    if (activeTimetableId == id) {
      activeTimetableId = timetables.isNotEmpty ? timetables.first.id : '';
    }
    await _persist();
  }

  Future<void> setActiveTimetable(String id) async {
    activeTimetableId = id;
    await _persist();
  }

  Future<void> saveExams(List<GradExamItem> list) async {
    exams = list;
    await _persist();
  }

  Future<void> saveTasks(List<GradTaskItem> list) async {
    tasks = list;
    await _persist();
  }

  Future<void> saveGradesCache(GradGradeResult result, {bool trackPrevious = false}) async {
    if (trackPrevious &&
        gradesCache != null &&
        gradesCache!.items.isNotEmpty &&
        result.items.isNotEmpty) {
      final oldSig = gradesCache!.items
          .map((e) => '${e.courseCode}|${e.courseName}|${e.scoreText}')
          .join(';');
      final newSig = result.items
          .map((e) => '${e.courseCode}|${e.courseName}|${e.scoreText}')
          .join(';');
      if (oldSig != newSig) {
        prevGradesCache = GradGradeResult.fromJson(gradesCache!.toJson());
      }
    }
    gradesCache = result;
    await _persist();
  }

  Future<void> saveAppearance(GradAppearanceConfig cfg) async {
    appearance = cfg;
    await _persist();
  }

  Future<void> setPrivacyAccepted(bool accepted) async {
    privacyAccepted = accepted;
    await _persist();
  }

  Future<void> saveMarketConfig(MarketAiConfig cfg) async {
    marketConfig = cfg;
    await _persist();
  }

  Future<void> saveMarketItems(List<MarketIntelItem> items) async {
    marketItems = items;
    await _persist();
  }

  Future<void> saveMarketMeta(MarketFeedMeta meta) async {
    marketMeta = meta;
    await _persist();
  }

  Future<void> saveJobItems(List<HitJobItem> items) async {
    jobItems = items;
    await _persist();
  }

  Future<void> saveJobMeta(MarketFeedMeta meta) async {
    jobMeta = meta;
    await _persist();
  }

  Future<void> saveProfile(GradProfileConfig p) async {
    profile = p;
    await _persist();
  }

  Future<void> saveResearchHub(ResearchHubState hub) async {
    researchHub = hub;
    await _persist();
  }

  Future<void> saveCardSnapshot(CardSnapshot? snap) async {
    cardSnapshot = snap;
    await _persist();
  }

  Future<void> saveFriendEntries(List<SavedFriendEntry> entries) async {
    friendEntries = entries;
    await _persist();
  }

  /// 导出本地课表、待办、考试、培养画像、科研台账与外观偏好为 JSON 备份文本（不含 Cookie/学号/API Key）。
  String exportSafeBackupJson() {
    final payload = {
      'schema': 'hit-grad-backup-v2',
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'activeTimetableId': activeTimetableId,
      'timetables': timetables.map((e) => e.toJson()).toList(),
      'tasks': tasks.map((e) => e.toJson()).toList(),
      'exams': exams.map((e) => e.toJson()).toList(),
      'appearance': appearance.toJson(),
      'profile': profile.toJson(),
      'researchHub': researchHub.toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// 从安全 JSON 备份恢复数据，返回恢复摘要。
  Future<String> importSafeBackupJson(String rawJson) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) throw const FormatException('备份文本为空');
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map) throw const FormatException('JSON 格式无效');
    final obj = asMap(decoded);
    var ttCount = 0;
    var taskCount = 0;
    var examCount = 0;

    if (obj['timetables'] is List) {
      timetables = (obj['timetables'] as List)
          .map((e) => GradTimetable.fromJson(asMap(e)))
          .toList();
      ttCount = timetables.length;
    }
    final activeId = asString(obj['activeTimetableId']).trim();
    if (activeId.isNotEmpty) activeTimetableId = activeId;
    if (obj['tasks'] is List) {
      tasks = (obj['tasks'] as List)
          .map((e) => GradTaskItem.fromJson(asMap(e)))
          .toList();
      taskCount = tasks.length;
    }
    if (obj['exams'] is List) {
      exams = (obj['exams'] as List)
          .map((e) => GradExamItem.fromJson(asMap(e)))
          .toList();
      examCount = exams.length;
    }
    if (obj['appearance'] is Map) {
      appearance = GradAppearanceConfig.fromJson(asMap(obj['appearance']));
    }
    if (obj['profile'] is Map) {
      profile = GradProfileConfig.fromJson(asMap(obj['profile']));
    }
    if (obj['researchHub'] is Map) {
      researchHub = ResearchHubState.fromJson(asMap(obj['researchHub']));
    }
    await _persist();
    return '已恢复 $ttCount 份课表、$taskCount 条待办、$examCount 场考试';
  }

  Future<void> enableDemoMode() async {
    session = GradDemoData.createDemoSession();
    await upsertTimetable(GradDemoData.createDemoTimetable(), setActive: true);
    await saveGradesCache(GradDemoData.createDemoGrades());
    if (tasks.isEmpty) tasks = GradDemoData.createDemoTasks();
    if (exams.isEmpty) exams = GradDemoData.createDemoExams();
    if (marketItems.isEmpty) {
      marketItems = GradDemoData.createDemoMarketItems();
      marketMeta = GradDemoData.createDemoMarketMeta();
    }
    if (researchHub.outputs.isEmpty && researchHub.talks.isEmpty) {
      researchHub = ResearchHubHelper.createDemoHubState(track: profile.track);
    }
    await _persist();
  }

  Future<void> saveRainReport(RainSyncReport? report) async {
    rainReport = report;
    await _persist();
  }

  Future<void> setLiveNotificationEnabled(bool enabled) async {
    liveNotificationEnabled = enabled;
    await _persist();
  }

  /// 安全退出演示模式：清理合成的示例课表/成绩/待办/考试，不误删用户的真实记录。
  Future<void> exitDemoModeCleanly() async {
    if (session?.demoMode == true) {
      session = null;
    }
    timetables = timetables.where((t) => !t.id.startsWith('demo_')).toList();
    if (activeTimetableId.startsWith('demo_') || !timetables.any((t) => t.id == activeTimetableId)) {
      activeTimetableId = timetables.isNotEmpty ? timetables.first.id : '';
    }
    if (gradesCache != null && gradesCache!.items.any((g) => g.courseCode.startsWith('DEMO'))) {
      gradesCache = null;
    }
    tasks = tasks.where((t) => !t.id.startsWith('demo_')).toList();
    exams = exams.where((e) => !e.id.startsWith('demo_')).toList();
    if (cardSnapshot?.studentId == 'DEMO') cardSnapshot = null;
    if (rainReport?.accountId == 'DEMO') rainReport = null;
    await _persist();
  }

  Future<void> clearAllLocalData() async {
    session = null;
    timetables = [];
    timetableHistory = [];
    activeTimetableId = '';
    exams = [];
    tasks = [];
    gradesCache = null;
    prevGradesCache = null;
    privacyAccepted = false;
    appearance = GradAppearanceConfig();
    marketConfig = MarketAiConfig();
    marketItems = [];
    marketMeta = MarketFeedMeta();
    jobItems = [];
    jobMeta = MarketFeedMeta();
    profile = GradProfileConfig();
    researchHub = ResearchHubState.createDefault();
    cardSnapshot = null;
    friendEntries = [];
    rainReport = null;
    liveNotificationEnabled = false;
    await _persist();
  }
}
