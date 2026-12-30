import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/market_service.dart';
import '../services/people_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'market_settings_page.dart';
import 'web_browser_page.dart';

class PeopleSearchPage extends StatefulWidget {
  const PeopleSearchPage({super.key});

  @override
  State<PeopleSearchPage> createState() => _PeopleSearchPageState();
}

class _PeopleSearchPageState extends State<PeopleSearchPage> {
  final _queryCtrl = TextEditingController();
  List<HitDeptOption> _departments = quickHitDepts;
  String _selectedDeptId = '';
  String _selectedDeptName = '全校院系';
  String _selectedTitle = '全部职称';
  bool _sortByBrowse = true;
  bool _searching = false;
  String _error = '';
  List<HitPersonCard> _results = [];

  @override
  void initState() {
    super.initState();
    final profile = AppStore.instance.profile;
    if (profile.baseId == 'zhengzhou') {
      _selectedDeptId = '700001';
      _selectedDeptName = '郑州高等研究院';
    } else if (profile.baseId == 'chongqing') {
      _selectedDeptId = '700002';
      _selectedDeptName = '重庆研究院';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDepartments();
      _runSearch();
    });
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDepartments() async {
    final demo = AppStore.instance.session?.demoMode == true;
    final list = await HitPeopleService.fetchDepartments(demoMode: demo);
    if (mounted) setState(() => _departments = list);
  }

