import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/market_models.dart';
import '../icons/app_glyphs.dart';
import '../services/feed_fetcher.dart';
import '../services/market_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/article_detail_sheet.dart';
import '../widgets/common.dart';
import 'market_settings_page.dart';
import 'people_search_page.dart';

class CampusPage extends StatefulWidget {
  const CampusPage({super.key});

  @override
  State<CampusPage> createState() => _CampusPageState();
}

class _CampusPageState extends State<CampusPage> {
  final _searchController = TextEditingController();
  final _jobController = TextEditingController();

  int _activeChannel = 0;
  bool _searchingOfficial = false;
  bool _searchingAiAnswer = false;
  OfficialSearchResult? _searchResult;

  String _noticeCategoryFilter = 'all';
  String _noticeSourceFilter = 'all';
  bool _showRoutineOverride = false;
  bool _fetchingNotices = false;
  bool _summarizingNotices = false;

  String _jobKindFilter = 'all';
  String _activeJobKeyword = '';
  bool _fetchingJobs = false;
  bool _summarizingJobs = false;

  String _statusTip = '';
  bool _statusIsError = false;
  bool _autoFetchedNotices = false;
  bool _autoFetchedJobs = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = AppStore.instance;
      if (store.privacyAccepted &&
          store.marketItems.isEmpty &&
          !_autoFetchedNotices &&
          store.session?.demoMode != true) {
        _autoFetchedNotices = true;
        _refreshNotices(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jobController.dispose();
    super.dispose();
  }

  void _setStatus(String msg, [bool isErr = false]) {
    if (!mounted) return;
    setState(() {
      _statusTip = msg;
      _statusIsError = isErr;
    });
  }

  // ==================== 官方通知 ====================

  Future<void> _refreshNotices({bool silent = false}) async {
    if (_fetchingNotices) return;
    final store = AppStore.instance;
    final config = store.marketConfig;
    setState(() => _fetchingNotices = true);
    if (!silent) {
      _setStatus('正在并发抓取 ${config.enabledSourceIds.length} 个哈工大官方网站...');
    }
    try {
      final report = await PublicFeedFetcher.fetchOfficialCampusSources(config);
      if (report.items.isEmpty) {
        _setStatus('暂未拉取到官方通知，请检查网络连接或点击右上角“官网筛选”确认已勾选官方源', true);
        return;
      }
      final merged = MarketIntelService.mergeIntelItems(store.marketItems, report.items);
      final meta = MarketFeedMeta()
        ..updatedAt = DateTime.now().millisecondsSinceEpoch
        ..totalFetched = report.items.length
        ..sourceLabel = '${report.succeededSources.length} 个哈工大官方源'
        ..digestSummary = store.marketMeta.digestSummary;
      await store.saveMarketItems(merged);
      await store.saveMarketMeta(meta);
      _setStatus(
          '已更新 ${report.items.length} 条官方通知（${report.succeededSources.length} 个官网直连'
          '${report.routineCount > 0 ? '，自动折叠例行水贴 ${report.routineCount} 条' : ''}）');
      if (!silent && mounted) showHitToast(context, '已同步最新校内官方通知', level: BannerLevel.success);
    } catch (e) {
      _setStatus(e.toString(), true);
    } finally {
      if (mounted) setState(() => _fetchingNotices = false);
    }
  }

  Future<void> _summarizeNotices() async {
    if (_summarizingNotices) return;
    final store = AppStore.instance;
    final config = store.marketConfig;
    if (!config.hasAiReady()) {
      showHitToast(context, 'AI 精编为可选增强功能，请先填入 API Key', level: BannerLevel.warning);
      pushHitPage<void>(context, const MarketSettingsPage());
      return;
    }
    setState(() => _summarizingNotices = true);
    _setStatus('正在读取最新高优官方通知正文并由 ${config.model} 提炼硕博要事...');
    try {
      var base = store.marketItems;
      if (base.isEmpty) {
        final rep = await PublicFeedFetcher.fetchOfficialCampusSources(config);
        base = rep.items;
      }
      final parsed = await MarketIntelService.summarizeOfficialNoticesWithAi(base, config);
      final merged = MarketIntelService.mergeIntelItems(base, parsed.items);
      final meta = MarketFeedMeta()
        ..updatedAt = DateTime.now().millisecondsSinceEpoch
        ..sourceLabel = 'AI 官方原文精编 · ${config.model}'
        ..digestSummary = parsed.digestSummary
        ..totalFetched = merged.length;
      await store.saveMarketItems(merged);
      await store.saveMarketMeta(meta);
      _setStatus('已完成官方正文提炼（共精编 ${parsed.items.length} 条重点通知）');
      if (mounted) showHitToast(context, '硕博要事简报已更新', level: BannerLevel.success);
    } catch (e) {
      final msg = e is MarketServiceError ? e.message : e.toString();
      _setStatus(msg, true);
      if (mounted) showHitToast(context, msg, level: BannerLevel.error);
    } finally {
      if (mounted) setState(() => _summarizingNotices = false);
    }
  }

  // ==================== 官方精准检索 ====================

  Future<void> _runOfficialSearch([String? query, bool forceAi = false]) async {
    final q = (query ?? _searchController.text).trim();
    if (q.isEmpty) {
      showHitToast(context, '请输入要检索的关键词，如“正心楼封楼”“硕博答辩”', level: BannerLevel.warning);
      return;
    }
    _searchController.text = q;
    if (_searchingOfficial) return;
    final store = AppStore.instance;
    setState(() {
      _searchingOfficial = true;
      _searchResult = null;
    });
    _setStatus('正在检索哈工大官方网站并自动读取候选正文...');
    try {
      final res = await PublicFeedFetcher.searchHitOfficial(q, store.marketItems, store.jobItems);
      if (!mounted) return;
      setState(() => _searchResult = res);
      _setStatus(res.statusNote);
      final config = store.marketConfig;
      final shouldRunAi =
          (forceAi || config.enableAiSearch) && config.hasAiReady() && res.citations.isNotEmpty;
      if (shouldRunAi) {
        await _enhanceSearchAi(res);
      } else if (forceAi && !config.hasAiReady()) {
        if (mounted) {
          showHitToast(context, '已返回纯官方检索结果；如需 AI 自动读正文总结，请在设置中填写 API Key');
        }
      }
    } catch (e) {
      final msg = e.toString();
      _setStatus('官方检索失败，请检查网络：$msg', true);
      if (mounted) showHitToast(context, '官方检索失败，请检查网络', level: BannerLevel.error);
    } finally {
      if (mounted) setState(() => _searchingOfficial = false);
    }
  }

  Future<void> _enhanceSearchAi(OfficialSearchResult current) async {
    if (_searchingAiAnswer) return;
    final store = AppStore.instance;
    final config = store.marketConfig;
    if (!config.hasAiReady()) {
      showHitToast(context, '请先配置 API Key 以解锁 AI 原文精准总结', level: BannerLevel.warning);
      pushHitPage<void>(context, const MarketSettingsPage());
      return;
    }
    setState(() => _searchingAiAnswer = true);
    _setStatus('正在由 ${config.model} 研读官方正文并生成带引用结论...');
    try {
      final enriched = await MarketIntelService.answerOfficialQueryWithAi(current, config);
      if (!mounted) return;
      setState(() => _searchResult = enriched);
      _setStatus('已完成官方原文 AI 精准检索（基于 ${enriched.citations.length} 篇官网原文）');
    } catch (e) {
      _setStatus(e is MarketServiceError ? e.message : 'AI 原文总结失败（下方仍保留纯官方检索结果）', true);
    } finally {
      if (mounted) setState(() => _searchingAiAnswer = false);
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResult = null;
      _statusTip = '';
    });
  }

