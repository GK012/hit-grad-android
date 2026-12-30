import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../services/library_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class CampusLibraryPage extends StatefulWidget {
  const CampusLibraryPage({super.key});

  @override
  State<CampusLibraryPage> createState() => _CampusLibraryPageState();
}

class _CampusLibraryPageState extends State<CampusLibraryPage> {
  final _searchCtrl = TextEditingController();
  int _activeTab = 0; // 0=常用服务, 1=开放时间, 2=馆内公告
  bool _loading = false;
  int _generation = 0;
  List<LibraryLine> _hours = const [];
  List<LibraryLine> _notices = const [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _generation++;
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final gen = ++_generation;
    final demo = AppStore.instance.session?.demoMode == true;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        HitLibraryService.fetchBenbuHours(demoMode: demo),
        HitLibraryService.fetchBenbuNotices(demoMode: demo),
      ]);
      if (!mounted || gen != _generation) return;
      setState(() {
        _hours = results[0];
        _notices = results[1];
        _loading = false;
      });
    } catch (_) {
      if (mounted && gen == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _openSearch() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    HapticFeedback.selectionClick();
    openInAppBrowser(context, '馆藏检索 · $q', HitLibraryService.buildSearchUrl(q));
  }

  void _openNotice(LibraryLine line) {
    if (line.url.isEmpty) {
      showHitToast(context, '本地示例公告无外链，登录后可查看官网原文');
      return;
    }
    openInAppBrowser(context, line.title, line.url);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '本部图书馆',
        leading: hitBackButton(context),
        actions: [
          IconButton(
            tooltip: '刷新图书馆信息',
            onPressed: _loading ? null : _loadData,
            icon: const GlyphIcon(AppGlyphs.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          // 1. Opening Hours Summary Card
          HitCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '自习区开放时间 · 春秋学期',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                    ),
                    if (_activeTab != 1)
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _activeTab = 1);
                        },
                        child: Text(
                          '全部时段 ›',
                          style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_loading && _hours.isEmpty)
                  Text(
                    '正在从 lib.hit.edu.cn 读取最新开馆时间…',
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  )
                else if (_hours.isEmpty)
                  Text(
                    '暂未读取到开馆时间表，可点击下方查看官网原文',
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  )
                else
                  Column(
                    children: [
                      for (final h in _hours.take(2))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  h.title,
                                  style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurface),
                                ),
                              ),
                              Text(
                                h.detail,
                                style: AppTextStyle.footnote
                                    .of(context, emphasized: true)
                                    .copyWith(color: hitPrimaryText(context)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  '临时调整及寒暑假安排以馆方通知为准',
                  style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. 3-Tab Segmented Control
          Container(
            padding: const EdgeInsets.all(3),
            decoration: ShapeDecoration(
              color: SurfaceLevel.block.colorOf(cs),
              shape: AppShape.all(13),
            ),
            child: Row(
              children: [
                for (final seg in const [(0, '常用服务'), (1, '开放时间'), (2, '馆内公告')])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _activeTab = seg.$1);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: _activeTab == seg.$1
                            ? ShapeDecoration(
                                color: SurfaceLevel.card.colorOf(cs),
                                shape: AppShape.all(10),
                              )
                            : null,
                        child: Text(
                          seg.$2,
                          style: AppTextStyle.footnote
                              .of(context, emphasized: _activeTab == seg.$1)
                              .copyWith(
                                color: _activeTab == seg.$1 ? cs.onSurface : cs.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Tab Views
          if (_activeTab == 0) ...[
            HitCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'OPAC 馆藏图书检索',
                    style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: HitTextField(
                          controller: _searchCtrl,
                          hintText: '检索书名、作者或 ISBN',
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _openSearch(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _searchCtrl.text.trim().isEmpty ? null : _openSearch,
                        child: const Text('检索'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ShortcutTile(
                          title: '我的借阅',
                          subtitle: '续借与欠费',
                          onTap: () => openInAppBrowser(context, '我的图书馆', HitLibraryService.myLibraryUrl),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ShortcutTile(
                          title: '座位与空间',
                          subtitle: '研读间预约',
                          onTap: () => openInAppBrowser(context, '座位与空间预约', HitLibraryService.seatBookingUrl),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ShortcutTile(
                          title: '数据库导航',
                          subtitle: 'IEEE/CNKI',
                          onTap: () => openInAppBrowser(context, '学术数据库导航', HitLibraryService.databasesUrl),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '提示：座位与空间预约需连接校内网络或校园 VPN。',
                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SectionHeader(title: '入馆指南与资源'),
            HitCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < HitLibraryService.guideLinks.length; i++) ...[
                    PressSurface(
                      fill: const Color(0x00000000),
                      shape: AppShape.all(14),
                      onPressed: () => openInAppBrowser(
                        context,
                        HitLibraryService.guideLinks[i].title,
                        HitLibraryService.guideLinks[i].url,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  HitLibraryService.guideLinks[i].title,
                                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  HitLibraryService.guideLinks[i].subtitle,
                                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          GlyphIcon(AppGlyphs.chevronForward, size: 15, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                    if (i < HitLibraryService.guideLinks.length - 1) const HitDivider(indent: 14),
                  ],
                ],
              ),
            ),
          ] else if (_activeTab == 1) ...[
            if (_loading && _hours.isEmpty)
              const HitCard(padding: EdgeInsets.all(18), child: Text('正在加载图书馆开放时间…'))
            else if (_hours.isEmpty)
              HitCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      '暂未拉取到最新开放时间表',
                      style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => openInAppBrowser(context, '图书馆开放时间', HitLibraryService.hoursUrl),
                      child: const Text('打开图书馆官网查看'),
                    ),
                  ],
                ),
              )
            else ...[
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < _hours.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _hours[i].title,
                                style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurface),
                              ),
                            ),
                            Text(
                              _hours[i].detail,
                              style: AppTextStyle.footnote
                                  .of(context, emphasized: true)
                                  .copyWith(color: hitPrimaryText(context)),
                            ),
                          ],
                        ),
                      ),
                      if (i < _hours.length - 1) const HitDivider(indent: 14),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => openInAppBrowser(context, '图书馆完整服务时间', HitLibraryService.hoursUrl),
                  child: const Text('查看官网完整服务时间'),
                ),
              ),
            ],
          ] else ...[
            if (_loading && _notices.isEmpty)
              const HitCard(padding: EdgeInsets.all(18), child: Text('正在加载馆内公告…'))
            else if (_notices.isEmpty)
              HitCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      '暂未拉取到馆内公告',
                      style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => openInAppBrowser(context, '图书馆馆内公告', HitLibraryService.noticesUrl),
                      child: const Text('访问馆内公告官网'),
                    ),
                  ],
                ),
              )
            else ...[
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < _notices.length; i++) ...[
                      PressSurface(
                        fill: const Color(0x00000000),
                        shape: AppShape.all(14),
                        onPressed: () => _openNotice(_notices[i]),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _notices[i].title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.footnote
                                        .of(context, emphasized: true)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _notices[i].detail,
                                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            GlyphIcon(AppGlyphs.chevronForward, size: 15, color: cs.onSurfaceVariant),
                          ],
                        ),
                      ),
                      if (i < _notices.length - 1) const HitDivider(indent: 14),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => openInAppBrowser(context, '全部馆内公告', HitLibraryService.noticesUrl),
                  child: const Text('查看全部馆内公告'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return PressSurface(
      fill: SurfaceLevel.block.colorOf(cs),
      shape: AppShape.all(14),
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Text(
            title,
            style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
