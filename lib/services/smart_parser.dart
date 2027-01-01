import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/market_models.dart';
import '../data/models.dart';
import 'campus_map.dart';

class SmartScheduleDraft {
  String kind = 'task';
  String title = '';
  String category = '科研';
  String dateText = '';
  String timeText = '';
  String location = '';
  String seat = '';
  String note = '';
  bool usedAi = false;
  String summaryTip = '';
}

class SmartScheduleParser {
  static SmartScheduleDraft parseLocally(String rawText,
      {int? nowMs, String preferredKind = ''}) {
    final out = SmartScheduleDraft();
    final text = rawText.replaceAll('\r', '\n').trim();
    if (text.isEmpty) return out;
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);

    final isExamKeyword = RegExp(r'(考试|期末考|期中考|闭卷|开卷|考场|座位|补考|缓考|机考|笔试)').hasMatch(text);
    if (preferredKind == 'exam' || (preferredKind.isEmpty && isExamKeyword)) {
      out.kind = 'exam';
      out.category = '考试';
    } else {
      out.kind = 'task';
      out.category = _detectCategory(text);
    }

    out.dateText = _extractDate(text, now);
    out.timeText = _extractTime(text);
    out.location = _extractLocation(text);

    final seatMatch = RegExp(r'(?:座位号?|座号|座)[:：\s]*([A-Za-z]?\d{1,4}号?)').firstMatch(text);
    if (seatMatch != null) {
      out.seat = seatMatch.group(1)!.replaceFirst(RegExp(r'号$'), '');
    }

    final notes = <String>[];
    if (text.contains('闭卷')) notes.add('闭卷');
    if (text.contains('开卷')) notes.add('开卷');
    if (text.contains('计算器')) notes.add('可带计算器');
    if (text.contains('PPT') || text.contains('ppt')) notes.add('需准备 PPT');
    if (text.contains('准考证') || text.contains('一卡通') || text.contains('学生证')) notes.add('记得带证件');
    out.note = notes.join(' · ');

