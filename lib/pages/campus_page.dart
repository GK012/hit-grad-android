import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../icons/app_glyphs.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CampusPage extends StatefulWidget {
  const CampusPage({super.key});

  @override
  State<CampusPage> createState() => _CampusPageState();
}

class _CampusPageState extends State<CampusPage> {
  final _controller = TextEditingController();
  String _query = '';
  int _tab = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glass = SettingsScope.of(context).liquidGlass;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final keyword = _query.trim().toLowerCase();

    final entries = campusEntries.where((e) {
      if (keyword.isEmpty) return true;
      return e.title.toLowerCase().contains(keyword) ||
          e.subtitle.toLowerCase().contains(keyword) ||
          e.category.toLowerCase().contains(keyword) ||
          e.detail.toLowerCase().contains(keyword);
    }).toList();
    final news = campusNews.where((n) {
      if (keyword.isEmpty) return true;
      return n.title.toLowerCase().contains(keyword) ||
          n.body.toLowerCase().contains(keyword) ||
          n.source.toLowerCase().contains(keyword);
    }).toList();

    final search = SearchField(
      controller: _controller,
      hintText: '搜索服务、教室、校园资讯',
      height: 46,
      fill: glass ? const Color(0x00000000) : colorScheme.surfaceContainerHighest,
      onChanged: (value) => setState(() => _query = value),
    );

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '校内',
        actions: [
          IconButton(
            tooltip: '二维码',
            onPressed: () {
              BannerHost.maybeOf(
                context,
              )?.show('校园码功能开发中', level: BannerLevel.info);
            },
            icon: const GlyphIcon(AppGlyphs.qrCode),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
        children: [
          // 玻璃搜索框
          if (glass)
            LiquidGlass(
              style: LiquidGlassStyle.pill(colorScheme),
              borderRadius: AppRadius.full,
              child: search,
            )
          else
            search,
          const SizedBox(height: 14),

          Center(
            child: SegmentedControl<int>(
              segments: const [(0, '校园服务'), (1, '校园资讯')],
              value: _tab,
              onChanged: (value) => setState(() => _tab = value),
            ),
          ),
          const SizedBox(height: 14),

          if (_tab == 0) ...[
            Row(
              children: [
                GlassPill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlyphIcon(
                        AppGlyphs.locate,
                        size: 15,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '哈工大本部 · 今日可用',
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '${entries.length} 项服务',
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              const _EmptyResult()
            else
              GridView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.38,
                ),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return _ServiceCard(
                    entry: entry,
                    onTap: () => _showEntryDetail(context, entry),
                  );
                },
              ),
          ] else ...[
            Row(
              children: [
                Text(
                  '校园动态',
                  style: AppTextStyle.title3
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const Spacer(),
                HitTag(label: '${news.length} 条', color: colorScheme.primary),
              ],
            ),
            const SizedBox(height: 10),
            if (news.isEmpty)
              const _EmptyResult()
            else
              for (final item in news) ...[
                _NewsCard(
                  news: item,
                  onTap: () => _showNewsDetail(context, item),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ],
      ),
    );
  }
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Column(
        children: [
          GlyphIcon(
            AppGlyphs.search,
            size: 38,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            '没有找到相关内容',
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            '换个关键词再试试',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

Color _toneOfCategory(String category) {
  switch (category) {
    case '教室':
      return hitBlue;
    case '校历':
      return hitIndigo;
    case '地图':
      return hitTeal;
    case '出行':
      return hitCyan;
    case '学习':
      return hitGreen;
    case '运动':
      return hitAmber;
    case '天气':
      return hitCyan;
    default:
      return hitViolet;
  }
}

Glyph _iconOfCategory(String category) {
  switch (category) {
    case '教室':
      return AppGlyphs.requests;
    case '校历':
      return AppGlyphs.clock;
    case '地图':
      return AppGlyphs.locate;
    case '出行':
      return AppGlyphs.connections;
    case '学习':
      return AppGlyphs.resources;
    case '运动':
      return AppGlyphs.bolt;
    case '天气':
      return AppGlyphs.sun;
    default:
      return AppGlyphs.settings;
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.entry, required this.onTap});

  final CampusEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tone = _toneOfCategory(entry.category);
    return Card(
      onPressed: onTap,
      radius: 24,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: tone.withValues(alpha: 0.15),
                  shape: AppShape.all(13),
                ),
                child: SizedBox.square(
                  dimension: 36,
                  child: Center(
                    child: GlyphIcon(
                      _iconOfCategory(entry.category),
                      size: 20,
                      color: tone,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              HitTag(label: entry.category, color: tone),
            ],
          ),
          const Spacer(),
          Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.headline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 3),
          Text(
            entry.subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant, height: 1.3),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.news, required this.onTap});

  final CampusNews news;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HitTag(label: news.source, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                news.date,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const Spacer(),
              const GlyphIcon(AppGlyphs.chevronForward, size: 16),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            news.title,
            style: AppTextStyle.headline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface, height: 1.35),
          ),
          const SizedBox(height: 6),
          Text(
            news.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}

Future<void> _showEntryDetail(BuildContext context, CampusEntry entry) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colorScheme = sheetContext.colorScheme;
      final tone = _toneOfCategory(entry.category);
      return SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            const _SheetGrabber(),
            const SizedBox(height: 18),
            Row(
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: tone.withValues(alpha: 0.16),
                    shape: AppShape.all(18),
                  ),
                  child: SizedBox.square(
                    dimension: 56,
                    child: Center(
                      child: GlyphIcon(
                        _iconOfCategory(entry.category),
                        size: 28,
                        color: tone,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: AppTextStyle.title2
                            .of(sheetContext, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.subtitle,
                        style: AppTextStyle.subheadline
                            .of(sheetContext)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Surface(
              color: SurfaceLevel.card.colorOf(colorScheme),
              shape: AppShape.all(20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  entry.detail,
                  style: AppTextStyle.body
                      .of(sheetContext)
                      .copyWith(color: colorScheme.onSurface, height: 1.6),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).maybePop();
                      BannerHost.maybeOf(context)?.show(
                        '已收藏「${entry.title}」',
                        level: BannerLevel.success,
                      );
                    },
                    icon: const GlyphIcon(AppGlyphs.star, size: 18),
                    label: const Text('收藏'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(sheetContext).maybePop(),
                    icon: const GlyphIcon(AppGlyphs.check, size: 18),
                    label: const Text('知道了'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _showNewsDetail(BuildContext context, CampusNews news) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colorScheme = sheetContext.colorScheme;
      return SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            const _SheetGrabber(),
            const SizedBox(height: 18),
            Row(
              children: [
                HitTag(label: news.source, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  news.date,
                  style: AppTextStyle.footnote
                      .of(sheetContext)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              news.title,
              style: AppTextStyle.title2
                  .of(sheetContext, emphasized: true)
                  .copyWith(color: colorScheme.onSurface, height: 1.35),
            ),
            const SizedBox(height: 14),
            Text(
              news.body,
              style: AppTextStyle.body
                  .of(sheetContext)
                  .copyWith(color: colorScheme.onSurface, height: 1.7),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: () => Navigator.of(sheetContext).maybePop(),
              icon: const GlyphIcon(AppGlyphs.check, size: 18),
              label: const Text('已阅'),
            ),
          ],
        ),
      );
    },
  );
}

class _SheetGrabber extends StatelessWidget {
  const _SheetGrabber();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Center(
      child: Container(
        width: 36,
        height: 5,
        decoration: ShapeDecoration(
          color: colorScheme.onSurface.withValues(alpha: 0.18),
          shape: AppShape.all(999),
        ),
      ),
    );
  }
}
