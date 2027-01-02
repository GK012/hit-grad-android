import 'dart:convert';

import 'package:http/http.dart' as http;

import 'eas_config.dart';

class RainHomeworkItem {
  RainHomeworkItem({
    required this.id,
    required this.courseName,
    required this.title,
    required this.kind,
    required this.deadlineMs,
    required this.deadlineText,
    required this.submitted,
    required this.url,
  });

  final String id;
  final String courseName;
  final String title;
  final String kind; // 'homework' | 'quiz' | 'exam'
  final int deadlineMs;
  final String deadlineText;
  final bool submitted;
  final String url;

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseName': courseName,
        'title': title,
        'kind': kind,
        'deadlineMs': deadlineMs,
        'deadlineText': deadlineText,
        'submitted': submitted,
        'url': url,
      };

  factory RainHomeworkItem.fromJson(Map<String, dynamic> j) => RainHomeworkItem(
        id: (j['id'] ?? '').toString(),
        courseName: (j['courseName'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        kind: (j['kind'] ?? 'homework').toString(),
        deadlineMs: j['deadlineMs'] is num ? (j['deadlineMs'] as num).toInt() : 0,
        deadlineText: (j['deadlineText'] ?? '').toString(),
        submitted: j['submitted'] == true,
        url: (j['url'] ?? '').toString(),
      );
}

class RainSyncReport {
  RainSyncReport({
    required this.items,
    required this.courseCount,
    required this.syncedAt,
    required this.accountId,
    required this.note,
  });

  final List<RainHomeworkItem> items;
  final int courseCount;
  final int syncedAt;
  final String accountId;
  final String note;

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'courseCount': courseCount,
        'syncedAt': syncedAt,
        'accountId': accountId,
        'note': note,
      };

  factory RainSyncReport.fromJson(Map<String, dynamic> j) => RainSyncReport(
        items: j['items'] is List
            ? (j['items'] as List)
                .whereType<Map>()
                .map((m) => RainHomeworkItem.fromJson(Map<String, dynamic>.from(m)))
                .toList()
            : <RainHomeworkItem>[],
        courseCount: j['courseCount'] is num ? (j['courseCount'] as num).toInt() : 0,
        syncedAt: j['syncedAt'] is num ? (j['syncedAt'] as num).toInt() : 0,
        accountId: (j['accountId'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
      );
}

class RainClassroomService {
  static const String origin = 'https://changjiang.yuketang.cn';
  static const String loginUrl = 'https://changjiang.yuketang.cn/web';

  static String parseCsrfToken(String cookieHeader) {
    final m = RegExp(r'(?:^|;\s*)csrftoken=([^;\s]+)', caseSensitive: false)
        .firstMatch(cookieHeader);
    return m?.group(1)?.trim() ?? '';
  }

  static bool hasValidSessionCookie(String cookieHeader) =>
      RegExp(r'(?:^|;\s*)sessionid=[^;\s]+', caseSensitive: false)
          .hasMatch(cookieHeader);

  static Future<RainSyncReport> fetchTasks(
    String cookieHeader, {
    bool demoMode = false,
  }) async {
    if (demoMode) return createDemoReport();
    final cleanCookie = cookieHeader.trim();
    if (!hasValidSessionCookie(cleanCookie)) {
      throw Exception('尚未登录长江雨课堂，请先扫码或使用账号登录');
    }

    final userRoot = await _getJson('/v/course_meta/user_info', cleanCookie, loginUrl);
    final userData = _unwrap(userRoot);
    final accountId = _extractAccountId(userData);

    final listRoot = await _getJson('/v/course_meta/learning_list/', cleanCookie, loginUrl);
    final listData = _unwrap(listRoot);
    final courses = _extractCourses(listData);

    final dedup = <String, RainHomeworkItem>{};
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cutoff = nowMs - 7 * 86400000;

    try {
      final upRoot = await _getJson('/v/rain_exam/get_upcoming_exam/', cleanCookie, loginUrl);
      final rawUp = upRoot['data'] ?? upRoot;
      if (rawUp is List) {
        for (final row in rawUp) {
          if (row is Map<String, dynamic>) {
            final item = _parseUpcomingExam(row);
            if (item != null && !item.submitted) dedup[item.id] = item;
          }
        }
      }
    } catch (_) {}

    final limit = courses.length < 25 ? courses.length : 25;
    const batchSize = 5;
    for (var start = 0; start < limit; start += batchSize) {
      final end = (start + batchSize < limit) ? start + batchSize : limit;
      final futures = <Future<List<RainHomeworkItem>>>[];
      for (var i = start; i < end; i++) {
        final c = courses[i];
        final cid = (c['classroom_id'] ?? '').toString().trim();
        final skuId = (c['course_id'] ?? c['sku_id'] ?? '').toString().trim();
        final courseName = (c['course_name'] ?? '课程').toString().trim();
        if (cid.isEmpty || skuId.isEmpty) continue;
        final referer = '$origin/v2/web/studentLog/$cid';
        futures.add(
          _getJson(
            '/mooc-api/v1/lms/learn/course/chapter?cid=${Uri.encodeComponent(cid)}&sku_id=${Uri.encodeComponent(skuId)}',
            cleanCookie,
            referer,
          )
              .then((chapRoot) => _extractLeaves(_unwrap(chapRoot), cid, courseName))
              .catchError((_) => <RainHomeworkItem>[]),
        );
      }
      final results = await Future.wait(futures);
      for (final list in results) {
        for (final it in list) {
          if (it.submitted) continue;
          if (it.deadlineMs > 0 && it.deadlineMs < cutoff) continue;
          dedup.putIfAbsent(it.id, () => it);
        }
      }
    }

    final items = dedup.values.toList()
      ..sort((a, b) {
        if (a.deadlineMs == 0 && b.deadlineMs == 0) {
          return a.courseName.compareTo(b.courseName);
        }
        if (a.deadlineMs == 0) return 1;
        if (b.deadlineMs == 0) return -1;
        return a.deadlineMs.compareTo(b.deadlineMs);
      });

    return RainSyncReport(
      items: items,
      courseCount: courses.length,
      syncedAt: DateTime.now().millisecondsSinceEpoch,
      accountId: accountId,
      note: '已扫描 ${courses.length} 门雨课堂课程，筛出 ${items.length} 项待完成任务',
    );
  }

  static Future<Map<String, dynamic>> _getJson(
    String path,
    String cookieHeader,
    String referer,
  ) async {
    final csrf = parseCsrfToken(cookieHeader);
    final headers = <String, String>{
      'User-Agent': GradEasUrls.desktopUa,
      'Accept': 'application/json, text/plain, */*',
      'Cookie': cookieHeader,
      'Referer': referer,
      'X-Client': 'web',
      'xtbz': 'ykt',
      if (csrf.isNotEmpty) 'X-CSRFToken': csrf,
    };
    final resp = await http
        .get(Uri.parse('$origin$path'), headers: headers)
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw Exception('长江雨课堂会话已过期，请重新扫码登录');
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('雨课堂请求失败（HTTP ${resp.statusCode}）');
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map<String, dynamic>) return const {};
    final code = (decoded['errcode'] ?? decoded['code'] ?? '').toString();
    if (code == '401' || code == '50000') {
      throw Exception('长江雨课堂登录态失效，请重新登录');
    }
    return decoded;
  }

  static Map<String, dynamic> _unwrap(Map<String, dynamic> root) {
    final d = root['data'];
    return d is Map<String, dynamic> ? d : root;
  }

  static String _extractAccountId(Map<String, dynamic> data) {
    final profile = data['user_profile'] is Map<String, dynamic>
        ? data['user_profile'] as Map<String, dynamic>
        : const <String, dynamic>{};
    for (final v in [
      data['user_id'],
      data['userid'],
      profile['user_id'],
      profile['userid'],
      data['id'],
      profile['id'],
    ]) {
      final s = (v ?? '').toString().trim();
      if (RegExp(r'^[1-9]\d{0,19}$').hasMatch(s)) return s;
    }
    return '';
  }

  static List<Map<String, dynamic>> _extractCourses(Map<String, dynamic> data) {
    for (final k in const ['list', 'courses', 'course_list', 'results']) {
      final arr = data[k];
      if (arr is List) {
        return arr.whereType<Map<String, dynamic>>().toList();
      }
    }
    return const [];
  }

  static RainHomeworkItem? _parseUpcomingExam(Map<String, dynamic> row) {
    final title = (row['title'] ?? row['exam_title'] ?? '').toString().trim();
    if (title.isEmpty) return null;
    final cid = (row['classroom_id'] ?? '').toString();
    final eid = (row['exam_id'] ?? row['id'] ?? title).toString();
    final dl = _parseTs(row['end_time'] ?? row['deadline'] ?? row['start_time']);
    return RainHomeworkItem(
      id: 'rain_exam_${cid}_$eid',
      courseName: (row['course_name'] ?? '雨课堂考试').toString().trim(),
      title: title,
      kind: 'exam',
      deadlineMs: dl,
      deadlineText: formatDeadline(dl),
      submitted: _isSubmitted(row),
      url: cid.isNotEmpty && eid.isNotEmpty ? '$origin/v2/web/exam/$cid/$eid' : loginUrl,
    );
  }

  static List<RainHomeworkItem> _extractLeaves(
    Map<String, dynamic> data,
    String cid,
    String courseName,
  ) {
    final out = <RainHomeworkItem>[];
    final chapters = data['course_chapter'];
    if (chapters is! List) return out;
    for (final ch in chapters) {
      if (ch is Map<String, dynamic> && ch['section_leaf_list'] is List) {
        _walkLeaves(ch['section_leaf_list'] as List, cid, courseName, out);
      }
    }
    return out;
  }

  static void _walkLeaves(
    List<dynamic> nodes,
    String cid,
    String courseName,
    List<RainHomeworkItem> out,
  ) {
    for (final raw in nodes) {
      if (raw is! Map<String, dynamic>) continue;
      if (raw['leaf_list'] is List) {
        _walkLeaves(raw['leaf_list'] as List, cid, courseName, out);
      }
      final leafType = (raw['leaf_type'] as num?)?.toInt() ?? -1;
      if (leafType != 6 && leafType != 5) continue;
      final title = (raw['name'] ?? raw['title'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final lid = (raw['id'] ?? title).toString();
      final dl = _parseTs(raw['end_time'] ?? raw['deadline'] ?? raw['score_deadline']);
      out.add(RainHomeworkItem(
        id: 'rain_leaf_${cid}_$lid',
        courseName: courseName,
        title: title,
        kind: leafType == 5 ? 'exam' : 'homework',
        deadlineMs: dl,
        deadlineText: formatDeadline(dl),
        submitted: _isSubmitted(raw),
        url: '$origin/v2/web/studentLog/$cid',
      ));
    }
  }

  static bool _isSubmitted(Map<String, dynamic> row) {
    final st = row['submit_time'];
    if (st is num && st > 0) return true;
    for (final f in const ['is_submitted', 'submitted', 'is_finish', 'is_assessed', 'is_submit']) {
      if (RegExp(r'^(true|1|yes|已提交|已交卷)$', caseSensitive: false)
          .hasMatch((row[f] ?? '').toString())) {
        return true;
      }
    }
    final status = (row['status'] as num?)?.toInt() ?? -1;
    return status == 3 || status == 4;
  }

  static int _parseTs(dynamic val) {
    if (val == null || val == '') return 0;
    final n = val is num ? val.toDouble() : double.tryParse(val.toString());
    if (n == null || !n.isFinite || n <= 0) return 0;
    return n > 1e11 ? n.truncate() : (n * 1000).truncate();
  }

  static String formatDeadline(int ms) {
    if (ms <= 0) return '无明确截止时间';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String p(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${p(d.month)}-${p(d.day)} ${p(d.hour)}:${p(d.minute)}';
  }

  static RainSyncReport createDemoReport() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return RainSyncReport(
      courseCount: 4,
      syncedAt: now,
      accountId: 'demo_rain',
      note: '示例模式：已展示 3 项长江雨课堂模拟作业与测验',
      items: [
        RainHomeworkItem(
          id: 'demo_rain_1',
          courseName: '有限元法与工程仿真',
          title: '第4章 弹性力学变分原理习题作业',
          kind: 'homework',
          deadlineMs: now + 2 * 86400000,
          deadlineText: formatDeadline(now + 2 * 86400000),
          submitted: false,
          url: loginUrl,
        ),
        RainHomeworkItem(
          id: 'demo_rain_2',
          courseName: '现代控制理论',
          title: '状态空间能控能观性单元测验',
          kind: 'quiz',
          deadlineMs: now + 4 * 86400000,
          deadlineText: formatDeadline(now + 4 * 86400000),
          submitted: false,
          url: loginUrl,
        ),
        RainHomeworkItem(
          id: 'demo_rain_3',
          courseName: '数值分析（研）',
          title: '阶段线上开卷测试',
          kind: 'exam',
          deadlineMs: now + 6 * 86400000,
          deadlineText: formatDeadline(now + 6 * 86400000),
          submitted: false,
          url: loginUrl,
        ),
      ],
    );
  }
}