    out.title = _extractTitle(text, out);
    out.usedAi = false;
    out.summaryTip = '本地智能规则已自动提取关键字段，可直接核对保存';
    return out;
  }

  static Future<SmartScheduleDraft> parseWithAiOrLocal(
    String rawText,
    MarketAiConfig? config, {
    int? nowMs,
    String preferredKind = '',
  }) async {
    final now = DateTime.fromMillisecondsSinceEpoch(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    final localDraft = parseLocally(rawText, nowMs: now.millisecondsSinceEpoch, preferredKind: preferredKind);
    if (config == null || !config.hasAiReady() || rawText.trim().length < 4) {
      return localDraft;
    }

    final todayStr = _formatYmd(now);
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final todayDow = weekdays[now.weekday - 1];
    final sysPrompt = '你是哈工大研究生日程解析助手。今天是 $todayStr（$todayDow）。'
        '请把用户输入的一段校园通知/口语日程提取为严格 JSON 对象（不要输出任何额外文字）：'
        '{"kind":"exam或task","title":"简短课程名或待办标题","category":"科研/组会/论文/作业/考试之一",'
        '"dateText":"YYYY-MM-DD或空","timeText":"HH:MM-HH:MM或HH:MM或空","location":"教学楼教室或空","seat":"座位号或空","note":"补充要点如闭卷/带计算器或空"}';

    final cleanBase = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final endpoint = cleanBase.endsWith('/chat/completions') ? cleanBase : '$cleanBase/chat/completions';
    final payload = {
      'model': config.model.trim(),
      'temperature': 0.1,
      'messages': [
        {'role': 'system', 'content': sysPrompt},
        {'role': 'user', 'content': rawText.trim().substring(0, rawText.trim().length > 1200 ? 1200 : rawText.trim().length)},
      ],
    };

    try {
      final resp = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${config.apiKey.trim()}',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
        final aiDraft = parseAiReply(body, localDraft, preferredKind);
        if (aiDraft != null) return aiDraft;
      }
    } catch (_) {
    }
    return localDraft;
  }

  static SmartScheduleDraft? parseAiReply(
      String respBody, SmartScheduleDraft fallback, String preferredKind) {
    try {
      final root = jsonDecode(respBody);
      if (root is! Map) return null;
      final choices = root['choices'];
      if (choices is! List || choices.isEmpty) return null;
      final first = choices[0];
      if (first is! Map) return null;
      final msg = first['message'];
      var content = msg is Map ? (msg['content']?.toString() ?? '') : '';
      content = content.replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '').trim();
      final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false).firstMatch(content);
      if (fence != null) content = fence.group(1)!.trim();
      final sIdx = content.indexOf('{');
      final eIdx = content.lastIndexOf('}');
      if (sIdx < 0 || eIdx <= sIdx) return null;
      final rec = jsonDecode(content.substring(sIdx, eIdx + 1));
      if (rec is! Map) return null;
      final out = SmartScheduleDraft();
      final rawKind = (rec['kind']?.toString() ?? '').trim().toLowerCase();
      out.kind = preferredKind.isNotEmpty ? preferredKind : (rawKind == 'exam' ? 'exam' : 'task');
      out.title = (rec['title']?.toString() ?? '').trim();
      if (out.title.isEmpty) out.title = fallback.title;
      final cat = (rec['category']?.toString() ?? '').trim();
      out.category = ['科研', '组会', '论文', '作业', '考试'].contains(cat) ? cat : fallback.category;
      out.dateText = _nonEmptyOr(rec['dateText'], fallback.dateText);
      out.timeText = _nonEmptyOr(rec['timeText'], fallback.timeText);
      out.location = _nonEmptyOr(rec['location'], fallback.location);
      out.seat = _nonEmptyOr(rec['seat'], fallback.seat);
      out.note = _nonEmptyOr(rec['note'], fallback.note);
      out.usedAi = true;
      out.summaryTip = 'BYOK AI 已智能提炼字段，请核对后保存';
      return out;
    } catch (_) {
      return null;
    }
  }

  static String _nonEmptyOr(Object? v, String fallback) {
    final s = (v?.toString() ?? '').trim();
    return s.isNotEmpty ? s : fallback;
  }

  static String _detectCategory(String text) {
    if (RegExp(r'(组会|例会|讨论班|汇报|seminar)', caseSensitive: false).hasMatch(text)) return '组会';
    if (RegExp(r'(论文|开题|中期|答辩|投稿|审稿|文献|期刊|会议)').hasMatch(text)) return '论文';
    if (RegExp(r'(作业|大作业|实验报告|习题|ddl|截止)', caseSensitive: false).hasMatch(text)) return '作业';
    if (RegExp(r'(考试|期末|期中|考场)').hasMatch(text)) return '考试';
    return '科研';
  }

  static String _extractDate(String text, DateTime now) {
    final nowMs = now.millisecondsSinceEpoch;
    final fullMatch = RegExp(r'(20\d{2})[-/.年](\d{1,2})[-/.月](\d{1,2})日?').firstMatch(text);
    if (fullMatch != null) {
      return '${fullMatch.group(1)}-${fullMatch.group(2)!.padLeft(2, '0')}-${fullMatch.group(3)!.padLeft(2, '0')}';
    }
    final mdMatch = RegExp(r'(\d{1,2})月(\d{1,2})[日号]?').firstMatch(text);
    if (mdMatch != null) {
      final m = int.parse(mdMatch.group(1)!);
      final d = int.parse(mdMatch.group(2)!);
      var y = now.year;
      if (m < now.month - 6) y += 1;
      return '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    }
    if (text.contains('今天') || text.contains('今晚')) return _formatYmd(now);
    if (text.contains('明天') || text.contains('明晚')) {
      return _formatYmd(DateTime.fromMillisecondsSinceEpoch(nowMs + 86400000));
    }
    if (text.contains('后天')) {
      return _formatYmd(DateTime.fromMillisecondsSinceEpoch(nowMs + 2 * 86400000));
    }
    final relWeek = RegExp(r'(本|这|下)?(?:周|星期)([一二三四五六日天])').firstMatch(text);
    if (relWeek != null) {
      final prefix = relWeek.group(1) ?? '';
      final dayChar = relWeek.group(2)!;
      const map = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '日': 7, '天': 7};
      final targetDow = map[dayChar] ?? 1;
      final curDow = now.weekday;
      var delta = targetDow - curDow;
      if (prefix == '下') {
        delta += 7;
      } else if (prefix.isEmpty && delta < 0) {
        delta += 7;
      }
      return _formatYmd(DateTime.fromMillisecondsSinceEpoch(nowMs + delta * 86400000));
    }
    return '';
  }

  static String _extractTime(String text) {
    final rangeMatch = RegExp(r'(\d{1,2})[:：](\d{2})\s*[-~至到]\s*(\d{1,2})[:：](\d{2})').firstMatch(text);
    if (rangeMatch != null) {
      return '${rangeMatch.group(1)!.padLeft(2, '0')}:${rangeMatch.group(2)}-'
          '${rangeMatch.group(3)!.padLeft(2, '0')}:${rangeMatch.group(4)}';
    }
    final secMatch = RegExp(r'第?\s*(\d{1,2})\s*[-~至,，]\s*(\d{1,2})\s*节').firstMatch(text);
    if (secMatch != null) {
      final s = int.parse(secMatch.group(1)!).clamp(1, 12);
      final e = int.parse(secMatch.group(2)!).clamp(s, 12);
      return '${officialPeriods[s - 1].startLabel()}-${officialPeriods[e - 1].endLabel()}';
    }
    final singleColon = RegExp(r'(上午|下午|晚上|晚|中午)?\s*(\d{1,2})[:：](\d{2})').firstMatch(text);
    if (singleColon != null) {
      var h = int.parse(singleColon.group(2)!);
      final p = singleColon.group(1) ?? '';
      if ((p == '下午' || p == '晚上' || p == '晚') && h >= 1 && h <= 11) h += 12;
      return '${h.toString().padLeft(2, '0')}:${singleColon.group(3)}';
    }
    final cnTime = RegExp(r'(上午|下午|晚上|晚|中午)?\s*(\d{1,2})点(半|\d{1,2}分?)?').firstMatch(text);
    if (cnTime != null) {
      var h = int.parse(cnTime.group(2)!);
      final p = cnTime.group(1) ?? '';
      if ((p == '下午' || p == '晚上' || p == '晚') && h >= 1 && h <= 11) h += 12;
      var m = '00';
      final tail = cnTime.group(3);
      if (tail == '半') {
        m = '30';
      } else if (tail != null && tail.isNotEmpty) {
        m = tail.replaceAll('分', '').padLeft(2, '0');
      }
      return '${h.toString().padLeft(2, '0')}:$m';
    }
    return '';
  }

  static String _extractLocation(String text) {
    final roomRegex = RegExp(
        r'((?:一区|一校区|二区|二校区)?(?:正心|诚意|致知|格物|明德|理学|电机|主楼|新技术|制造|机械|材料|动力|交通|土木|市政|环境|活动中心|图书馆|科学园|建筑馆)楼?[A-Za-z0-9\-栋室]{0,8})');
    final m = roomRegex.firstMatch(text);
    if (m != null) return m.group(1)!.trim();
    final matched = HitCampusMap.matchBuilding(text);
    if (matched != null) return matched.name;
    return '';
  }

  static String _extractTitle(String text, SmartScheduleDraft draft) {
    final quoted = RegExp(r'[《「【]([^》」】]{2,26})[》」】]').firstMatch(text);
    if (quoted != null) return quoted.group(1)!.trim();
    var cleaned = text
        .replaceAll(RegExp(r'20\d{2}[-/.年]\d{1,2}[-/.月]\d{1,2}日?'), ' ')
        .replaceAll(RegExp(r'\d{1,2}月\d{1,2}[日号]?'), ' ')
        .replaceAll(RegExp(r'(?:本|这|下)?(?:周|星期)[一二三四五六日天]'), ' ')
        .replaceAll(RegExp(r'(?:今天|今晚|明天|明晚|后天)'), ' ')
        .replaceAll(RegExp(r'\d{1,2}[:：]\d{2}\s*[-~至到]\s*\d{1,2}[:：]\d{2}'), ' ')
        .replaceAll(RegExp(r'(?:上午|下午|晚上|晚|中午)?\s*\d{1,2}[:：]\d{2}'), ' ')
        .replaceAll(RegExp(r'(?:上午|下午|晚上|晚|中午)?\s*\d{1,2}点(?:半|\d{1,2}分?)?'), ' ')
        .replaceAll(RegExp(r'第?\s*\d{1,2}\s*[-~至,，]\s*\d{1,2}\s*节'), ' ')
        .replaceAll(RegExp(r'(?:座位号?|座号|座)[:：\s]*[A-Za-z]?\d{1,4}号?'), ' ')
        .replaceAll(RegExp(r'(?:地点|考场|教室|时间)[:：]?'), ' ');
    if (draft.location.isNotEmpty) {
      cleaned = cleaned.replaceAll(draft.location, ' ');
    }
    cleaned = cleaned.replaceAll(RegExp(r'[，,。；;、\s]+'), ' ').trim();
    if (cleaned.length > 28) cleaned = cleaned.substring(0, 28);
    return cleaned.isNotEmpty ? cleaned : text.substring(0, text.length > 24 ? 24 : text.length);
  }

  static String _formatYmd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 将多行/多条群消息、DDL 清单或考表拆分为批量日程草稿。
  static List<SmartScheduleDraft> parseBatchLocally(
    String rawText, {
    int? nowMs,
    String preferredKind = '',
  }) {
    final text = rawText.replaceAll('\r', '\n').trim();
    if (text.isEmpty) return const [];
    final segments = _splitBatchSegments(text);
    final drafts = <SmartScheduleDraft>[];
    final seen = <String>{};
    for (final seg in segments) {
      final d = parseLocally(seg, nowMs: nowMs, preferredKind: preferredKind);
      if (d.title.trim().isEmpty) continue;
      final sig = '${d.kind}|${d.title}|${d.dateText}|${d.timeText}';
      if (seen.add(sig)) {
        drafts.add(d);
      }
    }
    if (drafts.isEmpty) {
      final single = parseLocally(text, nowMs: nowMs, preferredKind: preferredKind);
      if (single.title.trim().isNotEmpty) drafts.add(single);
    }
    return drafts;
  }

  static List<String> _splitBatchSegments(String text) {
    final lines = text
        .split(RegExp(r'\n+'))
        .map((l) => l.replaceFirst(RegExp(r'^\s*(?:[\-\*•·]|(?:\d{1,2}|[一二三四五六七八九十])[.、)）])\s*'), '').trim())
        .where((l) => l.length >= 4)
        .toList();
    if (lines.length >= 2) return lines;
    final bySemicolon = text
        .split(RegExp(r'[；;]+'))
        .map((s) => s.trim())
        .where((s) => s.length >= 4)
        .toList();
    if (bySemicolon.length >= 2) return bySemicolon;
    return [text];
  }

  static Future<List<SmartScheduleDraft>> parseBatchWithAiOrLocal(
    String rawText,
    MarketAiConfig? config, {
    int? nowMs,
    String preferredKind = '',
  }) async {
    final now = DateTime.fromMillisecondsSinceEpoch(
      nowMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    final localList = parseBatchLocally(
      rawText,
      nowMs: now.millisecondsSinceEpoch,
      preferredKind: preferredKind,
    );
    if (config == null || !config.hasAiReady() || rawText.trim().length < 6) {
      return localList;
    }

    final todayStr = _formatYmd(now);
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final todayDow = weekdays[now.weekday - 1];
    final sysPrompt = '你是哈工大研究生批量日程提取助手。今天是 $todayStr（$todayDow）。'
        '请将用户输入的一段或多条通知/DDL/考试安排拆解为严格 JSON 数组（只输出 JSON 数组，不要输出任何额外解释）：'
        '[{"kind":"exam或task","title":"简短标题","category":"科研/组会/论文/作业/考试之一",'
        '"dateText":"YYYY-MM-DD或空","timeText":"HH:MM-HH:MM或HH:MM或空","location":"教学楼教室或空","seat":"座位号或空","note":"补充要点或空"}]';
    final cleanBase = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final endpoint = cleanBase.endsWith('/chat/completions')
        ? cleanBase
        : '$cleanBase/chat/completions';
    final trimmedInput = rawText.trim();
    final payload = {
      'model': config.model.trim(),
      'temperature': 0.1,
      'messages': [
        {'role': 'system', 'content': sysPrompt},
        {
          'role': 'user',
          'content': trimmedInput.length > 2400 ? trimmedInput.substring(0, 2400) : trimmedInput,
        },
      ],
    };
    try {
      final resp = await http
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${config.apiKey.trim()}',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
        final parsed = _parseBatchAiReply(body, preferredKind);
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (_) {}
    return localList;
  }

  static List<SmartScheduleDraft> _parseBatchAiReply(
    String respBody,
    String preferredKind,
  ) {
    try {
      final root = jsonDecode(respBody);
      if (root is! Map) return const [];
      final choices = root['choices'];
      if (choices is! List || choices.isEmpty) return const [];
      final first = choices[0];
      if (first is! Map) return const [];
      final msg = first['message'];
      var content = msg is Map ? (msg['content']?.toString() ?? '') : '';
      content = content
          .replaceAll(RegExp(r'<think>[\s\S]*?<\/think>', caseSensitive: false), '')
          .trim();
      final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false).firstMatch(content);
      if (fence != null) content = fence.group(1)!.trim();
      final aStart = content.indexOf('[');
      final aEnd = content.lastIndexOf(']');
      if (aStart < 0 || aEnd <= aStart) return const [];
      final arr = jsonDecode(content.substring(aStart, aEnd + 1));
      if (arr is! List) return const [];
      final out = <SmartScheduleDraft>[];
      for (final item in arr) {
        if (item is! Map) continue;
        final title = (item['title']?.toString() ?? '').trim();
        if (title.isEmpty) continue;
        final d = SmartScheduleDraft();
        final rawKind = (item['kind']?.toString() ?? '').trim().toLowerCase();
        d.kind = preferredKind.isNotEmpty
            ? preferredKind
            : (rawKind == 'exam' ? 'exam' : 'task');
        d.title = title;
        final cat = (item['category']?.toString() ?? '').trim();
        d.category = ['科研', '组会', '论文', '作业', '考试'].contains(cat)
            ? cat
            : (d.kind == 'exam' ? '考试' : '科研');
        d.dateText = (item['dateText']?.toString() ?? '').trim();
        d.timeText = (item['timeText']?.toString() ?? '').trim();
        d.location = (item['location']?.toString() ?? '').trim();
        d.seat = (item['seat']?.toString() ?? '').trim();
        d.note = (item['note']?.toString() ?? '').trim();
        d.usedAi = true;
        d.summaryTip = 'BYOK AI 批量解析';
        out.add(d);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}
