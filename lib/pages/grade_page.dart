import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/eas_config.dart';
import '../services/eas_service.dart';
import '../services/grade_analysis.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/hit_segmented_control.dart';
import 'eas_web_bridge_page.dart';
import 'login_page.dart';
import 'web_browser_page.dart';

class GradePage extends StatefulWidget {
  const GradePage({super.key});

  @override
  State<GradePage> createState() => _GradePageState();
}

class _GradePageState extends State<GradePage> {
  bool _loading = false;
  String _errorMsg = '';
  bool _needRelogin = false;
  String _selectedFilter = '全部学期';
  bool _editingGoal = false;
  bool _useWeightedTrend = true;
  String _searchQuery = '';
  final _goalCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _goalCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openWebBridgeSync() async {
    final store = AppStore.instance;
    final session = store.session;
    if (session == null || !session.isLoggedIn() || session.demoMode) return;
    final html = await pushHitPage<String>(
      context,
      EasWebBridgePage(
        mode: 'grades',
        termCode: '',
        studentId: session.studentId,
        isCurrentTerm: false,
      ),
    );
    if (html != null && html.isNotEmpty) {
      final items = GradEasService.parseGradesHtml(html);
      if (items != null) {
        final result = GradGradeResult()
          ..items = items
          ..includesAllTerms = true
          ..fetchedAt = DateTime.now().millisecondsSinceEpoch;
        await store.saveGradesCache(result, trackPrevious: true);
        if (mounted) {
          setState(() => _errorMsg = '');
          showHitToast(
            context,
            items.isNotEmpty ? '已同步 ${items.length} 门课程成绩' : '已同步成绩单（当前暂无已公布成绩）',
            level: BannerLevel.success,
          );
        }
        return;
      }
      if (mounted) setState(() => _errorMsg = '网页通道暂未识别到成绩表，请重试或稍后再试');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = AppStore.instance;
      final session = store.session;
      if (session != null && session.isLoggedIn()) {
        _refreshGrades();
      } else if (store.gradesCache == null || store.gradesCache!.items.isEmpty) {
        setState(() {
          _needRelogin = true;
          _errorMsg = '请先登录本部研究生教务系统后查询成绩';
        });
      }
    });
  }

  Future<void> _refreshGrades() async {
    if (_loading) return;
    final store = AppStore.instance;
    final session = store.session;
    if (session == null || !session.isLoggedIn()) {
      setState(() {
        _needRelogin = true;
        _errorMsg = '请先登录本部研究生教务系统后查询成绩';
      });
      return;
    }
    setState(() {
      _loading = true;
      _errorMsg = '';
      _needRelogin = false;
    });
    try {
      final res = await GradEasService.fetchGrades(session);
      await store.saveSession(session);
      await store.saveGradesCache(res, trackPrevious: true);
      if (mounted) setState(() {});
    } on GradEasError catch (e) {
      if (!mounted) return;
      if (e.kind == GradEasErrorKind.gcourseBridgeNeeded) {
        setState(() => _loading = false);
        final html = await pushHitPage<String>(
          context,
          EasWebBridgePage(
            mode: 'grades',
            termCode: '',
            studentId: session.studentId,
            isCurrentTerm: false,
          ),
        );
        if (html != null && html.isNotEmpty) {
          final items = GradEasService.parseGradesHtml(html);
          if (items != null) {
            final result = GradGradeResult()
              ..items = items
              ..includesAllTerms = true
              ..fetchedAt = DateTime.now().millisecondsSinceEpoch;
            await store.saveGradesCache(result, trackPrevious: true);
            if (mounted) {
              setState(() => _errorMsg = '');
              showHitToast(context,
                  items.isNotEmpty ? '已同步 ${items.length} 门课程成绩' : '已同步成绩单（当前暂无已公布成绩）',
                  level: BannerLevel.success);
            }
            return;
          }
          if (mounted) {
            setState(() => _errorMsg = '网页通道暂未识别到成绩表，请重试或稍后再试');
          }
        } else if (mounted) {
          setState(() => _errorMsg = '已取消网页通道同步');
        }
        return;
      }
      setState(() {
        if (e.kind == GradEasErrorKind.yjsglExpired) _needRelogin = true;
        _errorMsg = e.message;
      });
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _goLogin() async {
    await pushHitPage<void>(context, const GradLoginPage());
    if (mounted) {
      final session = AppStore.instance.session;
      if (session != null && session.isLoggedIn()) {
        await _refreshGrades();
      }
    }
  }

  double _scoreToGpa(double score) {
    if (score >= 90) return 4.0;
    if (score >= 85) return 3.7;
    if (score >= 82) return 3.3;
    if (score >= 78) return 3.0;
    if (score >= 75) return 2.7;
    if (score >= 72) return 2.3;
    if (score >= 68) return 2.0;
    if (score >= 64) return 1.5;
    if (score >= 60) return 1.0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final session = store.session;
        final allItems = store.gradesCache?.items ?? <GradGradeItem>[];
        final terms = <String>{
          for (final g in allItems)
            if (g.termName.isNotEmpty) g.termName,
        }.toList()
          ..sort((a, b) => b.compareTo(a));
        final filters = ['全部学期', ...terms];
        if (!filters.contains(_selectedFilter)) _selectedFilter = '全部学期';
        final termVisible = _selectedFilter == '全部学期'
            ? allItems
            : allItems.where((g) => g.termName == _selectedFilter).toList();
        final q = _searchQuery.trim().toLowerCase();
        final visible = q.isEmpty
            ? termVisible
            : termVisible
                .where((g) =>
                    g.courseName.toLowerCase().contains(q) ||
                    g.courseCode.toLowerCase().contains(q) ||
                    g.courseProperty.toLowerCase().contains(q))
                .toList();
        final summary = GradEasService.computeGradeSummary(visible);
        final allSummary = GradEasService.computeGradeSummary(allItems);
        final breakdown = GradEasService.computeCreditBreakdown(allItems);
        final dist = GradeAnalysis.computeDistribution(visible);
        final trend = GradeAnalysis.computeTermTrend(allItems);
        final changes = GradeAnalysis.diffGrades(store.prevGradesCache?.items ?? const [], allItems);
        final changeMap = {for (final c in changes) c.courseKey: c};
        final creditGoal = store.appearance.creditGoal.clamp(1.0, 200.0);
        final loggedIn = session != null && session.isLoggedIn();
        final demo = session?.demoMode == true;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '成绩与绩点',
            leading: hitBackButton(context),
            actions: [
              TextButton(
                onPressed: () => openInAppBrowser(
                  context,
                  '研究生教学评价',
                  '${GradEasUrls.gcourseBase}/',
                ),
                child: const Text('教学评价'),
              ),
              if (loggedIn && !demo)
                TextButton(
                  onPressed: _loading ? null : _openWebBridgeSync,
                  child: const Text('网页同步'),
                ),
              IconButton(
                tooltip: '刷新成绩',
                onPressed: _loading ? null : _refreshGrades,
                icon: const GlyphIcon(AppGlyphs.refresh),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              if (_errorMsg.isNotEmpty) ...[
                Card(
                  radius: 18,
                  fill: colorScheme.error.withValues(alpha: 0.10),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _errorMsg,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.error, height: 1.45),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () {
                              if (_needRelogin) {
                                _goLogin();
                              } else if (!loggedIn) {
                                _goLogin();
                              } else {
                                _refreshGrades();
                              }
                            },
                            child: Text(_needRelogin || !loggedIn ? '登录教务' : '重新查询'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _loading ? null : _refreshGrades,
                            child: const Text('重试'),
                          ),
                          if (loggedIn && !demo) ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _openWebBridgeSync,
                              child: const Text('网页通道'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 成绩汇总卡（WCAG AA 主色）
              Card(
                fill: hitPrimaryFill(context),
                radius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryCell(
                            label: '加权均分',
                            value: summary.weightedAvg > 0 ? summary.weightedAvg.toStringAsFixed(2) : '--',
                          ),
                        ),
                        Expanded(
                          child: _SummaryCell(
                            label: '参考 GPA',
                            value: summary.weightedGpa > 0 ? summary.weightedGpa.toStringAsFixed(2) : '--',
                          ),
                        ),
                        Expanded(
                          child: _SummaryCell(
                            label: '已修学分',
                            value: summary.totalCredits > 0
                                ? (summary.totalCredits == summary.totalCredits.roundToDouble()
                                    ? summary.totalCredits.toStringAsFixed(0)
                                    : summary.totalCredits.toStringAsFixed(1))
                                : '0',
                          ),
                        ),
                        Expanded(
                          child: _SummaryCell(label: '课程数', value: '${summary.totalCourses}'),
                        ),
                      ],
                    ),
                    if (store.gradesCache != null && store.gradesCache!.fetchedAt > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        '上次同步：${_fmtTime(store.gradesCache!.fetchedAt)} · 4.0 制参考换算',
                        style: AppTextStyle.caption1.of(context).copyWith(
                              color: const Color(0xCCFFFFFF),
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 毕业学分进度 & 分类学分拆解（对齐鸿蒙 v1.4.1）
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '毕业学分进度',
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '总已修 ${allSummary.totalCredits.toStringAsFixed(1)} / 目标 ${creditGoal.toStringAsFixed(0)} 学分',
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            _goalCtrl.text = creditGoal.toStringAsFixed(0);
                            setState(() => _editingGoal = !_editingGoal);
                          },
                          child: Text(_editingGoal ? '收起' : '设置目标'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 8,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(
                                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                              ),
                            ),
                            FractionallySizedBox(
                              widthFactor: (allSummary.totalCredits / creditGoal).clamp(0.0, 1.0),
                              child: ColoredBox(color: hitPrimaryFill(context)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_editingGoal) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final preset in const [(32.0, '硕士 32 学分'), (14.0, '博士 14 学分'), (38.0, '直博 38 学分')])
                            GestureDetector(
                              onTap: () {
                                _goalCtrl.text = preset.$1.toStringAsFixed(0);
                                store.saveAppearance(store.appearance.copyWith(creditGoal: preset.$1));
                                setState(() => _editingGoal = false);
                                showHitToast(context, '已设为 ${preset.$2}', level: BannerLevel.success);
                              },
                              child: HitTag(label: preset.$2, color: hitPrimaryText(context)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: HitTextField(
                              controller: _goalCtrl,
                              hintText: '自定义学分目标（1–200）',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final v = double.tryParse(_goalCtrl.text.trim());
                              if (v == null || v < 1 || v > 200) {
                                showHitToast(context, '请输入 1–200 的学分目标', level: BannerLevel.warning);
                                return;
                              }
                              store.saveAppearance(store.appearance.copyWith(creditGoal: v));
                              setState(() => _editingGoal = false);
                              showHitToast(context, '毕业学分目标已更新', level: BannerLevel.success);
                            },
                            child: const Text('保存'),
                          ),
                        ],
                      ),
                    ],
                    if (breakdown.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final b in breakdown)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: ShapeDecoration(
                                color: SurfaceLevel.block.colorOf(colorScheme),
                                shape: AppShape.all(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: Color(b.colorValue),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${b.label} ${b.credits.toStringAsFixed(1)} 学分（${b.courses} 门）',
                                    style: AppTextStyle.caption2
                                        .of(context)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 成绩异动检测（较上次同步有新增或分数更正）
              if (changes.isNotEmpty) ...[
                HitCard(
                  padding: const EdgeInsets.all(14),
                  color: hitGreen.withValues(alpha: isDarkContext(context) ? 0.16 : 0.09),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const HitTag(label: '成绩变动检测', color: hitGreen),
                          const SizedBox(width: 8),
                          Text(
                            '发现 ${changes.length} 项更新',
                            style: AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final c in changes.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${c.label}：${c.courseName}（${c.detail}）',
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 分数段分布可视化
              if (dist.counted > 0) ...[
                HitCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '分数段分布',
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                          ),
                          Text(
                            '计分 ${dist.counted} 门 · 90+ 占比 ${dist.excellentPct}%',
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final b in dist.bands)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                  children: [
                                    Text(
                                      '${b.count}',
                                      style: AppTextStyle.caption2
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      height: (b.count == 0
                                              ? 4.0
                                              : (b.count / dist.maxCount) * 52.0)
                                          .clamp(4.0, 52.0),
                                      decoration: ShapeDecoration(
                                        color: b.color,
                                        shape: AppShape.all(6),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      b.label,
                                      style: AppTextStyle.caption2
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 跨学期均分趋势（支持加权/算术切换）
              if (trend.length >= 2) ...[
                HitCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '跨学期成绩趋势',
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                          ),
                          SizedBox(
                            width: 148,
                            child: HitSegmentedControl<bool>(
                              value: _useWeightedTrend,
                              onChanged: (v) => setState(() => _useWeightedTrend = v),
                              segments: const [
                                HitSegment(value: true, label: '加权'),
                                HitSegment(value: false, label: '算术'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final pt in trend) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 68,
                                child: Text(
                                  pt.shortLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle.caption2
                                      .of(context)
                                      .copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: SizedBox(
                                    height: 8,
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: ColoredBox(
                                            color: colorScheme.outlineVariant
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        FractionallySizedBox(
                                          widthFactor: ((_useWeightedTrend
                                                      ? pt.weightedAvg
                                                      : pt.arithmeticAvg) /
                                                  100.0)
                                              .clamp(0.0, 1.0),
                                          child: ColoredBox(color: hitPrimaryFill(context)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  (_useWeightedTrend ? pt.weightedAvg : pt.arithmeticAvg)
                                      .toStringAsFixed(1),
                                  textAlign: TextAlign.right,
                                  style: AppTextStyle.caption1
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 课程检索框
              if (allItems.isNotEmpty) ...[
                HitTextField(
                  controller: _searchCtrl,
                  hintText: '搜索课程名 / 课号 / 课程性质…',
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 10),
              ],

              if (terms.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in filters) ...[
                        GestureDetector(
                          onTap: () => setState(() => _selectedFilter = f),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: ShapeDecoration(
                              color: _selectedFilter == f
                                  ? hitPrimaryFill(context)
                                  : SurfaceLevel.block.colorOf(colorScheme),
                              shape: AppShape.all(999),
                            ),
                            child: Text(
                              f,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: _selectedFilter == f)
                                  .copyWith(
                                    color: _selectedFilter == f
                                        ? const Color(0xFFFFFFFF)
                                        : colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      GlyphIcon(AppGlyphs.refresh, size: 18, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '正在从研究生课程系统查询成绩…',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),

              if (visible.isEmpty && !_loading)
                HitCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      GlyphIcon(AppGlyphs.resources, size: 32, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
                      const SizedBox(height: 8),
                      Text(
                        loggedIn ? '暂无已公布成绩记录' : '登录后同步已公布成绩',
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        loggedIn
                            ? '可点击右上角“刷新”，或退出后重新登录教务再试'
                            : '支持查询本部研究生已公布成绩，自动按学期统计加权均分与 4.0 参考 GPA，并支持离线缓存',
                        textAlign: TextAlign.center,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                      ),
                      if (!loggedIn) ...[
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _goLogin,
                          child: const Text('登录教务'),
                        ),
                      ],
                    ],
                  ),
                )
              else
                for (final g in visible) ...[
                  _GradeCard(
                    item: g,
                    scoreToGpa: _scoreToGpa,
                    change: changeMap[GradeAnalysis.courseIdentity(g)],
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        );
      },
    );
  }

  String _fmtTime(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyle.title2
              .of(context, emphasized: true)
              .copyWith(color: const Color(0xFFFFFFFF)),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyle.caption1
              .of(context)
              .copyWith(color: const Color(0xD8FFFFFF)),
        ),
      ],
    );
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.item, required this.scoreToGpa, this.change});

  final GradGradeItem item;
  final double Function(double) scoreToGpa;
  final GradeChangeItem? change;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final hasNum = item.numericScore >= 0;
    final passed = !hasNum || item.numericScore >= 60;
    final scoreColor = passed ? hitGreen : colorScheme.error;
    return Card(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.courseName,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ),
                    if (change != null) ...[
                      const SizedBox(width: 6),
                      HitTag(
                        label: change!.label,
                        color: change!.label == '新成绩' ? hitGreen : hitAmber,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (item.termName.isNotEmpty) item.termName,
                    if (item.courseProperty.isNotEmpty) item.courseProperty,
                    if (item.credit > 0) '${item.credit == item.credit.roundToDouble() ? item.credit.toStringAsFixed(0) : item.credit.toStringAsFixed(1)} 学分',
                  ].join(' · '),
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.scoreText.isNotEmpty ? item.scoreText : '--',
                style: AppTextStyle.title3
                    .of(context, emphasized: true)
                    .copyWith(color: scoreColor),
              ),
              if (hasNum)
                Text(
                  'GPA ${scoreToGpa(item.numericScore).toStringAsFixed(1)}',
                  style: AppTextStyle.caption2
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
