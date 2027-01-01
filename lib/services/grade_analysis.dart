import 'package:flutter/widgets.dart';

import '../data/models.dart';

class ScoreBandBucket {
  ScoreBandBucket(this.index, this.label, this.color, [this.count = 0]);

  final int index;
  final String label;
  final Color color;
  int count;
}

class GradeDistribution {
  GradeDistribution({
    required this.bands,
    required this.counted,
    required this.excluded,
    required this.maxCount,
  });

  final List<ScoreBandBucket> bands;
  final int counted;
  final int excluded;
  final int maxCount;

  int get excellentPct =>
      counted > 0 && bands.length > 3 ? ((bands[3].count / counted) * 100).round() : 0;
}

class TermTrendPoint {
  TermTrendPoint({
    required this.termKey,
    required this.shortLabel,
    required this.order,
    required this.weightedAvg,
    required this.arithmeticAvg,
    required this.courseCount,
    required this.totalCredits,
  });

  final String termKey;
  final String shortLabel;
  final int order;
  final double weightedAvg;
  final double arithmeticAvg;
  final int courseCount;
  final double totalCredits;
}

class GradeChangeItem {
  GradeChangeItem({
    required this.courseKey,
    required this.courseName,
    required this.termName,
    required this.label,
    required this.detail,
  });

  final String courseKey;
  final String courseName;
  final String termName;
  final String label; // '新成绩' | '成绩更正'
  final String detail;
}

class GradeAnalysis {
  static int bandIndexOf(GradGradeItem item) {
    final v = item.numericScore;
    if (!v.isFinite || v < 0) return -1;
    if (v < 60) return 0;
    if (v < 80) return 1;
    if (v < 90) return 2;
    return 3;
  }

  static GradeDistribution computeDistribution(List<GradGradeItem> items) {
    final bands = <ScoreBandBucket>[
      ScoreBandBucket(0, '<60', const Color(0xFFDC2626)),
      ScoreBandBucket(1, '60-79', const Color(0xFFD97706)),
      ScoreBandBucket(2, '80-89', const Color(0xFF0284C7)),
      ScoreBandBucket(3, '≥90', const Color(0xFF0F766E)),
    ];
    var counted = 0;
    var excluded = 0;
    for (final g in items) {
      final idx = bandIndexOf(g);
      if (idx < 0) {
        excluded++;
      } else {
        counted++;
        bands[idx].count++;
      }
    }
    var maxC = 1;
    for (final b in bands) {
      if (b.count > maxC) maxC = b.count;
    }
    return GradeDistribution(
      bands: bands,
      counted: counted,
      excluded: excluded,
      maxCount: maxC,
    );
  }

  static (int, String) termOrderAndLabel(String termName) {
    final raw = termName.trim();
    if (raw.isEmpty) return (0, '未知');
    final ym = RegExp(r'(20\d{2})\s*[-－/]\s*(20\d{2})?').firstMatch(raw);
    final singleY = RegExp(r'(20\d{2})').firstMatch(raw);
    final y1 = ym != null
        ? int.parse(ym.group(1)!)
        : (singleY != null ? int.parse(singleY.group(1)!) : 0);
    if (y1 <= 0) return (0, raw.length > 6 ? raw.substring(0, 6) : raw);
    final y2 = ym != null && ym.group(2) != null && ym.group(2)!.length == 4
        ? int.parse(ym.group(2)!)
        : y1 + 1;

    var seasonIdx = 3;
    var seasonChar = '秋';
    if (raw.contains('春') || RegExp(r'[-－]2\b|第二学期').hasMatch(raw)) {
      seasonIdx = 1;
      seasonChar = '春';
    } else if (raw.contains('夏') || RegExp(r'[-－]3\b|第三学期').hasMatch(raw)) {
      seasonIdx = 2;
      seasonChar = '夏';
    } else if (raw.contains('冬') ||
        raw.contains('寒') ||
        RegExp(r'[-－]4\b').hasMatch(raw)) {
      seasonIdx = 0;
      seasonChar = '冬';
    }
    final calYear = seasonChar == '秋'
        ? y1
        : (ym != null && ym.group(2) != null ? y2 : y1);
    final shortY = (calYear % 100).toString().padLeft(2, '0');
    return (calYear * 10 + seasonIdx, '$shortY$seasonChar');
  }

  static List<TermTrendPoint> computeTermTrend(List<GradGradeItem> items) {
    final grouped = <String, List<GradGradeItem>>{};
    for (final g in items) {
      if (g.numericScore < 0) continue;
      final key = g.termName.trim().isNotEmpty ? g.termName.trim() : '未分学期';
      grouped.putIfAbsent(key, () => []).add(g);
    }
    final points = <TermTrendPoint>[];
    grouped.forEach((key, list) {
      var wSum = 0.0;
      var wTotal = 0.0;
      var aSum = 0.0;
      var cSum = 0.0;
      for (final g in list) {
        final w = g.credit > 0 ? g.credit : 1.0;
        wSum += g.numericScore * w;
        wTotal += w;
        aSum += g.numericScore;
        if (g.credit > 0) cSum += g.credit;
      }
      final (order, shortLabel) = termOrderAndLabel(key);
      points.add(TermTrendPoint(
        termKey: key,
        shortLabel: shortLabel,
        order: order,
        weightedAvg: wTotal > 0 ? ((wSum / wTotal) * 100).round() / 100 : 0,
        arithmeticAvg: list.isNotEmpty ? ((aSum / list.length) * 100).round() / 100 : 0,
        courseCount: list.length,
        totalCredits: (cSum * 10).round() / 10,
      ));
    });
    points.sort((a, b) => a.order.compareTo(b.order));
    return points;
  }

  static String courseIdentity(GradGradeItem g) {
    final code = g.courseCode.trim().toUpperCase();
    final name = g.courseName.trim();
    return '${g.termName.trim()}|${code.isNotEmpty ? code : name}';
  }

  static String normalizeScoreText(GradGradeItem g) {
    final raw = g.scoreText.trim();
    if (raw.isEmpty || RegExp(r'^[-—–]+$|^待定$|^暂无$|^未公布$').hasMatch(raw)) {
      return '';
    }
    return raw;
  }

  static List<GradeChangeItem> diffGrades(
    List<GradGradeItem> before,
    List<GradGradeItem> after,
  ) {
    if (before.isEmpty || after.isEmpty) return const [];
    final prevMap = <String, String>{};
    for (final g in before) {
      prevMap[courseIdentity(g)] = normalizeScoreText(g);
    }
    final changes = <GradeChangeItem>[];
    for (final g in after) {
      final key = courseIdentity(g);
      final cur = normalizeScoreText(g);
      if (cur.isEmpty) continue;
      if (!prevMap.containsKey(key) || (prevMap[key] ?? '').isEmpty) {
        changes.add(GradeChangeItem(
          courseKey: key,
          courseName: g.courseName,
          termName: g.termName,
          label: '新成绩',
          detail: cur,
        ));
      } else if (prevMap[key] != cur) {
        changes.add(GradeChangeItem(
          courseKey: key,
          courseName: g.courseName,
          termName: g.termName,
          label: '成绩更正',
          detail: '${prevMap[key]} → $cur',
        ));
      }
    }
    return changes;
  }
}
