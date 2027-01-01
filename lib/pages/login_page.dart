import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/eas_config.dart';
import '../services/eas_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';

class GradLoginPage extends StatefulWidget {
  const GradLoginPage({super.key});

  @override
  State<GradLoginPage> createState() => _GradLoginPageState();
}

class _GradLoginPageState extends State<GradLoginPage> {
  late final WebViewController _controller;

  String _stage = 'PORTAL_AUTH';
  String _stageHint = '第 1/3 步：请完成哈工大统一身份认证';
  String _errorText = '';
  int _progress = 0;
  bool _finished = false;
  bool _verifyingYjsgl = false;
  int _portalOpenedCount = 0;
  int _yjsglVerifyAttempts = 0;
  String _lastUrl = '';
  GradSession _session = GradSession();
  Timer? _pollTimer;
  Timer? _gcourseTimeoutTimer;
  Timer? _urlWatchTimer;
  bool _portalJumpPending = false;
  int _lastPortalJumpMs = 0;

  bool get _loggedInDone => _stage == 'DONE';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setBackgroundColor(const Color(0xFFF4F6FA))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            if (!req.isMainFrame) return NavigationDecision.navigate;
            final upgraded = GradEasUrls.secureBenbuVpnUrl(req.url);
            if (upgraded != req.url) {
              _controller.loadRequest(Uri.parse(upgraded));
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (url) => _notifyPageBegin(url),
          onPageFinished: (url) => _notifyPageEnd(url),
          onUrlChange: (change) {
            final url = change.url;
            if (url != null && url.isNotEmpty) {
              _notifyUrlChanged(url);
            }
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _errorText = '网页加载失败：${error.description}');
            }
          },
        ),
      );
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setUseWideViewPort(true);
      platform.setMixedContentMode(MixedContentMode.alwaysAllow);
      platform.setMediaPlaybackRequiresUserGesture(false);
      final cookiePlatform = WebViewCookieManager().platform;
      if (cookiePlatform is AndroidWebViewCookieManager) {
        cookiePlatform.setAcceptThirdPartyCookies(platform, true);
      }
    }
    _start();
    _controller.loadRequest(Uri.parse(GradEasUrls.portalHome));
  }

  @override
  void dispose() {
    _clearTimers();
    _finished = true;
    super.dispose();
  }

  void _clearTimers() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _gcourseTimeoutTimer?.cancel();
    _gcourseTimeoutTimer = null;
    _urlWatchTimer?.cancel();
    _urlWatchTimer = null;
  }

  void _emitStage(String stage, String hint) {
    _stage = stage;
    if (mounted) {
      setState(() {
        _stageHint = hint;
        _errorText = '';
      });
    }
  }

  void _start() {
    _clearTimers();
    _finished = false;
    _portalJumpPending = false;
    _lastPortalJumpMs = 0;
    _stage = 'PORTAL_AUTH';
    _stageHint = '第 1/3 步：请完成哈工大统一身份认证';
    _portalOpenedCount = 0;
    _verifyingYjsgl = false;
    _yjsglVerifyAttempts = 0;
    _session = GradSession();
    _lastUrl = '';
    _startUrlWatcher();
    if (mounted) setState(() {});
  }

  /// 周期兜底巡检当前 WebView URL，防止 SPA 前端路由切换或重定向漏触发 onPageFinished。
  void _startUrlWatcher() {
    _urlWatchTimer?.cancel();
    _urlWatchTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) async {
      if (_finished || !mounted) return;
      try {
        final cur = await _controller.currentUrl();
        if (cur == null || cur.isEmpty || _finished) return;
        if ((_stage == 'PORTAL_AUTH' || (_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl)) &&
            GradLoginMatcher.isPortalHome(cur) &&
            !cur.contains('ticket=')) {
          await _handlePortalLanded(cur);
        } else if (_stage == 'YJSGL_VERIFY' && GradLoginMatcher.isYjsglReadyPage(cur) && !_verifyingYjsgl) {
          await _tryVerifyYjsgl(cur);
        } else if (_stage == 'GCOURSE_BRIDGE' && GradLoginMatcher.isGcourseHost(cur)) {
          if (GradEasUrls.pathOf(cur).contains('/to-welcome')) {
            // /to-welcome?credential=... 可能是正在执行 SSO 票据交接的过渡页，等待后续跳转或超时兜底
            return;
          } else {
            await _captureGcourseAndFinish(cur);
          }
        }
      } catch (_) {
      }
    });
  }

  /// 用户手动点“已登录，继续下一步”时的主动推进。
  Future<void> _manualContinue() async {
    if (_finished) return;
    setState(() => _errorText = '');
    try {
      final cur = (await _controller.currentUrl()) ?? _lastUrl;
      if (GradLoginMatcher.isYjsglReadyPage(cur)) {
        _verifyingYjsgl = false;
        _yjsglVerifyAttempts = 0;
        await _tryVerifyYjsgl(cur);
        return;
      }
      if (_stage == 'GCOURSE_BRIDGE' && GradLoginMatcher.isGcourseHost(cur)) {
        await _captureGcourseAndFinish(cur);
        return;
      }
      _portalOpenedCount = 0;
      _portalJumpPending = false;
      _emitStage('YJSGL_VERIFY', '第 2/3 步：正在进入研究生管理系统…');
      await _controller.loadRequest(Uri.parse(GradEasUrls.yjsglCasLogin));
    } catch (_) {
      _emitStage('YJSGL_VERIFY', '第 2/3 步：正在进入研究生管理系统…');
      _controller.loadRequest(Uri.parse(GradEasUrls.yjsglCasLogin));
    }
  }

  Future<void> _resetWebLogin() async {
    _clearTimers();
    _finished = true;
    await NativeBridge.clearAllCookies();
    try {
      await _controller.clearCache();
      await _controller.clearLocalStorage();
    } catch (_) {
    }
    _start();
    if (mounted) setState(() => _progress = 0);
    _controller.loadRequest(Uri.parse(GradEasUrls.portalHome));
  }

  void _notifyPageBegin(String url) {
    if (_finished) return;
    _lastUrl = url;
    _portalJumpPending = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_stage == 'GCOURSE_BRIDGE' && GradLoginMatcher.isAuthPage(url)) {
      _completeLogin();
    } else if (_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl && GradLoginMatcher.isAuthPage(url)) {
      _emitStage('PORTAL_AUTH', '第 1/3 步：请完成哈工大统一身份认证');
    }
  }

  void _notifyUrlChanged(String url) {
    if (_finished || url.isEmpty) return;
    _lastUrl = url;
    if (GradLoginMatcher.isAuthPage(url)) {
      if (_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl) {
        _emitStage('PORTAL_AUTH', '第 1/3 步：请完成哈工大统一身份认证');
      }
      return;
    }
    if ((_stage == 'PORTAL_AUTH' || (_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl)) &&
        GradLoginMatcher.isPortalHome(url) &&
        !url.contains('ticket=')) {
      _schedulePortalJump(url);
    } else if (_stage == 'YJSGL_VERIFY' && GradLoginMatcher.isYjsglReadyPage(url) && !_verifyingYjsgl) {
      _tryVerifyYjsgl(url);
    }
  }

  void _schedulePortalJump(String url) {
    if (_finished || _portalJumpPending) return;
    _portalJumpPending = true;
    Timer(const Duration(milliseconds: 500), () async {
      _portalJumpPending = false;
      if (_finished || !mounted) return;
      if (_stage != 'PORTAL_AUTH' && !(_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl)) return;
      final cur = (await _controller.currentUrl()) ?? url;
      if (GradLoginMatcher.isPortalHome(cur) && !cur.contains('ticket=')) {
        await _handlePortalLanded(cur);
      }
    });
  }

  Future<void> _handlePortalLanded(String url) async {
    if (_finished) return;
    if (_stage != 'PORTAL_AUTH' && !(_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl)) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastPortalJumpMs < 1800) return;
    // 确认不是未登录时的临时壳页：检查页面是否处于认证跳转，或直接进入 yjsgl CAS 登录
    if (_portalOpenedCount >= 4) {
      _emitStage('ERROR', '门户反复跳转，请点击右上角重置登录');
      if (mounted) setState(() => _errorText = '认证反复返回门户入口，请重置网页登录后重试');
      return;
    }
    _lastPortalJumpMs = now;
    _portalOpenedCount++;
    _emitStage('YJSGL_VERIFY', '第 2/3 步：正在进入研究生管理系统…');
    await _controller.loadRequest(Uri.parse(GradEasUrls.yjsglCasLogin));
  }

  Future<void> _notifyPageEnd(String url) async {
    if (_finished || url.isEmpty) return;
    _lastUrl = url;
    if (GradLoginMatcher.isAuthPage(url)) {
      if (_stage == 'GCOURSE_BRIDGE') {
        _completeLogin();
      } else if (_stage == 'YJSGL_VERIFY' && !_verifyingYjsgl) {
        _emitStage('PORTAL_AUTH', '第 1/3 步：请完成哈工大统一身份认证');
      }
      return;
    }
    if (_stage == 'GCOURSE_BRIDGE') {
      if (GradLoginMatcher.isGcourseHost(url)) {
        if (GradEasUrls.pathOf(url).contains('/to-welcome')) {
          return;
        }
        await _captureGcourseAndFinish(url);
      }
      return;
    }
    if (GradLoginMatcher.isPortalHome(url)) {
      await _handlePortalLanded(url);
      return;
    }
    if (GradLoginMatcher.isYjsglReadyPage(url)) {
      await _tryVerifyYjsgl(url);
    }
  }

  Future<void> _tryVerifyYjsgl(String url) async {
    if (_finished || _verifyingYjsgl) return;
    _verifyingYjsgl = true;
    _emitStage('YJSGL_VERIFY', '第 2/3 步：正在校验研究生系统会话…');
    try {
      final cookies = await _collectYjsglCookies(url);
      if (_finished) return;
      final hasSdp = (cookies['sdp_user_token'] ?? '').trim().isNotEmpty;
      final hasJs = (cookies['JSESSIONID'] ?? '').trim().isNotEmpty;
      if (!hasSdp || !hasJs) {
        _verifyingYjsgl = false;
        _scheduleYjsglRetry(url);
        return;
      }
      final profile = await GradEasService.verifyYjsglProfile(cookies, timeoutMs: 10000);
      if (_finished) return;
      if (profile.valid) {
        _session.studentId = profile.studentId;
        _session.studentName = profile.studentName;
        _session.yjsglCookies = cookies;
        _session.loginTimeMs = DateTime.now().millisecondsSinceEpoch;
        _session.expired = false;
        _session.expiredReason = '';
        _verifyingYjsgl = false;
        _beginGcourseBridge();
        return;
      }
      _verifyingYjsgl = false;
      _scheduleYjsglRetry(url);
    } catch (_) {
      _verifyingYjsgl = false;
      _scheduleYjsglRetry(url);
    }
  }

  void _scheduleYjsglRetry(String url) {
    _yjsglVerifyAttempts++;
    if (_yjsglVerifyAttempts >= 8) {
      _emitStage('ERROR', '研究生会话验证超时，请刷新页面重试');
      if (mounted) setState(() => _errorText = '研究生系统会话尚未就绪，请确认网页已进入首页后刷新重试');
      return;
    }
    _pollTimer?.cancel();
    _pollTimer = Timer(const Duration(milliseconds: 700), () {
      if (!_finished && _lastUrl == url) {
        _tryVerifyYjsgl(url);
      }
    });
  }

  void _beginGcourseBridge() {
    if (_finished) return;
    _emitStage('GCOURSE_BRIDGE', '第 3/3 步：正在自动打通研究生课程系统…');
    _gcourseTimeoutTimer?.cancel();
    _gcourseTimeoutTimer = Timer(const Duration(seconds: 10), () {
      if (!_finished && _stage == 'GCOURSE_BRIDGE') _completeLogin();
    });
    _controller.loadRequest(Uri.parse('${GradEasUrls.yjsglBase}${GradEasUrls.yjsglTimetableEntry}'));
  }

  Future<void> _captureGcourseAndFinish(String currentUrl) async {
    if (_finished) return;
    final probeUrls = [
      '${GradEasUrls.gcourseBase}${GradEasUrls.gcourseTimetableCurrent}',
      currentUrl,
      '${GradEasUrls.gcourseBase}/',
    ];
    final merged = <String, String>{};
    for (final probe in probeUrls) {
      final raw = await NativeBridge.getCookies(probe);
      final parsed = GradHttpClient.parseCookieHeader(raw);
      parsed.forEach((k, v) {
        if (!merged.containsKey(k)) merged[k] = v;
      });
    }
    final gw = GradHttpClient.extractGatewayCookies(_session.yjsglCookies);
    gw.forEach((k, v) {
      if (!merged.containsKey(k)) merged[k] = v;
    });
    if ((merged['JSESSIONID'] ?? '').trim().isNotEmpty) {
      _session.gcourseCookies = merged;
      _session.gcourseSyncedAtMs = DateTime.now().millisecondsSinceEpoch;
      _completeLogin();
    } else {
      _pollTimer?.cancel();
      _pollTimer = Timer(const Duration(milliseconds: 500), () async {
        if (_finished) return;
        final retryRaw = await NativeBridge.getCookies(
            '${GradEasUrls.gcourseBase}${GradEasUrls.gcourseTimetableCurrent}');
        final retryMap = GradHttpClient.parseCookieHeader(retryRaw);
        retryMap.forEach((k, v) {
          if (!merged.containsKey(k)) merged[k] = v;
        });
        if (merged.isNotEmpty) {
          _session.gcourseCookies = merged;
          _session.gcourseSyncedAtMs = DateTime.now().millisecondsSinceEpoch;
        }
        _completeLogin();
      });
    }
  }

  Future<void> _completeLogin() async {
    if (_finished) return;
    _finished = true;
    _clearTimers();
    _emitStage('DONE', '登录与课程系统同步完成');
    await AppStore.instance.saveSession(_session);
    if (!mounted) return;
    final gcourseTag = _session.hasGcourseSession() ? '（课程系统已同步打通）' : '（已连接研究生系统）';
    showHitToast(
      context,
      '登录成功 ${_session.studentName.isNotEmpty ? _session.studentName : _session.studentId}$gcourseTag',
      level: BannerLevel.success,
    );
    Navigator.of(context).maybePop();
  }

  Future<Map<String, String>> _collectYjsglCookies(String currentUrl) async {
    final probes = [
      '${GradEasUrls.yjsglBase}${GradEasUrls.yjsglProfilePath}',
      currentUrl,
      GradEasUrls.yjsglIndex,
      '${GradEasUrls.yjsglBase}/',
      '${GradEasUrls.portalBase}/',
    ];
    final out = <String, String>{};
    for (final probe in probes) {
      final raw = await NativeBridge.getCookies(probe);
      final parsed = GradHttpClient.parseCookieHeader(raw);
      parsed.forEach((k, v) {
        if (!out.containsKey(k)) out[k] = v;
      });
    }
    return out;
  }

  bool _stepDone(int stepIndex) {
    if (_stage == 'DONE') return true;
    if (stepIndex == 1) return _stage == 'YJSGL_VERIFY' || _stage == 'GCOURSE_BRIDGE';
    if (stepIndex == 2) return _stage == 'GCOURSE_BRIDGE';
    return false;
  }

  bool _stepActive(int stepIndex) {
    if (stepIndex == 1) return _stage == 'PORTAL_AUTH';
    if (stepIndex == 2) return _stage == 'YJSGL_VERIFY';
    if (stepIndex == 3) return _stage == 'GCOURSE_BRIDGE';
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '本部研究生教务登录',
        leading: hitBackButton(context),
        actions: [
          TextButton(
            onPressed: _resetWebLogin,
            child: const Text('重置'),
          ),
          IconButton(
            tooltip: '刷新',
            onPressed: () {
              setState(() => _errorText = '');
              _controller.reload();
            },
            icon: const GlyphIcon(AppGlyphs.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: topInset),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '登录后将自动打通研究生系统与课程系统',
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _StepBadge(index: 1, label: '统一认证', done: _stepDone(1), active: _stepActive(1))),
                    Expanded(child: _StepBadge(index: 2, label: '研究生系统', done: _stepDone(2), active: _stepActive(2))),
                    Expanded(child: _StepBadge(index: 3, label: '课程系统桥接', done: _stepDone(3), active: _stepActive(3))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _stageHint,
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.primary),
                      ),
                    ),
                    if (!_loggedInDone)
                      GestureDetector(
                        onTap: _manualContinue,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
                          child: Text(
                            '已登录？点此继续 >',
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: hitBlue),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_progress > 0 && _progress < 100)
            LinearProgressIndicator(
              value: _progress / 100,
              minHeight: 2,
              backgroundColor: colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          if (_errorText.isNotEmpty)
            Container(
              width: double.infinity,
              color: colorScheme.error.withValues(alpha: 0.12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _errorText,
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.error),
                    ),
                  ),
                  TextButton(
                    onPressed: _resetWebLogin,
                    child: const Text('重置登录'),
                  ),
                ],
              ),
            ),
          if (_loggedInDone)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('登录完成，正在返回…',
                  style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.primary)),
            ),
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({
    required this.index,
    required this.label,
    required this.done,
    required this.active,
  });

  final int index;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done
                ? hitGreen
                : (active ? hitPrimaryFill(context) : colorScheme.outlineVariant),
            shape: BoxShape.circle,
          ),
          child: Text(
            done ? '✓' : '$index',
            style: AppTextStyle.caption2
                .of(context, emphasized: true)
                .copyWith(color: const Color(0xFFFFFFFF)),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1.of(context, emphasized: active).copyWith(
                  color: active ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ],
    );
  }
}
