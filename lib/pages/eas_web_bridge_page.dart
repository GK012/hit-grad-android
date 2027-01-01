import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../icons/app_glyphs.dart';
import '../services/eas_config.dart';
import '../widgets/common.dart';

/// 教务网页通道：使用 WebView 在已认证的浏览器上下文中直接读取课表 JSON 或成绩表 HTML。
/// 成功后通过 Navigator.pop 返回原始字符串（课表 JSON 或拼接后的成绩 HTML）。
class EasWebBridgePage extends StatefulWidget {
  const EasWebBridgePage({
    super.key,
    required this.mode,
    required this.termCode,
    required this.studentId,
    required this.isCurrentTerm,
  });

  /// 'timetable' | 'grades'
  final String mode;
  final String termCode;
  final String studentId;
  final bool isCurrentTerm;

  @override
  State<EasWebBridgePage> createState() => _EasWebBridgePageState();
}

class _EasWebBridgePageState extends State<EasWebBridgePage> {
  late final WebViewController _controller;
  String _hint = '正在通过校内 VPN 网页通道连接研究生课程系统…';
  bool _done = false;
  bool _fetching = false;
  bool _relaunchedEntry = false;
  int _attempts = 0;

  String get _initialUrl {
    if (widget.mode == 'timetable') {
      return '${GradEasUrls.yjsglBase}${GradEasUrls.yjsglTimetableEntry}';
    }
    final xh = widget.studentId.trim();
    final q = xh.length >= 4 ? '?xh=${Uri.encodeQueryComponent(xh)}' : '';
    return '${GradEasUrls.yjsglBase}${GradEasUrls.yjsglGradeEntry}$q';
  }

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
          onPageFinished: (url) => _onPageEnd(url),
          onUrlChange: (change) {
            final url = change.url;
            if (url != null && url.isNotEmpty && GradLoginMatcher.isGcourseHost(url)) {
              _onPageEnd(url);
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
    _controller.loadRequest(Uri.parse(_initialUrl));
  }

  String _timetableEndpoint() {
    final xh = widget.studentId.trim();
    final path = widget.isCurrentTerm
        ? GradEasUrls.gcourseTimetableCurrent
        : GradEasUrls.gcourseTimetableHistory;
    return '$path?xh=${Uri.encodeQueryComponent(xh)}'
        '&xnxq=${Uri.encodeQueryComponent(widget.termCode)}'
        '${widget.isCurrentTerm ? '&ys=1' : ''}';
  }

  Future<void> _onPageEnd(String url) async {
    if (_done || _fetching || !mounted) return;
    final path = GradEasUrls.pathOf(url);
    final host = GradEasUrls.hostOf(url);
    if (GradLoginMatcher.isAuthPage(url)) {
      setState(() => _hint = 'VPN / 统一认证需要验证，请在下方网页完成登录后自动继续');
      return;
    }
    if (path.contains('/to-welcome')) {
      setState(() => _hint = '课程系统返回未登录/无权限页（/to-welcome）：请返回并点击“重新登录教务”；若刚重登仍如此，可能是学校系统正在维护');
      return;
    }
    final onGcourse = GradLoginMatcher.isGcourseHost(url);
    final onYjsgl = host == GradEasUrls.hostOf(GradEasUrls.yjsglBase);
    if (!onGcourse && !onYjsgl) {
      setState(() => _hint = '正在完成校内 VPN 跳转，若出现登录页请完成认证…');
      return;
    }
    if (!onGcourse) {
      // yjsgl 需要先桥接到 gcourse；若完成登录后落在其他页面，重新访问桥接入口一次
      final entryPath = widget.mode == 'timetable'
          ? GradEasUrls.yjsglTimetableEntry.toLowerCase()
          : GradEasUrls.yjsglGradeEntry.toLowerCase();
      if (!path.contains(entryPath) && !_relaunchedEntry) {
        _relaunchedEntry = true;
        _controller.loadRequest(Uri.parse(_initialUrl));
        return;
      }
      setState(() => _hint = '已进入研究生系统，正在跳转课程系统…');
      _attempts++;
      if (_attempts <= 6) {
        Future.delayed(const Duration(seconds: 1), () async {
          if (!mounted || _done) return;
          final latest = (await _controller.currentUrl()) ?? url;
          if (mounted && !_done) _onPageEnd(latest);
        });
      }
      return;
    }
    setState(() {
      _fetching = true;
      _hint = widget.mode == 'timetable' ? '已进入研究生课程系统，正在读取个人课表…' : '已进入研究生课程系统，正在提取成绩表…';
    });
    try {
      if (widget.mode == 'timetable') {
        final endpoint = _timetableEndpoint();
        final script = '(function(){'
            '  var xhr = new XMLHttpRequest();'
            '  xhr.open("GET", ${_jsString(endpoint)}, false);'
            '  xhr.setRequestHeader("X-Requested-With", "XMLHttpRequest");'
            '  xhr.setRequestHeader("Accept", "application/json, text/plain, */*");'
            '  xhr.send(null);'
            '  return JSON.stringify({ status: xhr.status, body: xhr.responseText || "" });'
            '})()';
        final raw = await _controller.runJavaScriptReturningResult(script);
        final decoded = _decodeJsResult(raw);
        var obj = _tryDecodeJsonObject(decoded);
        if (obj == null) {
          obj = _tryDecodeJsonObject(_decodeJsResult(decoded));
        }
        if (obj != null && (obj['status'] == 200 || obj['status'] == '200')) {
          final body = (obj['body'] ?? '').toString();
          if (body.trim().length > 2) {
            _done = true;
            if (mounted) Navigator.of(context).pop<String>(body);
            return;
          }
        }
        if (!mounted) return;
        setState(() {
          _fetching = false;
          _hint = '课程系统页面加载中，请稍候或点击右上角“重试”…';
        });
      } else {
        final xh = widget.studentId.trim();
        final endpoint = xh.length >= 4
            ? '${GradEasUrls.gcourseGradePage}?xh=${Uri.encodeQueryComponent(xh)}'
            : GradEasUrls.gcourseGradePage;
        final script = '(function(){'
            '  var chunks = [];'
            '  try { chunks.push(document.documentElement.outerHTML); } catch(e){}'
            '  try {'
            '    var xhr = new XMLHttpRequest();'
            '    xhr.open("GET", ${_jsString(endpoint)}, false);'
            '    xhr.send(null);'
            '    if (xhr.status === 200 && xhr.responseText) chunks.push(xhr.responseText);'
            '  } catch(e){}'
            '  return chunks.join("\\n<!--FRAME-->\\n");'
            '})()';
        final raw = await _controller.runJavaScriptReturningResult(script);
        final text = _decodeJsResult(raw);
        if (text.trim().length > 40) {
          _done = true;
          if (mounted) Navigator.of(context).pop<String>(text);
          return;
        }
        if (!mounted) return;
        setState(() {
          _fetching = false;
          _hint = '暂未读取到成绩表，可点击右上角“重试”或手动点开成绩菜单后重试';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _fetching = false;
        _hint = '正在等待课程系统会话就绪，可点击右上角“重试”…';
      });
    }
  }

  String _jsString(String s) => '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';

  String _decodeJsResult(Object? raw) {
    if (raw == null) return '';
    var s = raw.toString();
    if (s.startsWith('"') && s.endsWith('"')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is String) return decoded;
      } catch (_) {
      }
    }
    return s;
  }

  Map<String, dynamic>? _tryDecodeJsonObject(String s) {
    try {
      final v = jsonDecode(s);
      if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
    } catch (_) {
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: widget.mode == 'timetable' ? '网页通道同步课表' : '网页通道读取成绩',
        leading: hitBackButton(context),
        actions: [
          IconButton(
            tooltip: '重试读取',
            onPressed: () async {
              final url = await _controller.currentUrl();
              if (url != null && url.isNotEmpty) {
                _onPageEnd(url);
              } else {
                _controller.reload();
              }
            },
            icon: const GlyphIcon(AppGlyphs.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: colorScheme.primary.withValues(alpha: 0.10),
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 10),
            child: Text(
              _hint,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.primary, height: 1.45),
            ),
          ),
          Expanded(
            child: WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
