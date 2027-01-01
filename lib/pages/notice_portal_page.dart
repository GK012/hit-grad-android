import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/notice_service.dart';
import '../widgets/common.dart';
import '../widgets/hit_segmented_control.dart';
import 'web_browser_page.dart';

class NoticePortalPage extends StatefulWidget {
  const NoticePortalPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<NoticePortalPage> createState() => _NoticePortalPageState();
}

class _NoticePortalPageState extends State<NoticePortalPage> {
  late int _activeSegment = widget.initialTab;
  int _noticeSource = 0;
  List<GradNoticeItem> _gradNotices = [];
  List<GradNoticeItem> _todayNotices = [];
  bool _loading = false;
  String _errorMsg = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNotices());
  }

  Future<void> _loadNotices() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMsg = '';
    });
    try {
      final results = await Future.wait([
        GradNoticeService.fetchGraduateSchoolNotices(),
        GradNoticeService.fetchTodayHitNotices(0),
      ]);
      if (!mounted) return;
      setState(() {
        _gradNotices = results[0];
        _todayNotices = results[1];
      });
    } catch (e) {
      if (mounted) setState(() => _errorMsg = '拉取通知失败，请检查网络：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final notices = _noticeSource == 0 ? _gradNotices : _todayNotices;

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '通知与研究生常用入口',
        leading: hitBackButton(context),
        actions: [
          if (_activeSegment == 0)
            IconButton(
              tooltip: '刷新通知',
              onPressed: _loadNotices,
              icon: const GlyphIcon(AppGlyphs.refresh),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          HitSegmentedControl<int>(
            value: _activeSegment,
            onChanged: (v) => setState(() => _activeSegment = v),
            segments: const [
              HitSegment(value: 0, label: '校内通知'),
              HitSegment(value: 1, label: '研究生常用入口'),
            ],
          ),
          const SizedBox(height: 12),
          if (_activeSegment == 0) ...[
            HitSegmentedControl<int>(
              value: _noticeSource,
              onChanged: (v) => setState(() => _noticeSource = v),
              segments: const [
                HitSegment(value: 0, label: '研究生院通知'),
                HitSegment(value: 1, label: '今日哈工大'),
              ],
            ),
            const SizedBox(height: 10),
            if (_errorMsg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _errorMsg,
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.error),
                ),
              ),
            if (_loading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  '正在获取官方通知…',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              )
            else if (notices.isEmpty)
              HitCard(
                padding: const EdgeInsets.all(20),
                child: Text(
                  '暂未拉取到通知列表，可直接前往“常用入口”打开官网查看',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                ),
              )
            else
              for (final n in notices) ...[
                Card(
                  onPressed: () => openInAppBrowser(context, n.title, n.url),
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          HitTag(label: n.source.isNotEmpty ? n.source : '官方通知', color: colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            n.date,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          const Spacer(),
                          GlyphIcon(AppGlyphs.chevronForward, size: 15, color: colorScheme.onSurfaceVariant),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        n.title,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ] else ...[
            for (final group in const ['研究生教务', '学术科研', '校内服务']) ...[
              SectionHeader(title: group),
              Builder(builder: (context) {
                final items = GradNoticeService.graduatePortals.where((p) => p.group == group).toList();
                return HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const HitDivider(indent: 14),
                        PressSurface(
                          fill: const Color(0x00000000),
                          shape: AppShape.all(16),
                          onPressed: () => openInAppBrowser(context, items[i].title, items[i].url),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      items[i].title,
                                      style: AppTextStyle.footnote
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      items[i].subtitle,
                                      style: AppTextStyle.caption1
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              GlyphIcon(AppGlyphs.chevronForward, size: 16, color: colorScheme.onSurfaceVariant),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }
}