  Future<void> _runSearch() async {
    if (_searching) return;
    setState(() {
      _searching = true;
      _error = '';
    });
    try {
      final demo = AppStore.instance.session?.demoMode == true;
      final list = await HitPeopleService.searchPeople(
        query: _queryCtrl.text.trim(),
        deptId: _selectedDeptId,
        titleFilter: _selectedTitle,
        sortByBrowse: _sortByBrowse,
        demoMode: demo,
      );
      if (mounted) setState(() => _results = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _showDeptPickerSheet() async {
    final filterCtrl = TextEditingController();
    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final cs = ctx.colorScheme;
          final kw = filterCtrl.text.trim().toLowerCase();
          final filtered = _departments.where((d) => kw.isEmpty || d.name.toLowerCase().contains(kw)).toList();
          return SafeArea(
            top: false,
            bottom: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  const HitSheetGrabber(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '选择院系 / 地方研究院',
                            style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).maybePop(),
                          icon: const GlyphIcon(AppGlyphs.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: HitTextField(
                      controller: filterCtrl,
                      hintText: '筛选院系/研究院名称（如：航天、郑州、计算）',
                      onChanged: (_) => setModal(() {}),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final d = filtered[index];
                        final active = d.id == _selectedDeptId;
                        return PressSurface(
                          fill: const Color(0x00000000),
                          shape: AppShape.all(12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedDeptId = d.id;
                              _selectedDeptName = d.name;
                            });
                            Navigator.of(ctx).maybePop();
                            _runSearch();
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  d.name,
                                  style: AppTextStyle.footnote
                                      .of(ctx, emphasized: active)
                                      .copyWith(color: active ? hitPrimaryText(ctx) : cs.onSurface),
                                ),
                              ),
                              if (d.group == 'institute') ...[
                                const HitTag(label: '地方研究院', color: hitGreen),
                                const SizedBox(width: 6),
                              ],
                              if (active) GlyphIcon(AppGlyphs.check, size: 16, color: hitPrimaryText(ctx)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    filterCtrl.dispose();
  }

  Future<void> _openPersonDetailSheet(HitPersonCard card) async {
    HapticFeedback.selectionClick();
    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => _PersonDetailSheet(
        card: card,
        hostContext: context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final aiReady = store.marketConfig.hasAiReady();
        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '校内人员与学者检索',
            leading: hitBackButton(context),
            actions: [
              TextButton(
                onPressed: () => pushHitPage<void>(context, const MarketSettingsPage()),
                child: Text(aiReady ? 'AI 设置' : '配 AI'),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              Text(
                aiReady
                    ? '哈工大公开教师主页 · AI 研报已就绪 (${store.marketConfig.model})'
                    : '哈工大公开教师主页 · 支持配置 AI 总结与背景尽调',
                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),

              // Search Bar
              Row(
                children: [
                  Expanded(
                    child: HitTextField(
                      controller: _queryCtrl,
                      hintText: '输入教师/导师姓名搜索（留空按院系浏览）',
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _runSearch(),
                    ),
                  ),
                  if (_queryCtrl.text.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    OutlinedButton(
                      onPressed: () {
                        _queryCtrl.clear();
                        setState(() {});
                        _runSearch();
                      },
                      child: const Text('清空'),
                    ),
                  ],
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _searching ? null : _runSearch,
                    child: Text(_searching ? '检索中' : '搜索'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Department Horizontal Strip
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _showDeptPickerSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: ShapeDecoration(
                          color: hitPrimaryFill(context),
                          shape: AppShape.all(999),
                        ),
                        child: Text(
                          '$_selectedDeptName ⌄',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: const Color(0xFFFFFFFF)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final d in quickHitDepts.where((x) => x.id != _selectedDeptId)) ...[
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedDeptId = d.id;
                            _selectedDeptName = d.name;
                          });
                          _runSearch();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: ShapeDecoration(
                            color: SurfaceLevel.card.colorOf(cs),
                            shape: AppShape.all(999),
                          ),
                          child: Text(
                            d.name,
                            style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Title Filter + Sort Strip
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final tf in hitTitleFilters) ...[
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedTitle = tf);
                          _runSearch();
                        },
                        child: HitTag(
                          label: tf,
                          color: _selectedTitle == tf ? hitPrimaryText(context) : cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _sortByBrowse = !_sortByBrowse);
                        _runSearch();
                      },
                      child: HitTag(
                        label: _sortByBrowse ? '按热度 ⇅' : '最近更新 ⇅',
                        color: hitAmber,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error, style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
                ),

              if (_results.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '共找到 ${_results.length} 位公开学者 · 点击查看详情与 AI 总结分析',
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ),

              if (_searching && _results.isEmpty)
                const HitCard(padding: EdgeInsets.all(18), child: Text('正在检索哈工大公开教师主页…'))
              else if (_results.isEmpty)
                HitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        '未找到匹配的在校公开主页',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '建议清空职称筛选、切换为「全校院系」，或核对姓名拼音后重新搜索。',
                        textAlign: TextAlign.center,
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              else
                for (final p in _results) ...[
                  HitCard(
                    onPressed: () => _openPersonDetailSheet(p),
                    padding: const EdgeInsets.all(14),
                    radius: 18,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: hitPrimaryFill(context), shape: BoxShape.circle),
                          child: Text(
                            p.name.isNotEmpty ? p.name.substring(0, 1) : '师',
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: const Color(0xFFFFFFFF)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    p.name,
                                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                                  ),
                                  if (p.englishName.isNotEmpty && p.englishName != p.name) ...[
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        p.englishName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ),
                                  ] else
                                    const Spacer(),
                                  if (p.browseCount > 0)
                                    Text(
                                      '访问 ${p.browseCount}',
                                      style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                                    ),
                                ],
                              ),
                              if (p.department.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                HitTag(label: p.department, color: hitPrimaryText(context)),
                              ],
                              if (p.shortDesc.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  p.shortDesc,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: GlyphIcon(AppGlyphs.chevronForward, size: 15, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

              const SizedBox(height: 8),
              Text(
                '合规声明：仅检索哈尔滨工业大学官方教师个人主页平台（homepage.hit.edu.cn）主动公开的教职工与学者学术信息。',
                style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PersonDetailSheet extends StatefulWidget {
  const _PersonDetailSheet({
    required this.card,
    required this.hostContext,
  });

  final HitPersonCard card;
  final BuildContext hostContext;

  @override
  State<_PersonDetailSheet> createState() => _PersonDetailSheetState();
}

class _PersonDetailSheetState extends State<_PersonDetailSheet> {
  int _subTab = 0; // 0=主页与 AI 总结, 1=AI 背景·风评·动态
  bool _loadingDetail = true;
  bool _runningAi = false;
  bool _loadingWebIntel = false;
  String _aiError = '';
  HitPersonDetail? _detail;
  HitPersonAiReport? _aiReport;
  HitPersonWebIntelReport? _webIntel;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    final demo = AppStore.instance.session?.demoMode == true;
    final detail = await HitPeopleService.fetchPersonDetail(widget.card, demoMode: demo);
    final local = HitPeopleService.buildLocalSummary(detail);
    if (mounted) {
      setState(() {
        _detail = detail;
        _aiReport = local;
        _loadingDetail = false;
      });
    }
  }

  Future<void> _runAiHomepageSummary() async {
    final d = _detail;
    if (d == null || _runningAi) return;
    final store = AppStore.instance;
    if (!store.marketConfig.hasAiReady()) {
      Navigator.of(context).maybePop();
      if (widget.hostContext.mounted) {
        showHitToast(widget.hostContext, '请先配置 API Key 以解锁 AI 主页深度总结', level: BannerLevel.warning);
        pushHitPage<void>(widget.hostContext, const MarketSettingsPage());
      }
      return;
    }
    setState(() {
      _runningAi = true;
      _aiError = '';
    });
    try {
      final rep = await HitPeopleService.analyzePersonWithAi(
        d,
        store.marketConfig,
        userTrackLabel: ResearchHubHelper.trackLabel(store.profile.track),
      );
      if (mounted) setState(() => _aiReport = rep);
    } catch (e) {
      if (mounted) setState(() => _aiError = e is MarketServiceError ? e.message : 'AI 总结失败');
    } finally {
      if (mounted) setState(() => _runningAi = false);
    }
  }

  Future<void> _runWebIntelRetrieval() async {
    final d = _detail;
    if (d == null || _loadingWebIntel) return;
    setState(() {
      _subTab = 1;
      _loadingWebIntel = true;
    });
    try {
      final store = AppStore.instance;
      final rep = await HitPeopleService.runWebIntelSearchAndAi(
        d,
        store.marketConfig,
        userTrackLabel: ResearchHubHelper.trackLabel(store.profile.track),
        demoMode: store.session?.demoMode == true,
      );
      if (mounted) setState(() => _webIntel = rep);
    } finally {
      if (mounted) setState(() => _loadingWebIntel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final store = AppStore.instance;
    final aiReady = store.marketConfig.hasAiReady();
    final d = _detail;

    return SafeArea(
      top: false,
      bottom: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.90),
        child: Column(
          children: [
            const SizedBox(height: 10),
            const HitSheetGrabber(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: hitPrimaryFill(context), shape: BoxShape.circle),
                    child: Text(
                      widget.card.name.isNotEmpty ? widget.card.name.substring(0, 1) : '师',
                      style: AppTextStyle.title3
                          .of(context, emphasized: true)
                          .copyWith(color: const Color(0xFFFFFFFF)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              widget.card.name,
                              style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: cs.onSurface),
                            ),
                            if (d != null && d.title.isNotEmpty)
                              HitTag(label: d.title, color: hitPrimaryText(context)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.card.department,
                          style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const GlyphIcon(AppGlyphs.close, size: 18),
                  ),
                ],
              ),
            ),

            // 2-Segment Control
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: ShapeDecoration(
                  color: SurfaceLevel.block.colorOf(cs),
                  shape: AppShape.all(12),
                ),
                child: Row(
                  children: [
                    for (final seg in const [(0, '主页与 AI 总结'), (1, 'AI 背景·风评·动态')])
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _subTab = seg.$1);
                            if (seg.$1 == 1 && _webIntel == null && !_loadingWebIntel) {
                              _runWebIntelRetrieval();
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            alignment: Alignment.center,
                            decoration: _subTab == seg.$1
                                ? ShapeDecoration(
                                    color: SurfaceLevel.card.colorOf(cs),
                                    shape: AppShape.all(9),
                                  )
                                : null,
                            child: Text(
                              seg.$2,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: _subTab == seg.$1)
                                  .copyWith(color: _subTab == seg.$1 ? cs.onSurface : cs.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: _loadingDetail
                  ? const Center(child: Text('正在抓取官方教师主页档案…'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      children: _subTab == 0
                          ? _buildHomepageSubView(context, d!, aiReady)
                          : _buildWebIntelSubView(context, d!),
                    ),
            ),

            // Fixed Bottom Action Bar
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.35))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final next = store.profile.copyWith(schoolAdvisor: widget.card.name);
                        await store.saveProfile(next);
                        if (widget.hostContext.mounted) {
                          showHitToast(
                            widget.hostContext,
                            '已将「${widget.card.name}」设为校内导师（月报抬头自动生效）',
                            level: BannerLevel.success,
                          );
                        }
                      },
                      child: const Text('设为校内导师'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context).maybePop();
                        if (widget.hostContext.mounted) {
                          openInAppBrowser(widget.hostContext, '${widget.card.name} 官方主页', widget.card.homepageUrl);
                        }
                      },
                      child: const Text('打开官方主页'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHomepageSubView(BuildContext context, HitPersonDetail d, bool aiReady) {
    final cs = context.colorScheme;
    final rep = _aiReport;
    return [
      if (d.email.isNotEmpty || d.office.isNotEmpty || d.phone.isNotEmpty) ...[
        HitCard(
          padding: const EdgeInsets.all(14),
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (d.email.isNotEmpty)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '邮箱：${d.email}',
                        style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurface),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: d.email));
                        showHitToast(context, '已复制邮箱 ${d.email}', level: BannerLevel.success);
                      },
                      child: const Text('复制'),
                    ),
                  ],
                ),
              if (d.office.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('办公地点：${d.office}', style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant)),
              ],
              if (d.phone.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('电话：${d.phone}', style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],

      // AI Summary Card
      Container(
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(
          color: hitPrimaryFill(context).withValues(alpha: 0.10),
          shape: AppShape.all(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GlyphIcon(AppGlyphs.sparkle, size: 16, color: hitPrimaryText(context)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    rep?.aiGenerated == true ? 'AI 主页深度总结' : '主页速览 · 支持 AI 深度分析',
                    style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                  ),
                ),
                if (rep != null && rep.modelName.isNotEmpty)
                  HitTag(label: rep.modelName, color: hitPrimaryText(context)),
              ],
            ),
            if (_aiError.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(_aiError, style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
            ],
            if (rep != null) ...[
              if (rep.oneLineTag.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  rep.oneLineTag,
                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                ),
              ],
              if (rep.researchFocus.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in rep.researchFocus) HitTag(label: f, color: hitPrimaryText(context)),
                  ],
                ),
              ],
              for (final h in rep.highlights) ...[
                const SizedBox(height: 5),
                Text('• $h', style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.45)),
              ],
              if (rep.advisorFit.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '适配与合作分析：${rep.advisorFit}',
                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                ),
              ],
              if (rep.contactAdvice.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '联系要点：${rep.contactAdvice}',
                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                ),
              ],
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _runningAi ? null : _runAiHomepageSummary,
                    child: Text(_runningAi ? '分析中…' : (aiReady ? 'AI 主页总结' : '配置 AI 密钥')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _loadingWebIntel ? null : _runWebIntelRetrieval,
                    child: const Text('AI 查背景·风评·动态'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(
        '官方主页公开档案原文',
        style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
      ),
      const SizedBox(height: 8),
      if (d.sections.isEmpty)
        HitCard(
          padding: const EdgeInsets.all(14),
          radius: 14,
          child: Text(
            '官方主页暂未解析到结构化正文栏目，请点击下方「打开官方主页」查看完整页面。',
            style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
          ),
        )
      else
        for (final sec in d.sections) ...[
          HitCard(
            padding: const EdgeInsets.all(14),
            radius: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sec.title,
                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                ),
                const SizedBox(height: 6),
                Text(
                  sec.content,
                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.55),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
    ];
  }

  List<Widget> _buildWebIntelSubView(BuildContext context, HitPersonDetail d) {
    final cs = context.colorScheme;
    if (_loadingWebIntel) {
      return [
        const HitCard(
          padding: EdgeInsets.all(18),
          child: Text('正在并发检索今日哈工大动态、全网学术背景与公开讨论线索…'),
        ),
      ];
    }
    final rep = _webIntel;
    if (rep == null) {
      return [
        HitCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              const Text('点击下方按钮启动公开背景、风评与动态检索'),
              const SizedBox(height: 10),
              FilledButton(onPressed: _runWebIntelRetrieval, child: const Text('开始检索')),
            ],
          ),
        ),
      ];
    }

    final encName = Uri.encodeQueryComponent(d.card.name);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              rep.statusNote,
              style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
            ),
          ),
          TextButton(onPressed: _runWebIntelRetrieval, child: const Text('重新检索')),
        ],
      ),
      const SizedBox(height: 8),

      // 4 Color-Coded Analysis Cards
      HitCard(
        color: SurfaceLevel.block.colorOf(cs),
        padding: const EdgeInsets.all(14),
        radius: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('背景情况与学术实力',
                style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface)),
            const SizedBox(height: 6),
            Text(rep.backgroundSummary,
                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.55)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      HitCard(
        color: hitAmber.withValues(alpha: 0.12),
        padding: const EdgeInsets.all(14),
        radius: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('风评与公开口碑线索', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: hitAmber)),
            const SizedBox(height: 6),
            Text(rep.reputationSummary,
                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.55)),
          ],
        ),
      ),
      if (rep.latestUpdates.isNotEmpty) ...[
        const SizedBox(height: 8),
        HitCard(
          color: hitGreen.withValues(alpha: 0.12),
          padding: const EdgeInsets.all(14),
          radius: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('校内与全网最新动态', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: hitGreen)),
              const SizedBox(height: 6),
              for (final u in rep.latestUpdates) ...[
                Text('• $u', style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.5)),
                const SizedBox(height: 3),
              ],
            ],
          ),
        ),
      ],
      if (rep.overallAdvice.isNotEmpty) ...[
        const SizedBox(height: 8),
        HitCard(
          color: hitPrimaryFill(context).withValues(alpha: 0.10),
          padding: const EdgeInsets.all(14),
          radius: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('综合核实与接触建议',
                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: hitPrimaryText(context))),
              const SizedBox(height: 6),
              Text(rep.overallAdvice,
                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.55)),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),

      // 3 Quick External Search Buttons
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => openInAppBrowser(
                widget.hostContext,
                '知乎 · ${d.card.name}',
                'https://www.zhihu.com/search?type=content&q=${Uri.encodeQueryComponent('哈尔滨工业大学 ${d.card.name} 导师 评价')}',
              ),
              child: const Text('知乎直搜'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton(
              onPressed: () => openInAppBrowser(
                widget.hostContext,
                '今日哈工大 · ${d.card.name}',
                'https://today.hit.edu.cn/search?keys=$encName',
              ),
              child: const Text('今日哈工大'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton(
              onPressed: () => openInAppBrowser(
                widget.hostContext,
                '百度学术 · ${d.card.name}',
                'https://xueshu.baidu.com/s?wd=${Uri.encodeQueryComponent('哈尔滨工业大学 ${d.card.name}')}',
              ),
              child: const Text('百度学术'),
            ),
          ),
        ],
      ),

      if (rep.citations.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(
          '原始检索来源（点击核对原网页）',
          style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < rep.citations.length; i++) ...[
          Builder(builder: (context) {
            final c = rep.citations[i];
            final badgeColor = c.category == 'campus'
                ? hitGreen
                : (c.category == 'reputation' ? hitAmber : hitPrimaryText(context));
            final badgeText = c.category == 'campus'
                ? '校内动态'
                : (c.category == 'reputation' ? '风评线索' : '背景报道');
            return HitCard(
              onPressed: () => openInAppBrowser(widget.hostContext, c.title, c.url),
              padding: const EdgeInsets.all(12),
              radius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('[${i + 1}] ',
                          style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(color: badgeColor)),
                      HitTag(label: badgeText, color: badgeColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${c.sourceDomain}${c.dateText.isNotEmpty ? ' · ${c.dateText}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    c.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  if (c.snippet.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      c.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ],
    ];
  }
}