  // ==================== 就业查询 ====================

  List<String> _jobKeywords() {
    final q = _activeJobKeyword.trim();
    return q.isNotEmpty ? MarketIntelService.parseKeywordsInput(q) : [];
  }

  Future<void> _refreshJobs({bool silent = false}) async {
    if (_fetchingJobs) return;
    final store = AppStore.instance;
    final config = store.marketConfig;
    final kws = _jobKeywords();
    setState(() => _fetchingJobs = true);
    if (!silent) {
      _setStatus(kws.isNotEmpty
          ? '正在哈工大就业网查询「${kws.join(' / ')}」...'
          : '正在直连哈工大就业网（job.hit.edu.cn）...');
    }
    try {
      final report = await PublicFeedFetcher.fetchHitGraduateJobs(kws, config.jobMasterOnly);
      if (report.items.isEmpty) {
        _setStatus('暂未拉取到哈工大就业网数据，请检查网络后重试', true);
        return;
      }
      final favIds = store.jobItems.where((j) => j.favorite).map((j) => j.id).toSet();
      for (final item in report.items) {
        if (favIds.contains(item.id)) item.favorite = true;
      }
      final meta = MarketFeedMeta()
        ..updatedAt = DateTime.now().millisecondsSinceEpoch
        ..totalFetched = report.items.length
        ..sourceLabel = '哈工大就业网 + 今日哈工大'
        ..digestSummary = store.jobMeta.digestSummary;
      await store.saveJobItems(report.items);
      await store.saveJobMeta(meta);
      _setStatus('已更新 ${report.items.length} 条哈工大官方就业信息'
          '${kws.isNotEmpty ? '（关键词：${kws.join(' / ')}）' : ''}');
      if (!silent && mounted) showHitToast(context, '就业信息已更新', level: BannerLevel.success);
    } catch (e) {
      _setStatus(e.toString(), true);
    } finally {
      if (mounted) setState(() => _fetchingJobs = false);
    }
  }

