import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../icons/app_glyphs.dart';
import '../widgets/common.dart';

Future<void> openInAppBrowser(BuildContext context, String title, String url) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, animation, secondaryAnimation) => WebBrowserPage(title: title, url: url),
      transitionsBuilder: (_, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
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
  String _pageTitle = '';
  late String _currentUrl = widget.url;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (url) {
            if (mounted && url.isNotEmpty) setState(() => _currentUrl = url);
          },
          onUrlChange: (change) {
            final u = change.url;
            if (mounted && u != null && u.isNotEmpty) setState(() => _currentUrl = u);
          },
          onPageFinished: (url) {
            if (mounted && url.isNotEmpty) setState(() => _currentUrl = url);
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
    }
    _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '内置浏览器',
        leading: hitBackButton(context),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: () => _controller.reload(),
            icon: const GlyphIcon(AppGlyphs.refresh),
          ),
          IconButton(
            tooltip: '在外部浏览器打开',
            onPressed: () {
              try {
                launchUrl(Uri.parse(_currentUrl), mode: LaunchMode.externalApplication);
              } catch (_) {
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
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
