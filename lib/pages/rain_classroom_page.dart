import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/calendar_service.dart';
import '../services/campus_map.dart';
import '../services/eas_config.dart';
import '../services/rain_classroom_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class RainClassroomPage extends StatefulWidget {
  const RainClassroomPage({super.key});

  @override
  State<RainClassroomPage> createState() => _RainClassroomPageState();
}

class _RainClassroomPageState extends State<RainClassroomPage> {
  RainSyncReport? _report;
  bool _loading = false;
  String _errorMsg = '';
  bool _showWebLogin = false;
  int _webProgress = 0;
  String _filterKind = 'all';
  WebViewController? _webCtrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final cached = AppStore.instance.rainReport;
    if (cached != null && mounted) {
      setState(() => _report = cached);
    }
    final demo = AppStore.instance.session?.demoMode == true;
    if (demo) {
      await _sync();
      return;
    }
    final cookie = await NativeBridge.getCookies(RainClassroomService.origin);
    if (RainClassroomService.hasValidSessionCookie(cookie)) {
      await _sync(cookie);
    }
  }

  void _openLoginWeb() {
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(GradEasUrls.desktopUa)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _webProgress = p);
        },
        onPageFinished: (_) async {
          final ck = await NativeBridge.getCookies(RainClassroomService.origin);
          if (RainClassroomService.hasValidSessionCookie(ck) && mounted && _showWebLogin && !_loading) {
            await _sync(ck);
          }
        },
      ));
    final platform = ctrl.platform;
    if (platform is AndroidWebViewController) {
      platform.setUseWideViewPort(true);
      final ckPlatform = WebViewCookieManager().platform;
      if (ckPlatform is AndroidWebViewCookieManager) {
        ckPlatform.setAcceptThirdPartyCookies(platform, true);
      }
    }
    ctrl.loadRequest(Uri.parse(RainClassroomService.loginUrl));
    setState(() {
      _webCtrl = ctrl;
      _showWebLogin = true;
      _errorMsg = '';
    });
  }

  Future<void> _sync([String? explicitCookie]) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMsg = '';
    });
    try {
      final demo = AppStore.instance.session?.demoMode == true;
      final cookie = explicitCookie ??
          (demo ? '' : await NativeBridge.getCookies(RainClassroomService.origin));
      final rep = await RainClassroomService.fetchTasks(cookie, demoMode: demo);
      await AppStore.instance.saveRainReport(rep);
      if (!mounted) return;
      setState(() {
        _report = rep;
        _showWebLogin = false;
      });
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<RainHomeworkItem> get _visibleItems {
    final all = _report?.items ?? const <RainHomeworkItem>[];
    if (_filterKind == 'all') return all;
    return all.where((e) => e.kind == _filterKind).toList();
  }

  String _taskTitle(RainHomeworkItem it) => '[雨课堂] ${it.courseName} · ${it.title}';

  Future<void> _importSingle(RainHomeworkItem it) async {
    final store = AppStore.instance;
    final title = _taskTitle(it);
    if (store.tasks.any((t) => t.title == title)) {
      showHitToast(context, '该任务已在科研与学习待办中');
      return;
    }
    final task = GradTaskItem(
      title: title,
      category: it.kind == 'exam' ? '考试' : '作业',
      dueText: it.deadlineText,
      note: '来自长江雨课堂',
    );
    await store.saveTasks([task, ...store.tasks]);
    if (mounted) showHitToast(context, '已加入待办清单', level: BannerLevel.success);
  }

  Future<void> _importAll() async {
    final store = AppStore.instance;
    final existing = store.tasks.map((t) => t.title).toSet();
    final added = <GradTaskItem>[];
    for (final it in _visibleItems) {
      final title = _taskTitle(it);
      if (existing.contains(title)) continue;
      added.add(GradTaskItem(
        title: title,
        category: it.kind == 'exam' ? '考试' : '作业',
        dueText: it.deadlineText,
        note: '来自长江雨课堂',
      ));
      existing.add(title);
    }
    if (added.isEmpty) {
      showHitToast(context, '当前列表中的任务均已在待办中');
      return;
    }
    await store.saveTasks([...added, ...store.tasks]);
    if (mounted) {
      showHitToast(context, '已批量导入 ${added.length} 项待办', level: BannerLevel.success);
    }
  }

  Future<void> _addCalendar(RainHomeworkItem it) async {
    if (it.deadlineMs <= 0 || it.deadlineText.length < 10) {
      showHitToast(context, '该任务无明确截止日期', level: BannerLevel.warning);
      return;
    }
    final ymd = it.deadlineText.substring(0, 10);
    final res = await GradCalendarService.addSingleDeadlineEvent(
      title: '雨课堂截止：${it.courseName} - ${it.title}',
      dateYmd: ymd,
      description: '截止时间：${it.deadlineText}',
    );
    if (mounted) {
      showHitToast(
        context,
        res.message,
        level: res.success ? BannerLevel.success : BannerLevel.warning,
      );
    }
  }

  String _kindLabel(String kind) =>
      kind == 'exam' ? '考试' : (kind == 'quiz' ? '测验' : '作业');

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final bottomPad = MediaQuery.paddingOf(context).bottom + 36;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final importedSet = store.tasks.map((t) => t.title).toSet();
        final demo = store.session?.demoMode == true;
        final visible = _visibleItems;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: _showWebLogin ? '登录长江雨课堂' : '长江雨课堂作业',
            leading: IconButton(
              tooltip: '返回',
              onPressed: () {
                if (_showWebLogin) {
                  setState(() => _showWebLogin = false);
                } else {
                  Navigator.of(context).maybePop();
                }
              },
              icon: const GlyphIcon(AppGlyphs.chevronBack),
            ),
            actions: [
              if (_showWebLogin)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton(
                    onPressed: _loading ? null : () => _sync(),
                    child: const Text('完成并同步'),
                  ),
                )
              else
                IconButton(
                  tooltip: '刷新',
                  onPressed: _loading ? null : () => _sync(),
                  icon: const GlyphIcon(AppGlyphs.refresh),
                ),
            ],
          ),
          body: _showWebLogin && _webCtrl != null
              ? Column(
                  children: [
                    SizedBox(height: topInset),
                    if (_webProgress > 0 && _webProgress < 100)
                      LinearProgressIndicator(
                        value: _webProgress / 100,
                        minHeight: 2,
                        backgroundColor: colorScheme.outlineVariant.withValues(alpha: 0.3),
                      ),
                    Expanded(child: WebViewWidget(controller: _webCtrl!)),
                  ],
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, bottomPad),
                  children: [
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
                                      _report != null ? '已连接长江雨课堂' : '连接长江雨课堂',
                                      style: AppTextStyle.subheadline
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _report?.note ??
                                          '登录后自动抓取各门课程未交作业、测验与近期考试，凭证仅存本机',
                                      style: AppTextStyle.caption1
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              if (!demo) ...[
                                const SizedBox(width: 10),
                                FilledButton(
                                  onPressed: _openLoginWeb,
                                  child: Text(_report != null ? '重新登录' : '去登录'),
                                ),
                              ],
                            ],
                          ),
                          if (_errorMsg.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              _errorMsg,
                              style: AppTextStyle.caption1
                                  .of(context)
                                  .copyWith(color: colorScheme.error),
                            ),
                          ],
                          if ((_report?.items.length ?? 0) > 0) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _importAll,
                                child: const Text('全部导入待办清单'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (_report != null) ...[
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final item in const [
                            ('all', '全部'),
                            ('homework', '作业'),
                            ('quiz', '测验'),
                            ('exam', '考试'),
                          ])
                            GestureDetector(
                              onTap: () => setState(() => _filterKind = item.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: ShapeDecoration(
                                  color: _filterKind == item.$1
                                      ? hitPrimaryFill(context)
                                      : SurfaceLevel.block.colorOf(colorScheme),
                                  shape: AppShape.all(999),
                                ),
                                child: Text(
                                  item.$2,
                                  style: AppTextStyle.caption1
                                      .of(context, emphasized: _filterKind == item.$1)
                                      .copyWith(
                                        color: _filterKind == item.$1
                                            ? const Color(0xFFFFFFFF)
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_loading)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text(
                            '正在同步长江雨课堂任务…',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                      )
                    else if (_report != null && visible.isEmpty)
                      HitCard(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          '太棒了！当前筛选下没有未提交的雨课堂作业或测验。',
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      )
                    else
                      for (final it in visible) ...[
                        HitCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  HitTag(
                                    label: _kindLabel(it.kind),
                                    color: it.kind == 'exam'
                                        ? colorScheme.error
                                        : hitPrimaryText(context),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      it.courseName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyle.caption1
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ),
                                  if (importedSet.contains(_taskTitle(it)))
                                    const HitTag(label: '已入待办', color: hitGreen),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                it.title,
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '截止：${it.deadlineText}',
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: hitAmber),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  FilledButton(
                                    onPressed: () => _importSingle(it),
                                    child: const Text('加入待办'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => _addCalendar(it),
                                    child: const Text('写日历提醒'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => openInAppBrowser(
                                      context,
                                      it.courseName,
                                      it.url,
                                    ),
                                    child: const Text('打开网页'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
        );
      },
    );
  }
}