  Future<void> _runJobQuery() async {
    _activeJobKeyword = _jobController.text.trim();
    await _refreshJobs();
  }

  Future<void> _clearJobQuery() async {
    _jobController.clear();
    _activeJobKeyword = '';
    await _refreshJobs();
  }

  Future<void> _toggleJobMasterOnly() async {
    final store = AppStore.instance;
    final config = store.marketConfig;
    config.jobMasterOnly = !config.jobMasterOnly;
    await store.saveMarketConfig(config);
    await _refreshJobs();
  }

  Future<void> _summarizeJobs() async {
    if (_summarizingJobs) return;
    final store = AppStore.instance;
    final config = store.marketConfig;
    if (!config.hasAiReady()) {
      showHitToast(context, '请先配置 API Key 以解锁 AI 就业简报', level: BannerLevel.warning);
      pushHitPage<void>(context, const MarketSettingsPage());
      return;
    }
    setState(() => _summarizingJobs = true);
    _setStatus('正在生成哈工大就业简报...');
    try {
      final digest = await MarketIntelService.summarizeJobsWithAi(_filteredJobs(store), _jobKeywords(), config);
      final meta = MarketFeedMeta()
        ..updatedAt = DateTime.now().millisecondsSinceEpoch
        ..sourceLabel = 'AI 就业简报 · ${config.model}'
        ..digestSummary = digest
        ..totalFetched = store.jobItems.length;
      await store.saveJobMeta(meta);
      _setStatus('就业简报已生成');
      if (mounted) showHitToast(context, 'AI 就业简报已更新', level: BannerLevel.success);
    } catch (e) {
      final msg = e is MarketServiceError ? e.message : '生成失败';
      _setStatus(msg, true);
      if (mounted) showHitToast(context, msg, level: BannerLevel.error);
    } finally {
      if (mounted) setState(() => _summarizingJobs = false);
    }
  }

  Future<void> _toggleNoticeFavorite(String id) async {
    final store = AppStore.instance;
    final next = store.marketItems.map((it) {
      if (it.id == id) it.favorite = !it.favorite;
      return it;
    }).toList();
    await store.saveMarketItems(next);
  }

  Future<void> _toggleJobFavorite(String id) async {
    final store = AppStore.instance;
    final next = store.jobItems.map((j) {
      if (j.id == id) j.favorite = !j.favorite;
      return j;
    }).toList();
    await store.saveJobItems(next);
  }

  int _routineCount(List<MarketIntelItem> items) => items.where((it) => it.isRoutine).length;

  List<MarketIntelItem> _filteredNotices(AppStore store) {
    final config = store.marketConfig;
    final hideRoutine = config.hideRoutineNotices && !_showRoutineOverride;
    final out = <MarketIntelItem>[];
    for (final it in store.marketItems) {
      if (_noticeCategoryFilter == 'fav') {
        if (!it.favorite) continue;
      } else {
        if (hideRoutine && it.isRoutine) continue;
        if (_noticeCategoryFilter != 'all' && it.category != _noticeCategoryFilter) continue;
      }
      if (_noticeSourceFilter == 'group_grad' && it.sourceGroup != 'grad') continue;
      if (_noticeSourceFilter == 'group_college' && it.sourceGroup != 'college') continue;
      if (_noticeSourceFilter == 'group_office' && it.sourceGroup != 'office') continue;
      if (_noticeSourceFilter != 'all' &&
          !_noticeSourceFilter.startsWith('group_') &&
          it.sourceId != _noticeSourceFilter) {
        continue;
      }
      out.add(it);
    }
    return out;
  }

  List<PublicSourceDef> _enabledCollegeAndOfficePills(AppStore store) {
    final out = <PublicSourceDef>[];
    for (final id in store.marketConfig.enabledSourceIds) {
      final def = findPublicSourceById(id);
      if (def != null && (def.group == 'college' || def.group == 'office')) out.add(def);
    }
    return out;
  }

  List<HitJobItem> _filteredJobs(AppStore store) {
    final kws = _jobKeywords();
    final out = <HitJobItem>[];
    for (final j in store.jobItems) {
      if (_jobKindFilter == 'fav' && !j.favorite) continue;
      if (_jobKindFilter != 'all' && _jobKindFilter != 'fav' && j.kind != _jobKindFilter) continue;
      if (kws.isNotEmpty && j.matchedMajors.isEmpty) {
        final hay = '${j.title} ${j.company} ${j.industry} ${j.location} ${j.summary}'.toLowerCase();
        var hit = false;
        for (final k in kws) {
          if (hay.contains(k.toLowerCase())) {
            hit = true;
            break;
          }
        }
        if (!hit) continue;
      }
      out.add(j);
    }
    return out;
  }

