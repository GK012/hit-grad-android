import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../icons/app_glyphs.dart';
import '../services/card_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class CampusCardPage extends StatefulWidget {
  const CampusCardPage({super.key});

  @override
  State<CampusCardPage> createState() => _CampusCardPageState();
}

class _CampusCardPageState extends State<CampusCardPage> with WidgetsBindingObserver {
  String _phase = 'loading'; // 'loading' | 'portal' | 'ready' | 'failed'
  String _errorMsg = '';
  bool _showReadBtn = false;
  bool _openedDetail = false;
  bool _loadingSpending = false;
  String _spendingError = '';
  bool _pendingRechargeRefresh = false;

  CardSnapshot? _snapshot;
  int _selectedDay = 6;
  CardHistoryRange _historyRange = CardHistoryRange.month;
  int _historyYear = DateTime.now().year;
  int _historyMonth = DateTime.now().month;
  int _historyPage = 1;

  WebViewController? _webController;
  int _balanceGeneration = 0;
  int _spendingRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCard(clearCookies: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _balanceGeneration++;
    _spendingRevision++;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingRechargeRefresh) {
      _pendingRechargeRefresh = false;
      final demo = AppStore.instance.session?.demoMode == true;
      if (!demo && mounted) {
        showHitToast(context, '欢迎回来，正在自动刷新校园卡余额…');
        _initCard(clearCookies: false);
      }
    }
  }

  Future<void> _initCard({required bool clearCookies}) async {
    final store = AppStore.instance;
    final session = store.session;
    final demo = session?.demoMode == true;

    if (demo) {
      final snap = BenbuCardService.createDemoCardSnapshot();
      setState(() {
        _snapshot = snap;
        _phase = 'ready';
        _errorMsg = '';
        _spendingError = '';
        _loadingSpending = false;
      });
      return;
    }

    final cached = store.cardSnapshot;
    final sid = session?.studentId ?? '';
    if (cached != null && (sid.isEmpty || cached.studentId.isEmpty || cached.studentId == sid)) {
      _snapshot = cached;
    }

    _balanceGeneration++;
    _spendingRevision++;
    _openedDetail = false;
    _showReadBtn = false;
    _errorMsg = '';
    _spendingError = '';

    if (clearCookies) {
      await WebViewCookieManager().clearCookies();
    }

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            if (req.url.startsWith('http://') || req.url.startsWith('https://')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (url) => _onPortalPageFinished(url),
        ),
      );
    _webController = ctrl;
    if (mounted) {
      setState(() => _phase = 'portal');
    }
    await ctrl.loadRequest(Uri.parse(benbuPortalHome));
  }

  Future<void> _onPortalPageFinished(String url) async {
    if (!mounted) return;
    if (isBenbuHome(url)) {
      setState(() => _showReadBtn = true);
      if (!_openedDetail) {
        _openedDetail = true;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (mounted && _webController != null && _phase == 'portal') {
          await _webController!.loadRequest(Uri.parse(benbuCardUrl));
        }
      }
    } else if (isBenbuCardPage(url)) {
      setState(() => _showReadBtn = true);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted && _phase == 'portal') {
        await _readBenbuBalance(auto: true);
      }
    }
  }

  Future<void> _readBenbuBalance({bool auto = false}) async {
    final ctrl = _webController;
    if (ctrl == null) return;
    final gen = ++_balanceGeneration;
    final sid = AppStore.instance.session?.studentId ?? '';
    final deadline = DateTime.now().add(const Duration(seconds: 12));

    for (var attempt = 0; attempt < 40; attempt++) {
      if (!mounted || gen != _balanceGeneration) return;
      if (DateTime.now().isAfter(deadline)) break;
      try {
        final raw = await ctrl.runJavaScriptReturningResult(BenbuCardService.balanceScript);
        final reply = BenbuCardService.normalizeReply(raw);
        if (reply.isNotEmpty) {
          final balance = BenbuCardService.parseBenbuCard(reply, sid);
          final prev = _snapshot;
          final snap = CardSnapshot(
            studentId: sid,
            balance: balance,
            spending: prev?.spending,
            transactions: prev?.transactions ?? <CardTransaction>[],
            updatedAt: balance.updatedAt,
          );
          await AppStore.instance.saveCardSnapshot(snap);
          if (!mounted || gen != _balanceGeneration) return;
          setState(() {
            _snapshot = snap;
            _phase = 'ready';
            _errorMsg = '';
          });
          HapticFeedback.lightImpact();
          _loadSpending();
          return;
        }
      } on FormatException catch (e) {
        if (!mounted || gen != _balanceGeneration) return;
        setState(() {
          _phase = 'failed';
          _errorMsg = e.message;
        });
        return;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    if (!auto && mounted && gen == _balanceGeneration) {
      showHitToast(context, '暂未在当前页面检测到卡内余额，请先完成统一认证登录并进入一卡通详情页', level: BannerLevel.warning);
    }
  }

  Future<void> _loadSpending() async {
    final ctrl = _webController;
    if (ctrl == null || _phase != 'ready') return;
    final rev = ++_spendingRevision;
    setState(() {
      _loadingSpending = true;
      _spendingError = '';
    });

    try {
      await ctrl.runJavaScriptReturningResult(BenbuCardService.spendingStartScript(rev, includeRows: true));
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (mounted && rev == _spendingRevision && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (!mounted || rev != _spendingRevision) return;
        final raw = await ctrl.runJavaScriptReturningResult(BenbuCardService.spendingPollScript(rev));
        final reply = BenbuCardService.normalizeReply(raw);
        if (reply.isEmpty) continue;
        if (reply == 'missing' || reply == 'failed' || reply.startsWith('err:')) {
          setState(() {
            _loadingSpending = false;
            _spendingError = BenbuCardService.spendingErrorMessage(reply);
          });
          return;
        }
        final summary = BenbuCardService.parseBenbuSpending(reply);
        final prev = _snapshot;
        if (prev != null) {
          final merged = BenbuCardService.mergeCardTransactions(prev.transactions, summary.rows);
          final nextSnap = CardSnapshot(
            studentId: prev.studentId,
            balance: prev.balance,
            spending: summary,
            transactions: merged,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          );
          await AppStore.instance.saveCardSnapshot(nextSnap);
          if (mounted && rev == _spendingRevision) {
            setState(() {
              _snapshot = nextSnap;
              _loadingSpending = false;
              _spendingError = '';
            });
          }
        }
        return;
      }
      if (mounted && rev == _spendingRevision) {
        setState(() {
          _loadingSpending = false;
          _spendingError = BenbuCardService.spendingErrorMessage('timeout');
        });
      }
    } catch (_) {
      if (mounted && rev == _spendingRevision) {
        setState(() {
          _loadingSpending = false;
          _spendingError = '读取近一个月消费统计失败，请点击重试';
        });
      }
    }
  }

  Future<void> _showRechargeSheet() async {
    HapticFeedback.selectionClick();
    await showSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final cs = sheetCtx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '哈工大校园卡官方充值通道',
                        style: AppTextStyle.title3
                            .of(sheetCtx, emphasized: true)
                            .copyWith(color: cs.onSurface),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '为保障资金安全与应用商店合规，本应用不经手任何资金、不唤起第三方支付深链，仅直达哈工大官方校园卡服务大厅（xyk.hit.edu.cn）。',
                  style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          Navigator.of(sheetCtx).maybePop();
                          _pendingRechargeRefresh = true;
                          await openInAppBrowser(context, '哈工大校园卡服务大厅', benbuOfficialRechargeHallUrl);
                          if (mounted && _pendingRechargeRefresh && AppStore.instance.session?.demoMode != true) {
                            _pendingRechargeRefresh = false;
                            showHitToast(context, '欢迎回来，正在自动刷新校园卡余额…');
                            _initCard(clearCookies: false);
                          }
                        },
                        child: const Text('应用内免登打开'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).maybePop();
                          _pendingRechargeRefresh = true;
                          launchUrl(Uri.parse(benbuOfficialRechargeHallUrl), mode: LaunchMode.externalApplication);
                        },
                        child: const Text('系统浏览器打开'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                HitCard(
                  padding: const EdgeInsets.all(14),
                  radius: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '线下自助圈存与校园卡服务网点',
                        style: AppTextStyle.footnote.of(sheetCtx, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• 线下自助终端：一校区师生服务中心 / 学苑·学士餐厅 / 二校区主楼 / 科学园南苑餐厅\n'
                        '• 校园卡服务中心热线：0451-86414659（一校区 22 号楼）',
                        style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant, height: 1.55),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _stepHistory(int delta, CardHistoryView view) {
    HapticFeedback.selectionClick();
    setState(() {
      _historyPage = 1;
      if (_historyRange == CardHistoryRange.month) {
        var m = _historyMonth + delta;
        var y = _historyYear;
        if (m < 1) {
          m = 12;
          y--;
        } else if (m > 12) {
          m = 1;
          y++;
        }
        _historyMonth = m;
        _historyYear = y;
      } else if (_historyRange == CardHistoryRange.year) {
        _historyYear += delta;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final snap = _snapshot;
    final title = _phase == 'portal' ? '本部校园门户' : '本部校园卡';

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: title,
        leading: hitBackButton(context),
        actions: [
          if (_phase == 'portal' && _showReadBtn)
            FilledButton(
              onPressed: () => _readBenbuBalance(auto: false),
              child: const Text('读取余额'),
            )
          else if (_phase == 'ready')
            IconButton(
              tooltip: '刷新校园卡数据',
              onPressed: () => _initCard(clearCookies: false),
              icon: const GlyphIcon(AppGlyphs.refresh),
            ),
        ],
      ),
      body: Stack(
        children: [
          // 保持 WebView 在树中存活（ready 态隐藏以便后台轮询近一个月消费流水）
          if (_webController != null && (_phase == 'portal' || _phase == 'ready'))
            Positioned.fill(
              top: topInset,
              child: Offstage(
                offstage: _phase != 'portal',
                child: Column(
                  children: [
                    if (snap != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        color: cs.primary.withValues(alpha: 0.12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '上次余额 ¥ ${snap.balance.amount} · 登录后将自动读取最新余额',
                                style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _phase = 'ready'),
                              child: Text(
                                '查看缓存 ›',
                                style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(child: WebViewWidget(controller: _webController!)),
                  ],
                ),
              ),
            ),

          if (_phase == 'failed')
            ListView(
              padding: EdgeInsets.fromLTRB(16, topInset + 20, 16, 60),
              children: [
                HitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '校园卡读取受阻',
                        style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: cs.error),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMsg.isNotEmpty ? _errorMsg : '未能从本部校园门户获取校园卡信息，请重新登录门户。',
                        style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          if (snap != null) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => setState(() => _phase = 'ready'),
                                child: const Text('查看缓存记录'),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: FilledButton(
                              onPressed: () => _initCard(clearCookies: true),
                              child: const Text('重新登录门户'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

          if (_phase == 'ready' && snap != null) _buildReadyDashboard(context, topInset, snap),
        ],
      ),
    );
  }

  Widget _buildReadyDashboard(BuildContext context, double topInset, CardSnapshot snap) {
    final cs = context.colorScheme;
    final spending = snap.spending;
    final daily = spending?.daily ?? List<int>.filled(7, 0);
    final maxDaily = daily.fold<int>(0, (a, b) => a > b ? a : b);
    final hist = BenbuCardService.buildCardHistoryView(
      snap.transactions,
      range: _historyRange,
      year: _historyYear,
      month: _historyMonth,
      page: _historyPage,
    );
    final updatedStr = BenbuCardService.formatShanghaiTime(snap.balance.updatedAt);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
      children: [
        // 1. Balance Hero Card
        HitCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '校园卡余额（元）',
                    style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                  const Spacer(),
                  if (snap.balance.status.isNotEmpty)
                    HitTag(label: snap.balance.status, color: hitPrimaryText(context)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      '¥ ${snap.balance.amount}',
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: _showRechargeSheet,
                    child: const Text('去充值'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (snap.studentId.isNotEmpty)
                    Text(
                      '绑定学号：${snap.studentId}',
                      style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                  const Spacer(),
                  if (updatedStr.isNotEmpty)
                    Text(
                      '更新于 $updatedStr',
                      style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Spending Stats 2x2 Grid
        HitCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '消费统计',
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const Spacer(),
                  if (_loadingSpending)
                    Text(
                      '正在汇总近一个月流水…',
                      style: AppTextStyle.caption1.of(context).copyWith(color: hitPrimaryText(context)),
                    )
                  else if (spending != null)
                    Text(
                      spending.count > 0 ? '近七天 ${spending.count} 笔 · ¥ ${spending.total}' : '近七天暂无消费',
                      style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                ],
              ),
              if (_spendingError.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _spendingError,
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.error),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _loadingSpending ? null : _loadSpending,
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: '今日消费',
                      value: '¥ ${spending?.today ?? '0.00'}',
                      highlight: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: '昨日消费',
                      value: '¥ ${spending?.yesterday ?? '0.00'}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: '本周消费',
                      value: '¥ ${spending?.week ?? '0.00'}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: '本月消费',
                      value: '¥ ${spending?.month ?? '0.00'}',
                    ),
                  ),
                ],
              ),
              if (spending != null && spending.skipped > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '注：已跳过 ${spending.skipped} 条非标准消费记录（如充值、补贴或异常格式）。',
                  style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. 7-Day Interactive Trend Bar Chart
        HitCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '近七天消费趋势',
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const Spacer(),
                  Text(
                    '${BenbuCardService.dayLabelOffset(_selectedDay)} · ¥ ${(daily[_selectedDay] / 100).toStringAsFixed(2)}',
                    style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 118,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedDay = i);
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 22,
                                height: daily[i] == 0
                                    ? 4
                                    : (maxDaily > 0 ? (daily[i] * 84 / maxDaily).round().clamp(8, 84).toDouble() : 8),
                                decoration: ShapeDecoration(
                                  color: i == _selectedDay
                                      ? hitPrimaryFill(context)
                                      : hitPrimaryFill(context).withValues(alpha: 0.25),
                                  shape: AppShape.all(6),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                BenbuCardService.dayLabelOffset(i),
                                style: AppTextStyle.caption2.of(context, emphasized: i == _selectedDay).copyWith(
                                      color: i == _selectedDay ? hitPrimaryText(context) : cs.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Local Persistent Ledger Card
        HitCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '消费账本',
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const Spacer(),
                  Text(
                    '${hist.count} 笔 · 合计 ¥ ${hist.amount}',
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 3-way segmented control
              Container(
                padding: const EdgeInsets.all(3),
                decoration: ShapeDecoration(
                  color: SurfaceLevel.block.colorOf(cs),
                  shape: AppShape.all(12),
                ),
                child: Row(
                  children: [
                    for (final item in const [
                      (CardHistoryRange.month, '按月'),
                      (CardHistoryRange.year, '按年'),
                      (CardHistoryRange.all, '全部'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _historyRange = item.$1;
                              _historyPage = 1;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            alignment: Alignment.center,
                            decoration: _historyRange == item.$1
                                ? ShapeDecoration(
                                    color: SurfaceLevel.card.colorOf(cs),
                                    shape: AppShape.all(9),
                                  )
                                : null,
                            child: Text(
                              item.$2,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: _historyRange == item.$1)
                                  .copyWith(
                                    color: _historyRange == item.$1 ? cs.onSurface : cs.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_historyRange != CardHistoryRange.all) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => _stepHistory(-1, hist),
                      icon: const GlyphIcon(AppGlyphs.chevronBack, size: 16),
                    ),
                    Text(
                      _historyRange == CardHistoryRange.month
                          ? '${hist.year} 年 ${hist.month} 月'
                          : '${hist.year} 年',
                      style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                    ),
                    IconButton(
                      onPressed: () => _stepHistory(1, hist),
                      icon: const GlyphIcon(AppGlyphs.chevronForward, size: 16),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              if (hist.rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text(
                      '该时段暂无消费记录',
                      style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < hist.rows.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hist.rows[i].merchant.isNotEmpty
                                        ? hist.rows[i].merchant
                                        : (hist.rows[i].type.isNotEmpty ? hist.rows[i].type : '校园卡消费'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${BenbuCardService.formatShanghaiTime(hist.rows[i].time)}'
                                    '${hist.rows[i].type.isNotEmpty ? ' · ${hist.rows[i].type}' : ''}',
                                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '-¥ ${(hist.rows[i].cents.abs() / 100).toStringAsFixed(2)}',
                              style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                            ),
                          ],
                        ),
                      ),
                      if (i < hist.rows.length - 1) const HitDivider(),
                    ],
                  ],
                ),
              if (hist.pages > 1) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: hist.page > 1 ? () => setState(() => _historyPage = hist.page - 1) : null,
                      child: const Text('上一页'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        '${hist.page} / ${hist.pages}',
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: hist.page < hist.pages ? () => setState(() => _historyPage = hist.page + 1) : null,
                      child: const Text('下一页'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '说明：本部校园门户每次提供近一个月消费流水，本应用将在设备本地累积保存历史账本，不上传任何服务器。',
            style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: highlight ? hitPrimaryFill(context).withValues(alpha: 0.12) : SurfaceLevel.block.colorOf(cs),
        shape: AppShape.all(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyle.title3.of(context, emphasized: true).copyWith(
                  color: highlight ? hitPrimaryText(context) : cs.onSurface,
                ),
          ),
        ],
      ),
    );
  }
}
