import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../icons/app_glyphs.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _nativeChannel = MethodChannel('hitgrad/native');

/// 注入支付与校内表单兼容脚本：避免新中新校园卡等页面的 target="_blank" 或 window.open() 在 WebView 内静默失效。
const String _kPaymentPopupShimJs = '''
(function(){
  if (window.__hitGradPopupShim) return;
  window.__hitGradPopupShim = true;
  try {
    var origOpen = window.open;
    window.open = function(u) {
      if (typeof u === 'string' && u.length > 0 && u !== 'about:blank') {
        window.location.href = u;
        return window;
      }
      return origOpen ? origOpen.apply(window, arguments) : window;
    };
    document.addEventListener('click', function(e) {
      var el = e.target;
      while (el && el.tagName !== 'A') el = el.parentElement;
      if (el && el.tagName === 'A' && el.getAttribute('target') === '_blank') {
        el.removeAttribute('target');
      }
    }, true);
    document.addEventListener('submit', function(e) {
      var f = e.target;
      if (f && f.target === '_blank') {
        f.target = '_self';
      }
    }, true);
  } catch (err) {}
})();
''';

Future<void> openInAppBrowser(BuildContext context, String title, String url) {
  final safeUrl = url.trim();
  if (!safeUrl.startsWith('http://') && !safeUrl.startsWith('https://')) {
    showHitToast(context, '无效的网页链接', level: BannerLevel.warning);
    return Future<void>.value();
  }
  return Navigator.of(context, rootNavigator: true).push<void>(
    CardPageRoute<void>(
      builder: (_) => WebBrowserPage(title: title, url: safeUrl),
    ),
  );
}

class WebBrowserPage extends StatefulWidget {
  const WebBrowserPage({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<WebBrowserPage> createState() => _WebBrowserPageState();
}

class _WebBrowserPageState extends State<WebBrowserPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _canGoBack = false;
  String _pageTitle = '';
  late String _currentUrl = widget.url;
  bool _isPaymentPage = false;
  String _lastExternalUrl = '';
  int _lastExternalMs = 0;

  bool _looksLikePaymentUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.contains('xyk.hit.edu.cn') ||
        lower.contains('ecard') ||
        lower.contains('alipay.com') ||
        lower.contains('tenpay.com') ||
        lower.contains('unionpay.com') ||
        lower.contains('icbc.com.cn') ||
        lower.contains('ccb.com');
  }

