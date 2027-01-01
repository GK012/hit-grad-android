import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/market_models.dart';
import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../pages/market_settings_page.dart';
import '../pages/web_browser_page.dart';
import '../services/feed_fetcher.dart';
import '../services/market_service.dart';
import '../services/storage.dart';
import 'common.dart';

Future<void> showArticleDetail(
  BuildContext context, {
  required String title,
  required String sourceName,
  required String publishedAt,
  required String url,
  required String fallbackSummary,
  bool isJob = false,
}) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _ArticleDetailSheet(
      title: title,
      sourceName: sourceName,
      publishedAt: publishedAt,
      url: url,
      fallbackSummary: fallbackSummary,
      isJob: isJob,
      hostContext: context,
    ),
  );
}

class _ArticleDetailSheet extends StatefulWidget {
  const _ArticleDetailSheet({
    required this.title,
    required this.sourceName,
    required this.publishedAt,
    required this.url,
    required this.fallbackSummary,
    required this.isJob,
    required this.hostContext,
  });

  final String title;
  final String sourceName;
  final String publishedAt;
  final String url;
  final String fallbackSummary;
  final bool isJob;
  final BuildContext hostContext;

  @override
  State<_ArticleDetailSheet> createState() => _ArticleDetailSheetState();
}

class _ArticleDetailSheetState extends State<_ArticleDetailSheet> {
  late String _plainText;
  late String _publishedAt;
  bool _loadingText = false;
  bool _aiLoading = false;
  ArticleDetailDigest? _digest;

  @override
  void initState() {
    super.initState();
    _plainText = widget.fallbackSummary;
    _publishedAt = widget.publishedAt;
    _loadText();
  }

  Future<void> _loadText() async {
    if (!widget.url.startsWith('http://') && !widget.url.startsWith('https://')) return;
    setState(() => _loadingText = true);
    try {
      final res = await PublicFeedFetcher.fetchArticleFullText(widget.url);
      if (!mounted) return;
      setState(() {
        if (res.plainText.length > 20) _plainText = res.plainText;
        if (_publishedAt.isEmpty && res.publishedAt.isNotEmpty) _publishedAt = res.publishedAt;
      });
    } finally {
      if (mounted) setState(() => _loadingText = false);
    }
  }

  Future<void> _runAi() async {
    if (_aiLoading) return;
    final config = AppStore.instance.marketConfig;
    if (!config.hasAiReady()) {
      Navigator.of(context).maybePop();
      if (widget.hostContext.mounted) {
        showHitToast(widget.hostContext, '配置 API Key 后即可一键 AI 划重点', level: BannerLevel.warning);
        pushHitPage<void>(widget.hostContext, const MarketSettingsPage());
      }
      return;
    }
    setState(() => _aiLoading = true);
    try {
      final d = await MarketIntelService.summarizeSingleArticleWithAi(
        title: widget.title,
        sourceName: widget.sourceName,
        publishedAt: _publishedAt,
        url: widget.url,
        plainText: _plainText,
        config: config,
      );
      if (!mounted) return;
      setState(() => _digest = d);
    } catch (e) {
      if (mounted) {
        showHitToast(context, e is MarketServiceError ? e.message : 'AI 划重点失败',
            level: BannerLevel.error);
      }
    } finally {
      if (mounted) setState(() => _aiLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final aiReady = store.marketConfig.hasAiReady();
        return SafeArea(
          top: false,
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Flexible(
                      child: HitTag(
                        label: widget.sourceName,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _publishedAt.isNotEmpty ? _publishedAt : '官方原文',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.title,
                  style: AppTextStyle.title2
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface, height: 1.35),
                ),
                const SizedBox(height: 12),
                // 一键记入硕博科研台账（对齐鸿蒙 v1.4.1）
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final hub = store.researchHub;
                          hub.talks.insert(
                            0,
                            AcademicTalkItem(
                              title: widget.title,
                              dateYmd: _publishedAt.length >= 10
                                  ? _publishedAt.substring(0, 10)
                                  : ResearchHubHelper.todayYmd(),
                              speaker: widget.sourceName,
                              location: _digest?.locationOrScope ?? '',
                              sourceUrl: widget.url,
                            ),
                          );
                          await store.saveResearchHub(hub);
                          if (mounted) showHitToast(context, '已记入「科研台账 · 学术报告」', level: BannerLevel.success);
                        },
                        child: const Text('记入学术报告'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final hub = store.researchHub;
                          final m = RegExp(r'\d{4}-\d{1,2}-\d{1,2}').firstMatch(_digest?.deadlineOrTime ?? '');
                          hub.milestones.add(CultivationMilestone(
                            title: widget.title,
                            stage: widget.sourceName,
                            status: 'doing',
                            targetDateYmd: m?.group(0) ?? '',
                            note: _digest?.aiSummary.isNotEmpty == true ? _digest!.aiSummary : widget.fallbackSummary,
                            linkedNoticeUrl: widget.url,
                          ));
                          await store.saveResearchHub(hub);
                          if (mounted) showHitToast(context, '已写入「科研台账 · 培养时间轴」', level: BannerLevel.success);
                        },
                        child: const Text('写入培养时间轴'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _aiLoading ? null : _runAi,
                        icon: const GlyphIcon(AppGlyphs.sparkle, size: 16),
                        label: Text(_aiLoading
                            ? '正在研读原文…'
                            : (aiReady ? 'AI 原文划重点' : '配置 AI 后划重点')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: widget.url.isNotEmpty
                          ? () {
                              Navigator.of(context).maybePop();
                              if (widget.hostContext.mounted) {
                                openInAppBrowser(widget.hostContext, widget.title, widget.url);
                              }
                            }
                          : null,
                      child: const Text('打开官网'),
                    ),
                  ],
                ),
                if (_digest != null && _digest!.aiSummary.isNotEmpty) ...[
                  const SizedBox(height: 14),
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
                              'AI 原文划重点',
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.primary),
                            ),
                            const Spacer(),
                            if (_digest!.aiGenerated)
                              HitTag(label: store.marketConfig.model, color: colorScheme.primary),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _digest!.aiSummary,
                          style: AppTextStyle.subheadline
                              .of(context)
                              .copyWith(color: colorScheme.onSurface, height: 1.6),
                        ),
                        if (_digest!.targetAudience.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('🎓 面向群体：${_digest!.targetAudience}',
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant)),
                        ],
                        if (_digest!.deadlineOrTime.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('⏰ 关键时间：${_digest!.deadlineOrTime}',
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant)),
                        ],
                        if (_digest!.locationOrScope.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('📍 地点/范围：${_digest!.locationOrScope}',
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant)),
                        ],
                        for (final pt in _digest!.keyPoints) ...[
                          const SizedBox(height: 4),
                          Text('• $pt',
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5)),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_loadingText)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        GlyphIcon(AppGlyphs.refresh, size: 16, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('正在读取官方原文…',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                Text(
                  _plainText,
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: colorScheme.onSurface, height: 1.7),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