  String _formatUpdatedTime(int ts) {
    if (ts <= 0) return '尚未同步';
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  void _switchChannel(int ch) {
    setState(() {
      _activeChannel = ch;
      _statusTip = '';
    });
    final store = AppStore.instance;
    if (ch == 1 && store.jobItems.isEmpty && !_autoFetchedJobs) {
      _autoFetchedJobs = true;
      _refreshJobs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final config = store.marketConfig;
        final notices = store.marketItems;
        final jobs = store.jobItems;
        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '校内',
            actions: [
              IconButton(
                tooltip: '哈工大公开人员检索 + AI',
                onPressed: () => pushHitPage<void>(context, const PeopleSearchPage()),
                icon: const GlyphIcon(AppGlyphs.connections),
              ),
              IconButton(
                tooltip: '官网筛选与 AI 设置',
                onPressed: () => pushHitPage<void>(context, const MarketSettingsPage()),
                icon: const GlyphIcon(AppGlyphs.filter),
              ),
              IconButton(
                tooltip: '刷新',
                onPressed: () {
                  if (_activeChannel == 0) {
                    _refreshNotices();
                  } else {
                    _refreshJobs();
                  }
                },
                icon: const GlyphIcon(AppGlyphs.refresh),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
            children: [
              Text(
                '工大校内 · 官方直连',
                style: AppTextStyle.title2
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(
                '已选 ${config.enabledSourceIds.length}/${builtinPublicSources.length} 官网 · '
                '${config.hasAiReady() ? 'AI 原文精读已就绪 (${config.model})' : '纯官方模式（无需 API Key）'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),

              // 官方检索栏
              Row(
                children: [
                  Expanded(
                    child: HitTextField(
                      controller: _searchController,
                      hintText: '搜全校官网：正心楼封楼 / 博士答辩 / 校招宣讲...',
                      onChanged: (v) {
                        if (v.trim().isEmpty && _searchResult != null) {
                          setState(() => _searchResult = null);
                        }
                      },
                      onSubmitted: (_) => _runOfficialSearch(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _searchingOfficial ? null : () => _runOfficialSearch(),
                    child: Text(_searchingOfficial
                        ? '检索中'
                        : (config.hasAiReady() && config.enableAiSearch ? 'AI 查原文' : '官方检索')),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final preset in quickSearchPresets) ...[
                      GestureDetector(
                        onTap: () => _runOfficialSearch(preset),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: ShapeDecoration(
                            color: _searchController.text == preset
                                ? colorScheme.primary
                                : SurfaceLevel.block.colorOf(colorScheme),
                            shape: AppShape.all(999),
                          ),
                          child: Text(
                            preset,
                            style: AppTextStyle.caption1.of(context).copyWith(
                                  color: _searchController.text == preset
                                      ? colorScheme.onPrimary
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

              if (_searchResult == null)
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: ShapeDecoration(
                    color: SurfaceLevel.block.colorOf(colorScheme),
                    shape: AppShape.all(13),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ChannelTab(
                          label: '校内官方通知',
                          count: notices.length,
                          active: _activeChannel == 0,
                          onTap: () => _switchChannel(0),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _ChannelTab(
                          label: '就业查询',
                          count: jobs.length,
                          active: _activeChannel == 1,
                          onTap: () => _switchChannel(1),
                        ),
                      ),
                    ],
                  ),
                ),

              if (_statusTip.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: ShapeDecoration(
                    color: (_statusIsError ? colorScheme.error : colorScheme.primary).withValues(alpha: 0.10),
                    shape: AppShape.all(12),
                  ),
                  child: Text(
                    _statusTip,
                    style: AppTextStyle.caption1.of(context).copyWith(
                          color: _statusIsError ? colorScheme.error : colorScheme.primary,
                          height: 1.4,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 10),

              if (_searchResult != null)
                _buildSearchResult(context, _searchResult!)
              else if (_activeChannel == 0)
                _buildNoticeColumn(context, store)
              else
                _buildJobsColumn(context, store),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchResult(BuildContext context, OfficialSearchResult res) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final aiReady = store.marketConfig.hasAiReady();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '全校官方检索：「${res.query}」',
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    res.statusNote,
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _clearSearch,
              child: const Text('返回列表'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (res.usedAi && res.aiAnswer.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.10),
              shape: AppShape.all(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'AI 官方原文精准结论',
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.primary),
                    ),
                    const Spacer(),
                    HitTag(label: store.marketConfig.model, color: colorScheme.primary),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  res.aiAnswer,
                  style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurface, height: 1.6),
                ),
                if (res.keyPoints.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final pt in res.keyPoints)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• $pt',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                      ),
                    ),
                ],
                const SizedBox(height: 6),
                Text(
                  '以上结论严格基于下方抓取的哈工大官网原文提炼，可点击任意引用核对原公告。',
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          )
        else if (res.citations.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: ShapeDecoration(
              color: SurfaceLevel.card.colorOf(colorScheme),
              shape: AppShape.all(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _searchingAiAnswer
                        ? '正在研读官方正文生成精准回答...'
                        : (aiReady
                            ? '已抓取前 ${res.citations.length} 篇官方正文，可一键用 AI 综合归纳'
                            : '当前为纯官方检索结果（已直接提取原文关键段落）'),
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: 8),
                if (aiReady)
                  FilledButton(
                    onPressed: _searchingAiAnswer ? null : () => _enhanceSearchAi(res),
                    child: Text(_searchingAiAnswer ? '归纳中' : 'AI 归纳正文'),
                  )
                else
                  GestureDetector(
                    onTap: () => pushHitPage<void>(context, const MarketSettingsPage()),
                    child: Text(
                      '配置 AI ›',
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.primary),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (res.citations.isNotEmpty) ...[
          Text(
            '命中的哈工大官方原文（点击阅读完整正文）',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          for (final cit in res.citations) ...[
            _CitationCard(
              citation: cit,
              onTap: () {
                if (cit.itemType == 'job') {
                  final jobMatches = res.matchedJobs.where((j) => j.url == cit.url).toList();
                  showArticleDetail(
                    context,
                    title: cit.title,
                    sourceName: cit.sourceName,
                    publishedAt: cit.publishedAt,
                    url: cit.url,
                    fallbackSummary: jobMatches.isNotEmpty ? jobMatches.first.summary : cit.snippet,
                    isJob: true,
                  );
                } else {
                  showArticleDetail(
                    context,
                    title: cit.title,
                    sourceName: cit.sourceName,
                    publishedAt: cit.publishedAt,
                    url: cit.url,
                    fallbackSummary: cit.fullText.isNotEmpty ? cit.fullText : cit.snippet,
                  );
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ] else
          HitCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  '未在哈工大官网查到与「${res.query}」直接匹配的记录',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  '建议缩短关键词（例如用“正心楼”或“封楼”或“答辩”），或在右上角“官网筛选”中勾选你的所在学院后刷新。',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                ),
              ],
            ),
          ),
        if (res.matchedJobs.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            '同步命中的哈工大就业信息（${res.matchedJobs.length}）',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          for (final job in res.matchedJobs.take(5)) ...[
            _JobCard(
              job: job,
              onTap: () => showArticleDetail(
                context,
                title: job.title,
                sourceName: job.sourceName,
                publishedAt: job.eventDate.isNotEmpty ? job.eventDate : job.publishDate,
                url: job.url,
                fallbackSummary: job.summary,
                isJob: true,
              ),
              onFavorite: () => _toggleJobFavorite(job.id),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  Widget _buildNoticeColumn(BuildContext context, AppStore store) {
    final colorScheme = context.colorScheme;
    final config = store.marketConfig;
    final items = _filteredNotices(store);
    final routineCount = _routineCount(store.marketItems);
    final sourcePills = _enabledCollegeAndOfficePills(store);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 分类筛选
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: '全部',
                active: _noticeCategoryFilter == 'all',
                onTap: () => setState(() => _noticeCategoryFilter = 'all'),
              ),
              for (final code in campusFilterCodes) ...[
                const SizedBox(width: 6),
                Builder(builder: (context) {
                  final dark = isDarkContext(context);
                  final meta = getMarketCategoryMeta(code);
                  return _FilterChip(
                    label: meta.label,
                    active: _noticeCategoryFilter == code,
                    color: _hexColor(meta.fillHex(dark)),
                    softBg: _hexColor(meta.softBgHex(dark)),
                    accentText: _hexColor(meta.accentHex(dark)),
                    onTap: () => setState(() => _noticeCategoryFilter = code),
                  );
                }),
              ],
              const SizedBox(width: 6),
              _FilterChip(
                label: '⭐ 收藏',
                active: _noticeCategoryFilter == 'fav',
                onTap: () => setState(() => _noticeCategoryFilter = 'fav'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // 来源筛选
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: '全部来源',
                active: _noticeSourceFilter == 'all',
                small: true,
                onTap: () => setState(() => _noticeSourceFilter = 'all'),
              ),
              const SizedBox(width: 6),
              _FilterChip(
                label: '研院',
                active: _noticeSourceFilter == 'group_grad',
                small: true,
                onTap: () => setState(() => _noticeSourceFilter = 'group_grad'),
              ),
              const SizedBox(width: 6),
              _FilterChip(
                label: '学院',
                active: _noticeSourceFilter == 'group_college',
                small: true,
                onTap: () => setState(() => _noticeSourceFilter = 'group_college'),
              ),
              const SizedBox(width: 6),
              _FilterChip(
                label: '部处',
                active: _noticeSourceFilter == 'group_office',
                small: true,
                onTap: () => setState(() => _noticeSourceFilter = 'group_office'),
              ),
              for (final def in sourcePills) ...[
                const SizedBox(width: 6),
                _FilterChip(
                  label: def.name,
                  active: _noticeSourceFilter == def.id,
                  small: true,
                  isSourceChip: true,
                  onTap: () => setState(() => _noticeSourceFilter = def.id),
                ),
              ],
              const SizedBox(width: 6),
              _FilterChip(
                label: '+ 勾选学院/官网',
                active: false,
                small: true,
                onTap: () => pushHitPage<void>(context, const MarketSettingsPage()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '更新 ${_formatUpdatedTime(store.marketMeta.updatedAt)} · 显示 ${items.length} 条',
              style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const Spacer(),
            if (routineCount > 0)
              GestureDetector(
                onTap: () => setState(() => _showRoutineOverride = !_showRoutineOverride),
                child: Text(
                  _showRoutineOverride ? '折叠例行 $routineCount 条' : '已折叠例行 $routineCount 条·展开',
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _fetchingNotices ? null : () => _refreshNotices(),
                child: Text(_fetchingNotices ? '正在同步官网…' : '刷新官方通知'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: _summarizingNotices ? null : _summarizeNotices,
                child: Text(_summarizingNotices
                    ? 'AI 精编中…'
                    : (config.hasAiReady() ? 'AI 硕博要事简报' : '配置 AI 精编')),
              ),
            ),
          ],
        ),
        if (store.marketMeta.digestSummary.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.09),
              shape: AppShape.all(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '硕博要事简报（基于官网正文）',
                      style: AppTextStyle.footnote
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.primary),
                    ),
                    const Spacer(),
                    Text(
                      store.marketMeta.sourceLabel,
                      style: AppTextStyle.caption2
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  store.marketMeta.digestSummary,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurface, height: 1.55),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (items.isEmpty)
          HitCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                GlyphIcon(AppGlyphs.info, size: 30, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
                const SizedBox(height: 8),
                Text(
                  store.marketItems.isEmpty
                      ? '暂未同步到官方通知，点击上方“刷新官方通知”直连哈工大官网'
                      : '当前筛选条件下暂无通知，可切换“全部”分类或前往“官网筛选”勾选你所在的学院官网。',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                ),
              ],
            ),
          )
        else
          for (final item in items) ...[
            _NoticeCard(
              item: item,
              watchHits: MarketIntelService.matchWatchKeywords(item, config.watchKeywords),
              onTap: () => showArticleDetail(
                context,
                title: item.title,
                sourceName: item.sourceName,
                publishedAt: item.publishedAt,
                url: item.sourceUrl,
                fallbackSummary: item.summary,
              ),
              onFavorite: () => _toggleNoticeFavorite(item.id),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildJobsColumn(BuildContext context, AppStore store) {
    final colorScheme = context.colorScheme;
    final config = store.marketConfig;
    final jobs = _filteredJobs(store);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '哈工大就业查询（job.hit.edu.cn）',
          style: AppTextStyle.subheadline
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.onSurface),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: HitTextField(
                controller: _jobController,
                hintText: '单位 / 岗位 / 地点关键词，如：航天 力学',
                onSubmitted: (_) => _runJobQuery(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _fetchingJobs ? null : _runJobQuery,
              child: const Text('查询'),
            ),
            if (_activeJobKeyword.isNotEmpty) ...[
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _clearJobQuery,
                child: const Text('清空'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: '全部',
                      active: _jobKindFilter == 'all',
                      onTap: () => setState(() => _jobKindFilter = 'all'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: '招聘',
                      active: _jobKindFilter == 'recruit',
                      onTap: () => setState(() => _jobKindFilter = 'recruit'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: '宣讲',
                      active: _jobKindFilter == 'talk',
                      onTap: () => setState(() => _jobKindFilter = 'talk'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: '公告',
                      active: _jobKindFilter == 'notice',
                      onTap: () => setState(() => _jobKindFilter = 'notice'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: '⭐ 收藏',
                      active: _jobKindFilter == 'fav',
                      onTap: () => setState(() => _jobKindFilter = 'fav'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _toggleJobMasterOnly,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '硕博优先',
                    style: AppTextStyle.caption1
                        .of(context, emphasized: config.jobMasterOnly)
                        .copyWith(
                          color: config.jobMasterOnly ? colorScheme.primary : colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(width: 4),
                  Switch(value: config.jobMasterOnly, onChanged: (_) => _toggleJobMasterOnly()),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              '更新 ${_formatUpdatedTime(store.jobMeta.updatedAt)} · 显示 ${jobs.length} 条',
              style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const Spacer(),
            if (_activeJobKeyword.isNotEmpty)
              HitTag(label: '关键词：$_activeJobKeyword', color: colorScheme.primary),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _fetchingJobs ? null : () => _refreshJobs(),
                child: Text(_fetchingJobs ? '正在查询就业网…' : '刷新就业信息'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: _summarizingJobs ? null : _summarizeJobs,
                child: Text(_summarizingJobs
                    ? '生成中…'
                    : (config.hasAiReady() ? 'AI 就业简报' : '配置 AI 简报')),
              ),
            ),
          ],
        ),
        if (store.jobMeta.digestSummary.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.09),
              shape: AppShape.all(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI 就业简报${_activeJobKeyword.isNotEmpty ? '（$_activeJobKeyword）' : ''}',
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.primary),
                ),
                const SizedBox(height: 6),
                Text(
                  store.jobMeta.digestSummary,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurface, height: 1.55),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (jobs.isEmpty)
          HitCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                GlyphIcon(AppGlyphs.info, size: 30, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
                const SizedBox(height: 8),
                Text(
                  store.jobItems.isEmpty
                      ? '可点击右上角“刷新”或输入关键词查询全校最新招聘与专场宣讲。'
                      : '当前筛选条件下暂无就业信息，可清空关键词或切换类型。',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                ),
              ],
            ),
          )
        else
          for (final job in jobs) ...[
            _JobCard(
              job: job,
              onTap: () => showArticleDetail(
                context,
                title: job.title,
                sourceName: job.sourceName,
                publishedAt: job.eventDate.isNotEmpty ? job.eventDate : job.publishDate,
                url: job.url,
                fallbackSummary: job.summary,
                isJob: true,
              ),
              onFavorite: () => _toggleJobFavorite(job.id),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// ==================== 辅助组件 ====================

Color _hexColor(String hex) {
  final clean = hex.replaceAll('#', '');
  final value = int.tryParse(clean, radix: 16);
  if (value == null) return const Color(0xFF2563EB);
  return Color(clean.length <= 6 ? (0xFF000000 | value) : value);
}

class _ChannelTab extends StatelessWidget {
  const _ChannelTab({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = isDarkContext(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: active
            ? ShapeDecoration(
                color: dark ? const Color(0xFF2A374C) : SurfaceLevel.card.colorOf(colorScheme),
                shape: AppShape.all(10),
                shadows: dark
                    ? null
                    : const [BoxShadow(color: Color(0x140F172A), blurRadius: 6, offset: Offset(0, 2))],
              )
            : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: AppTextStyle.footnote
                  .of(context, emphasized: active)
                  .copyWith(color: active ? colorScheme.onSurface : colorScheme.onSurfaceVariant),
            ),
            if (count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: ShapeDecoration(
                  color: active
                      ? hitPrimaryFill(context).withValues(alpha: 0.16)
                      : colorScheme.outlineVariant.withValues(alpha: 0.25),
                  shape: AppShape.all(999),
                ),
                child: Text(
                  '$count',
                  style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(
                        color: active ? hitPrimaryText(context) : colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.color,
    this.softBg,
    this.accentText,
    this.small = false,
    this.isSourceChip = false,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? color;
  final Color? softBg;
  final Color? accentText;
  final bool small;
  final bool isSourceChip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = isDarkContext(context);
    final fillTone = color ?? hitPrimaryFill(context);
    final Color bg;
    final Color fg;
    BorderSide side = BorderSide.none;

    if (small || isSourceChip) {
      if (active) {
        bg = dark ? const Color(0xFF2B3A52) : const Color(0xFF1E293B);
        fg = const Color(0xFFFFFFFF);
        if (dark) side = const BorderSide(color: Color(0xFF60A5FA), width: 1);
      } else {
        bg = SurfaceLevel.card.colorOf(colorScheme);
        fg = colorScheme.onSurfaceVariant;
        side = BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.45), width: 0.8);
      }
    } else if (active) {
      bg = fillTone;
      fg = const Color(0xFFFFFFFF);
    } else if (softBg != null && accentText != null) {
      bg = softBg!;
      fg = accentText!;
    } else {
      bg = SurfaceLevel.block.colorOf(colorScheme);
      fg = colorScheme.onSurfaceVariant;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 10 : 11, vertical: small ? 5 : 6),
        decoration: ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999), side: side),
        ),
        child: Text(
          label,
          style: (small ? AppTextStyle.caption2 : AppTextStyle.caption1)
              .of(context, emphasized: active || (softBg != null))
              .copyWith(color: fg),
        ),
      ),
    );
  }
}

class _CitationCard extends StatelessWidget {
  const _CitationCard({required this.citation, required this.onTap});

  final OfficialSearchCitation citation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: ShapeDecoration(
                  color: citation.itemType == 'job' ? hitGreen : colorScheme.primary,
                  shape: AppShape.all(6),
                ),
                child: Text(
                  '[${citation.index}]',
                  style: AppTextStyle.caption2
                      .of(context, emphasized: true)
                      .copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  citation.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
              Text(
                citation.publishedAt.isNotEmpty ? citation.publishedAt : '官方',
                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            citation.title,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface, height: 1.35),
          ),
          if (citation.snippet.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              citation.snippet,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '阅读正文 / AI 划重点 ›',
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.primary),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.item,
    required this.watchHits,
    required this.onTap,
    required this.onFavorite,
  });

  final MarketIntelItem item;
  final List<String> watchHits;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = isDarkContext(context);
    final meta = getMarketCategoryMeta(item.category);
    final tone = _hexColor(meta.accentHex(dark));
    final isUrgent = item.category == 'urgent';
    return Container(
      decoration: isUrgent
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colorScheme.error.withValues(alpha: 0.7), width: 1),
            )
          : null,
      child: Card(
        onPressed: onTap,
        radius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
              HitTag(label: meta.label, color: tone),
              if (item.aiSummarized) ...[
                const SizedBox(width: 6),
                HitTag(label: 'AI 精编', color: colorScheme.primary),
              ],
              if (item.isRoutine) ...[
                const SizedBox(width: 6),
                HitTag(label: '例行', color: const Color(0xFF64748B)),
              ],
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
              Text(
                item.publishedAt,
                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onFavorite,
                child: GlyphIcon(
                  AppGlyphs.star,
                  size: 18,
                  color: item.favorite ? const Color(0xFFD97706) : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            style: AppTextStyle.subheadline.of(context, emphasized: !item.isRoutine).copyWith(
                  color: item.isRoutine ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
                  height: 1.4,
                ),
          ),
          if (item.summary.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              item.summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
            ),
          ],
          if (item.highlights.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final h in item.highlights.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: ShapeDecoration(
                      color: tone.withValues(alpha: 0.10),
                      shape: AppShape.all(8),
                    ),
                    child: Text(
                      h,
                      style: AppTextStyle.caption2.of(context).copyWith(color: tone),
                    ),
                  ),
              ],
            ),
          ],
          if (watchHits.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '命中关注：${watchHits.take(3).join(' · ')}',
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: hitAmber),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job, required this.onTap, required this.onFavorite});

  final HitJobItem job;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final kindLabel = job.kind == 'talk' ? '宣讲' : (job.kind == 'notice' ? '公告' : '招聘');
    final kindColor = job.kind == 'talk' ? hitTeal : (job.kind == 'notice' ? hitAmber : hitBlue);
    final date = job.eventDate.isNotEmpty ? job.eventDate : job.publishDate;
    return Card(
      onPressed: onTap,
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HitTag(label: kindLabel, color: kindColor),
              const SizedBox(width: 6),
              if (job.isDefense) ...[
                const HitTag(label: '国防重点', color: Color(0xFFB91C1C)),
                const SizedBox(width: 4),
              ],
              if (job.isCentralSoe) ...[
                const HitTag(label: '央企', color: Color(0xFFB45309)),
                const SizedBox(width: 4),
              ],
              if (job.isFortune500) ...[
                const HitTag(label: '世界500强', color: Color(0xFF7C3AED)),
                const SizedBox(width: 4),
              ],
              const Spacer(),
              Text(
                date,
                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onFavorite,
                child: GlyphIcon(
                  AppGlyphs.star,
                  size: 18,
                  color: job.favorite ? const Color(0xFFD97706) : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            job.title,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface, height: 1.4),
          ),
          if (job.summary.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              job.summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
            ),
          ],
          if (job.matchedMajors.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '匹配 · ${job.matchedMajors.join(' / ')}',
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: hitGreen),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${job.sourceName}${job.eventTime.isNotEmpty && job.eventDate.isNotEmpty ? ' · ${job.eventTime}' : ''}',
            style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