  bool _isNonHttpScheme(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('about:') ||
        lower.startsWith('data:') ||
        lower.startsWith('blob:') ||
        lower.startsWith('javascript:')) {
      return false;
    }
    return RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(trimmed);
  }

  String _friendlyAppName(String url) {
    final lower = url.toLowerCase();
    if (lower.startsWith('tel:')) return '电话';
    if (lower.startsWith('mailto:')) return '邮件';
    return '外部应用';
  }

  Future<void> _launchExternalScheme(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (trimmed == _lastExternalUrl && now - _lastExternalMs < 1500) {
      return;
    }
    _lastExternalUrl = trimmed;
    _lastExternalMs = now;

    // 1. Android 优先调用原生 Intent.parseUri / ACTION_VIEW，标准处理页面触发的外部应用协议
    if (Platform.isAndroid) {
      try {
        final res = await _nativeChannel.invokeMapMethod<String, dynamic>(
          'openExternalUri',
          {'url': trimmed},
        );
        if (res != null) {
          if (res['launched'] == true) return;
          final fallback = (res['fallbackUrl'] ?? '').toString().trim();
          if (fallback.startsWith('http://') || fallback.startsWith('https://')) {
            await _controller.loadRequest(Uri.parse(fallback));
            return;
          }
        }
      } catch (_) {}
    }

    // 2. 通用 url_launcher 兜底（iOS 与非 intent:// 场景）
    try {
      final uri = Uri.parse(trimmed);
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}

    if (mounted) {
      final appName = _friendlyAppName(trimmed);
      showHitToast(
        context,
        '未检测到「$appName」或未能直接唤起，可点右上角「系统浏览器」继续支付',
        level: BannerLevel.warning,
      );
    }
  }

  Future<void> _syncNavState() async {
    try {
      final back = await _controller.canGoBack();
      if (mounted && back != _canGoBack) {
        setState(() => _canGoBack = back);
      }
    } catch (_) {}
  }

  Future<void> _handleBack() async {
    try {
      if (await _controller.canGoBack()) {
        await _controller.goBack();
        await _syncNavState();
        return;
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void initState() {
    super.initState();
    _isPaymentPage = _looksLikePaymentUrl(widget.url);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            if (_isNonHttpScheme(url)) {
              _launchExternalScheme(url);
              return NavigationDecision.prevent;
            }
            if (mounted) {
              final pay = _looksLikePaymentUrl(url);
              if (pay != _isPaymentPage) setState(() => _isPaymentPage = pay);
            }
            return NavigationDecision.navigate;
          },
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (url) {
            if (mounted && url.isNotEmpty) {
              setState(() {
                _currentUrl = url;
                _isPaymentPage = _looksLikePaymentUrl(url);
              });
            }
            _syncNavState();
          },
          onUrlChange: (change) {
            final u = change.url;
            if (mounted && u != null && u.isNotEmpty) {
              setState(() {
                _currentUrl = u;
                _isPaymentPage = _looksLikePaymentUrl(u);
              });
            }
            _syncNavState();
          },
          onPageFinished: (url) {
            if (mounted && url.isNotEmpty) {
              setState(() {
                _currentUrl = url;
                _isPaymentPage = _looksLikePaymentUrl(url);
              });
            }
            _controller.runJavaScript(_kPaymentPopupShimJs).catchError((_) {});
            _syncNavState();
            _controller.getTitle().then((t) {
              if (mounted && t != null && t.trim().isNotEmpty) {
                setState(() => _pageTitle = t.trim());
              }
            });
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
      // 接入 Android 原生 WebView 增强：支持主框架+iframe 标准处理网页外部应用协议，
      // 关闭多窗口丢 POST 问题并去掉 "; wv" UA 标记，解决校园卡支付页无法唤起外部客户端问题。
      try {
        _nativeChannel.invokeMethod<bool>('configurePaymentWebView', {
          'webViewId': platform.webViewIdentifier,
        });
      } catch (_) {}
    }
    _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: PrismScaffold(
        bar: hitAppBar(
          context,
          title: '内置浏览器',
          leading: IconButton(
            tooltip: _canGoBack ? '网页后退' : '返回',
            onPressed: _handleBack,
            icon: const GlyphIcon(AppGlyphs.chevronBack),
          ),
          actions: [
            if (_canGoBack)
              IconButton(
                tooltip: '关闭浏览器',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const GlyphIcon(AppGlyphs.close, size: 18),
              ),
            IconButton(
              tooltip: '刷新',
              onPressed: () => _controller.reload(),
              icon: const GlyphIcon(AppGlyphs.refresh),
            ),
            IconButton(
              tooltip: '在外部浏览器打开',
              onPressed: () async {
                final live = (await _controller.currentUrl()) ?? _currentUrl;
                final ok = await launchUrl(Uri.parse(live), mode: LaunchMode.externalApplication)
                    .catchError((_) => false);
                if (!ok && context.mounted) {
                  showHitToast(context, '无法拉起系统浏览器', level: BannerLevel.warning);
                }
              },
              icon: const GlyphIcon(AppGlyphs.openExternal),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 2, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _pageTitle.isNotEmpty ? _pageTitle : widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _currentUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (_progress > 0 && _progress < 100)
              LinearProgressIndicator(
                value: _progress / 100,
                minHeight: 2,
                backgroundColor: colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
            if (_isPaymentPage)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: colorScheme.primary.withValues(alpha: 0.10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '选择支付宝/微信将自动唤起客户端；若未弹出可点右侧用系统浏览器付款',
                        style: AppTextStyle.caption2.of(context).copyWith(
                              color: hitPrimaryText(context),
                              height: 1.35,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        HapticFeedback.selectionClick();
                        final live = (await _controller.currentUrl()) ?? _currentUrl;
                        final ok = await launchUrl(Uri.parse(live), mode: LaunchMode.externalApplication)
                            .catchError((_) => false);
                        if (!ok && context.mounted) {
                          showHitToast(context, '无法拉起系统浏览器', level: BannerLevel.warning);
                        }
                      },
                      child: const Text('系统浏览器'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: WebViewWidget(controller: _controller),
            ),
          ],
        ),
      ),
    );
  }
}
