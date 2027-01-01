import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/demo_data.dart';
import '../data/models.dart';
import 'eas_config.dart';

class GradEasErrorKind {
  static const gcourseBridgeNeeded = 'GCOURSE_BRIDGE_NEEDED';
  static const yjsglExpired = 'YJSGL_EXPIRED';
  static const network = 'NETWORK';
  static const parse = 'PARSE';
}

class GradEasError implements Exception {
  GradEasError(this.kind, this.message);
  final String kind;
  final String message;

  @override
  String toString() => message;
}

class GradProfileInfo {
  String studentId = '';
  String studentName = '';
  bool valid = false;
}

class GradGradeSummary {
  int totalCourses = 0;
  double totalCredits = 0;
  double weightedAvg = 0;
  double weightedGpa = 0;
}

class _HttpResp {
  _HttpResp(this.statusCode, this.body, this.location, this.setCookies);
  int statusCode;
  String body;
  String location;
  String setCookies;
}

const _days = ['MON', 'TUES', 'WED', 'THUR', 'FRI', 'SAT', 'SUN'];
const _seasons = ['秋', '春', '夏', '冬'];
const _ordinals = ['一', '二', '三', '四'];
const _appScopedCookies = {
  'jsessionid',
  'session',
  'phpsessid',
  'asp.net_sessionid',
  'route',
  'serverid',
};
const _cookieAttrs = {
  'path',
  'domain',
  'expires',
  'max-age',
  'samesite',
  'secure',
  'httponly',
  'priority',
  'partitioned',
};

class GradHttpClient {
  static Future<_HttpResp> request(
    String url,
    String method,
    Map<String, String> headers, [
    String body = '',
    int timeoutMs = 20000,
  ]) async {
    final client = http.Client();
    try {
      final safeUrl = GradEasUrls.secureBenbuVpnUrl(url);
      final req = http.Request(method, Uri.parse(safeUrl));
      req.followRedirects = false;
      req.headers.addAll(headers);
      if (body.isNotEmpty) req.body = body;
      final streamed = await client.send(req).timeout(Duration(milliseconds: timeoutMs));
      final bytes = await streamed.stream.toBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      final rawLocation = streamed.headers['location'] ?? '';
      return _HttpResp(
        streamed.statusCode,
        text,
        GradEasUrls.secureBenbuVpnUrl(rawLocation),
        streamed.headers['set-cookie'] ?? '',
      );
    } catch (_) {
      return _HttpResp(0, '', '', '');
    } finally {
      client.close();
    }
  }

  static Map<String, String> parseCookieHeader(String header) {
    final out = <String, String>{};
    if (header.trim().isEmpty) return out;
    for (final seg in header.split(';')) {
      final s = seg.trim();
      if (s.isEmpty) continue;
      final eq = s.indexOf('=');
      if (eq <= 0) continue;
      final k = s.substring(0, eq).trim();
      final v = s.substring(eq + 1).trim();
      if (k.isEmpty || v.isEmpty || _cookieAttrs.contains(k.toLowerCase())) continue;
      if (!out.containsKey(k)) out[k] = v;
    }
    return out;
  }

  static void mergeSetCookie(Map<String, String> target, String raw) {
    if (raw.trim().isEmpty) return;
    final lines = raw.split(RegExp(r'\r?\n|,(?=\s*[A-Za-z0-9_\-]+=)'));
    for (final lineRaw in lines) {
      final line = lineRaw.trim();
      if (line.isEmpty) continue;
      if (line.contains('\t')) {
        final cols = line.split('\t');
        if (cols.length >= 7) {
          final name = cols[5].trim();
          final val = cols[6].trim();
          if (name.isNotEmpty && val.isNotEmpty) target[name] = val;
        }
        continue;
      }
      final firstSeg = line.split(';').first.trim();
      final eq = firstSeg.indexOf('=');
      if (eq <= 0) continue;
      final name = firstSeg.substring(0, eq).trim();
      final val = firstSeg.substring(eq + 1).trim();
      if (name.isNotEmpty && val.isNotEmpty && !_cookieAttrs.contains(name.toLowerCase())) {
        target[name] = val;
      }
    }
  }

  static Map<String, String> extractGatewayCookies(Map<String, String> source) {
    final out = <String, String>{};
    source.forEach((key, value) {
      if (key.trim().isNotEmpty &&
          value.trim().isNotEmpty &&
          !_appScopedCookies.contains(key.toLowerCase())) {
        out[key] = value;
      }
    });
    return out;
  }

  static bool isVpnVerifyBounce(_HttpResp resp) {
    if (resp.statusCode >= 300 && resp.statusCode < 400) {
      final loc = resp.location.trim();
      if (RegExp(r'^https?://(?:ivpn|vpn)\.hit\.edu\.cn(?::\d+)?/controller/v1/public/verify(?:[/?#]|$)',
              caseSensitive: false)
          .hasMatch(loc)) {
        return true;
      }
      if (RegExp(r'^https?://(?:ivpn|vpn)\.hit\.edu\.cn(?::\d+)?/portal/shortcut',
              caseSensitive: false)
          .hasMatch(loc)) {
        return true;
      }
    }
    if (resp.statusCode == 200) {
      final html = resp.body;
      if (RegExp(r'/old/jssdk/shortcut_api\.js', caseSensitive: false).hasMatch(html) &&
          RegExp(r'/old/shortcut_main\.js', caseSensitive: false).hasMatch(html)) {
        return true;
      }
      if (RegExp(r'https?://(?:ivpn|vpn)\.hit\.edu\.cn(?::\d+)?/controller/v1/public/verify',
                  caseSensitive: false)
              .hasMatch(html) &&
          RegExp(r'location\s*\.\s*(?:replace|assign|href)', caseSensitive: false).hasMatch(html)) {
        return true;
      }
    }
    return false;
  }

  static bool isGcourseNoAuthPage(_HttpResp resp) {
    if (resp.statusCode >= 300 && resp.statusCode < 400) {
      if (resp.location.trim().toLowerCase().contains('/to-welcome')) return true;
    }
    if (resp.statusCode == 200) {
      if (resp.body.contains('没有参与研究生教学工作') || resp.body.contains('/to-welcome')) {
        return true;
      }
    }
    return false;
  }

  static bool isCasAuthExpired(_HttpResp resp) {
    if (resp.statusCode == 401) return true;
    if (resp.statusCode >= 300 && resp.statusCode < 400) {
      final loc = resp.location.trim();
      if (RegExp(
              r'^https?://(?:ids\.hit\.edu\.cn|ids-hit-edu-cn\.vpn\.hit\.edu\.cn(?::\d+)?)/authserver/login(?:[/?#;]|$)',
              caseSensitive: false)
          .hasMatch(loc)) {
        return true;
      }
      if (RegExp(r'^https?://(?:ivpn|vpn)\.hit\.edu\.cn(?::\d+)?/.*(?:login|auth)', caseSensitive: false)
          .hasMatch(loc)) {
        return true;
      }
      var path = loc;
      if (loc.startsWith('${GradEasUrls.yjsglBase}/')) {
        path = loc.substring(GradEasUrls.yjsglBase.length);
      } else if (loc.startsWith('${GradEasUrls.gcourseBase}/')) {
        path = loc.substring(GradEasUrls.gcourseBase.length);
      }
      if (RegExp(r'^/(?:yjsgl/)?(?:common/(?:login|casLogin)|xs/login|authserver/login)(?:[/?#;]|$)',
              caseSensitive: false)
          .hasMatch(path)) {
        return true;
      }
    }
    if (resp.statusCode == 200) {
      final body = resp.body.trim();
      if (body.startsWith('{')) {
        try {
          final obj = jsonDecode(body);
          if (obj is Map) {
            final code = (obj['code'] ?? obj['status'] ?? '').toString();
            final msg = (obj['msg'] ?? obj['message'] ?? obj['errorMsg'] ?? '').toString();
            if (code == '401' ||
                RegExp(r'^(?:UNAUTHORIZED|LOGIN_EXPIRED|NOT_LOGIN)$', caseSensitive: false).hasMatch(code)) {
              return true;
            }
            if (RegExp(r'未登[录陆]|请(?:先|重新)登[录陆]|会话(?:已)?(?:失效|过期|超时)|身份(?:已)?失效').hasMatch(msg)) {
              return true;
            }
          }
        } catch (_) {
        }
        return false;
      }
      if (RegExp(r'''<input\b[^>]*(?:type\s*=\s*["']?password\b|name\s*=\s*["']?(?:password|mm)\b)''',
              caseSensitive: false)
          .hasMatch(body)) {
        return true;
      }
      if (RegExp(r'''<form\b[^>]*action\s*=\s*["'][^"']*(?:authserver/login|common/login)''',
              caseSensitive: false)
          .hasMatch(body)) {
        return true;
      }
    }
    return false;
  }
}

class GradEasService {
  static Future<GradProfileInfo> verifyYjsglProfile(
    Map<String, String> yjsglCookies, {
    int timeoutMs = 15000,
  }) async {
    final headers = _yjsglHeaders(true, yjsglCookies);
    final resp = await GradHttpClient.request(
      '${GradEasUrls.yjsglBase}${GradEasUrls.yjsglProfilePath}',
      'POST',
      headers,
      '',
      timeoutMs,
    );
    final info = parseProfile(resp);
    if (info.valid) {
      GradHttpClient.mergeSetCookie(yjsglCookies, resp.setCookies);
    }
    return info;
  }

  static GradProfileInfo parseProfile(_HttpResp resp) {
    final info = GradProfileInfo();
    if (resp.statusCode != 200) return info;
    try {
      final root = jsonDecode(resp.body);
      if (root is! Map || root['isSuccess'] != true) return info;
      final mod = root['module'];
      final data = mod is Map ? mod['data'] : null;
      if (data is Map) {
        final xh = (data['XH'] ?? '').toString().trim();
        final xm = (data['XM'] ?? '').toString().trim();
        if (RegExp(r'^[A-Za-z0-9-]{4,32}$').hasMatch(xh)) {
          info
            ..studentId = xh
            ..studentName = xm
            ..valid = true;
        }
      }
    } catch (_) {
    }
    return info;
  }

  static Future<List<GradTerm>> fetchTerms(GradSession session) async {
    if (session.demoMode) return GradDemoData.createDemoTerms();
    final headers = _yjsglHeaders(true, session.yjsglCookies);
    final resp = await GradHttpClient.request(
      '${GradEasUrls.yjsglBase}${GradEasUrls.yjsglSemesterPath}',
      'POST',
      headers,
      '',
      20000,
    );
    if (resp.statusCode == 0) {
      throw GradEasError(GradEasErrorKind.network, '无法连接研究生管理系统，请检查网络');
    }
    if (GradHttpClient.isCasAuthExpired(resp) || GradHttpClient.isVpnVerifyBounce(resp)) {
      throw GradEasError(GradEasErrorKind.yjsglExpired, '研究生系统会话已过期，请重新登录');
    }
    GradHttpClient.mergeSetCookie(session.yjsglCookies, resp.setCookies);
    final portalTerms = resp.statusCode == 200 ? parseTermsJson(resp.body) : <GradTerm>[];
    if (portalTerms.length > 1 && portalTerms.any((t) => t.isCurrent)) {
      return portalTerms;
    }
    if (portalTerms.isEmpty) {
      final profileCheck = await verifyYjsglProfile(session.yjsglCookies, timeoutMs: 10000);
      if (!profileCheck.valid) {
        throw GradEasError(GradEasErrorKind.yjsglExpired, '研究生系统登录已过期，请重新登录');
      }
    }

    if (session.hasGcourseSession()) {
      try {
        final directPage = await _requestGcourse(
            GradEasUrls.gcourseTimetableReferer, session.gcourseCookies, false, '');
        if (directPage.statusCode == 200 &&
            !GradHttpClient.isVpnVerifyBounce(directPage) &&
            !GradHttpClient.isCasAuthExpired(directPage) &&
            !GradHttpClient.isGcourseNoAuthPage(directPage)) {
          final directTerms = parseTermsFromSelect(directPage.body, 'xnxq');
          if (directTerms.isNotEmpty) {
            return _mergePortalAndHtmlTerms(portalTerms, directTerms);
          }
        }
      } catch (_) {
      }
    }

    try {
      final html = await openGcourseEntry(session, GradEasUrls.yjsglTimetableEntry);
      final htmlTerms = parseTermsFromSelect(html, 'xnxq');
      if (htmlTerms.isNotEmpty) {
        return _mergePortalAndHtmlTerms(portalTerms, htmlTerms);
      }
    } on GradEasError catch (e) {
      if (portalTerms.isNotEmpty) return portalTerms;
      throw GradEasError(e.kind, e.message);
    }
    if (portalTerms.isNotEmpty) return portalTerms;
    throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded,
        '未自动获取到学期列表（可能为教务会话刷新或系统维护），请尝试网页通道或重新登录');
  }

  static List<GradTerm> _mergePortalAndHtmlTerms(List<GradTerm> portalTerms, List<GradTerm> htmlTerms) {
    final officialCurrent = portalTerms.where((t) => t.isCurrent).toList();
    for (final ht in htmlTerms) {
      if (officialCurrent.isNotEmpty) {
        ht.isCurrent = ht.getCode() == officialCurrent.first.getCode();
      }
    }
    for (final pt in portalTerms) {
      if (!htmlTerms.any((ht) => ht.getCode() == pt.getCode())) {
        htmlTerms.add(pt);
      }
    }
    if (htmlTerms.length == 1) htmlTerms[0].isCurrent = true;
    return htmlTerms;
  }

  static Future<List<GradCourse>> fetchTimetable(GradSession session, GradTerm term) async {
    if (session.demoMode) return GradDemoData.createDemoCourses();
    final xh = await _ensureStudentId(session);
    final path = '${term.isCurrent ? GradEasUrls.gcourseTimetableCurrent : GradEasUrls.gcourseTimetableHistory}'
        '?xh=${Uri.encodeQueryComponent(xh)}'
        '&xnxq=${Uri.encodeQueryComponent(term.getCode())}'
        '${term.isCurrent ? '&ys=1' : ''}';

    if (session.hasGcourseSession()) {
      final directResp = await _requestGcourse(
          path, session.gcourseCookies, true, GradEasUrls.gcourseTimetableReferer);
      if (directResp.statusCode == 200 &&
          !GradHttpClient.isVpnVerifyBounce(directResp) &&
          !GradHttpClient.isCasAuthExpired(directResp)) {
        try {
          return parseTimetableJson(directResp.body);
        } catch (_) {
        }
      }
    }

    await openGcourseEntry(session, GradEasUrls.yjsglTimetableEntry);
    final resp = await _requestGcourse(
        path, session.gcourseCookies, true, GradEasUrls.gcourseTimetableReferer);
    if (resp.statusCode == 0) {
      throw GradEasError(GradEasErrorKind.network, '研究生课程系统连接失败，请检查网络');
    }
    if (GradHttpClient.isVpnVerifyBounce(resp)) {
      throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '需要通过网页通道同步课程系统凭据');
    }
    if (GradHttpClient.isCasAuthExpired(resp)) {
      throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '课程系统会话需刷新，正在切换网页通道');
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw GradEasError(GradEasErrorKind.network, '课程系统暂时无法访问（HTTP ${resp.statusCode}）');
    }
    return parseTimetableJson(resp.body);
  }

  static Future<GradGradeResult> fetchGrades(GradSession session, [GradTerm? term]) async {
    if (session.demoMode) return GradDemoData.createDemoGrades();
    final xh = await _ensureStudentId(session);
    final query = '?xh=${Uri.encodeQueryComponent(xh)}';
    var html = '';

    if (session.hasGcourseSession()) {
      final directResp = await _requestGcourse(
          '${GradEasUrls.gcourseGradePage}$query',
          session.gcourseCookies,
          false,
          GradEasUrls.gcourseGradePage);
      if (directResp.statusCode == 200 &&
          !GradHttpClient.isVpnVerifyBounce(directResp) &&
          !GradHttpClient.isCasAuthExpired(directResp)) {
        final directParsed = parseGradesHtml(directResp.body);
        if (directParsed != null &&
            (directParsed.isNotEmpty || hasExplicitEmptyGradeNotice(directResp.body))) {
          html = directResp.body;
        }
      }
    }

    if (html.isEmpty) {
      final entryBody = await openGcourseEntry(session, '${GradEasUrls.yjsglGradeEntry}$query');
      final entryParsed = parseGradesHtml(entryBody);
      if (entryParsed != null &&
          (entryParsed.isNotEmpty || hasExplicitEmptyGradeNotice(entryBody))) {
        html = entryBody;
      } else {
        final resp = await _requestGcourse(
            '${GradEasUrls.gcourseGradePage}$query',
            session.gcourseCookies,
            false,
            GradEasUrls.gcourseGradePage);
        if (resp.statusCode == 0) {
          throw GradEasError(GradEasErrorKind.network, '成绩系统连接失败，请检查网络');
        }
        if (GradHttpClient.isVpnVerifyBounce(resp) || GradHttpClient.isCasAuthExpired(resp)) {
          throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '需要通过网页通道同步成绩系统凭据');
        }
        html = resp.body;
      }
    }

    final parsed = parseGradesHtml(html);
    if (parsed == null || (parsed.isEmpty && !hasExplicitEmptyGradeNotice(html))) {
      throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '正在通过网页通道读取成绩表');
    }
    final result = GradGradeResult()
      ..fetchedAt = DateTime.now().millisecondsSinceEpoch;
    if (term == null || (parsed.isNotEmpty && parsed.every((g) => g.termName.isEmpty))) {
      result
        ..includesAllTerms = true
        ..items = parsed;
      return result;
    }
    final filtered = <GradGradeItem>[];
    final shortYear = term.yearCode.length >= 4 ? term.yearCode.substring(0, 4) : term.yearCode;
    for (final item in parsed) {
      final code = normalizeGradeTerm(item.termName);
      if (code == term.getCode() || (shortYear.isNotEmpty && code == '$shortYear${term.termCode}')) {
        filtered.add(item);
      }
    }
    result
      ..includesAllTerms = false
      ..items = filtered;
    return result;
  }

  static Future<String> openGcourseEntry(GradSession session, String entryPath) async {
    final portalHeaders = _yjsglHeaders(false, session.yjsglCookies);
    var resp = await GradHttpClient.request(
      '${GradEasUrls.yjsglBase}$entryPath',
      'GET',
      portalHeaders,
      '',
      20000,
    );
    if (resp.statusCode == 0) {
      throw GradEasError(GradEasErrorKind.network, '研究生系统连接失败，请检查网络');
    }
    if (GradHttpClient.isCasAuthExpired(resp)) {
      throw GradEasError(GradEasErrorKind.yjsglExpired, '研究生系统登录已过期，请重新登录');
    }
    if (GradHttpClient.isVpnVerifyBounce(resp)) {
      throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, 'VPN 网关需要网页校验以连接课程系统');
    }
    GradHttpClient.mergeSetCookie(session.yjsglCookies, resp.setCookies);

    final gcourseCookies = GradHttpClient.extractGatewayCookies(session.gcourseCookies);
    final yjsglGateway = GradHttpClient.extractGatewayCookies(session.yjsglCookies);
    gcourseCookies.addAll(yjsglGateway);

    var currentBase = GradEasUrls.yjsglBase;
    final deadline = DateTime.now().millisecondsSinceEpoch + 20000;

    for (var hop = 0; hop < 8; hop++) {
      if (hop > 0) {
        if (GradHttpClient.isVpnVerifyBounce(resp)) {
          throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '课程系统需要完成 VPN 网关验证');
        }
        if (GradHttpClient.isCasAuthExpired(resp)) {
          throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '课程系统票据已过期，需通过网页桥接刷新');
        }
        if (GradHttpClient.isGcourseNoAuthPage(resp)) {
          throw GradEasError(GradEasErrorKind.yjsglExpired,
              '课程系统返回未登录/无教学身份页（/to-welcome），请重新登录教务（若重登后仍提示则可能为教务系统夜间维护）');
        }
      }

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (currentBase != GradEasUrls.gcourseBase) {
          final jsTarget = GradEasUrls.secureBenbuVpnUrl(_extractHtmlRedirect(resp.body));
          if (jsTarget.startsWith('${GradEasUrls.gcourseBase}/')) {
            currentBase = GradEasUrls.gcourseBase;
            final remain = deadline - DateTime.now().millisecondsSinceEpoch;
            if (remain <= 0) break;
            final nextHeaders = _gcourseHeaders(false, gcourseCookies, '');
            resp = await GradHttpClient.request(jsTarget, 'GET', nextHeaders, '', remain);
            GradHttpClient.mergeSetCookie(gcourseCookies, resp.setCookies);
            continue;
          }
          throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '未能自动跳转至研究生课程系统');
        }
        session.gcourseCookies = gcourseCookies;
        session.gcourseSyncedAtMs = DateTime.now().millisecondsSinceEpoch;
        return resp.body;
      }

      if (resp.statusCode < 300 || resp.statusCode >= 400) break;

      final loc = resp.location.trim();
      if (loc.isEmpty || RegExp(r'[\\\x00-\x20]').hasMatch(loc)) break;
      var nextUrl = '';
      if (loc.startsWith('${GradEasUrls.gcourseBase}/')) {
        currentBase = GradEasUrls.gcourseBase;
        nextUrl = loc;
      } else if (loc.startsWith('${GradEasUrls.yjsglBase}/')) {
        currentBase = GradEasUrls.yjsglBase;
        nextUrl = loc;
      } else if (RegExp(r'^/(?![/\\])').hasMatch(loc)) {
        nextUrl = currentBase + loc;
      } else {
        break;
      }

      final remaining = deadline - DateTime.now().millisecondsSinceEpoch;
      if (remaining <= 0) break;
      final nextCookies =
          currentBase == GradEasUrls.gcourseBase ? gcourseCookies : session.yjsglCookies;
      final nextHeaders = currentBase == GradEasUrls.gcourseBase
          ? _gcourseHeaders(false, nextCookies, '')
          : _yjsglHeaders(false, nextCookies);
      resp = await GradHttpClient.request(nextUrl, 'GET', nextHeaders, '', remaining);
      if (currentBase == GradEasUrls.gcourseBase) {
        GradHttpClient.mergeSetCookie(gcourseCookies, resp.setCookies);
      } else {
        GradHttpClient.mergeSetCookie(session.yjsglCookies, resp.setCookies);
      }
    }
    throw GradEasError(GradEasErrorKind.gcourseBridgeNeeded, '原生直连课程系统受限，请使用网页通道同步');
  }

  static Future<String> _ensureStudentId(GradSession session) async {
    if (session.studentId.trim().length >= 4) return session.studentId.trim();
    final profile = await verifyYjsglProfile(session.yjsglCookies);
    if (!profile.valid) {
      throw GradEasError(GradEasErrorKind.yjsglExpired, '研究生系统登录已过期，请重新登录');
    }
    session.studentId = profile.studentId;
    if (profile.studentName.isNotEmpty) session.studentName = profile.studentName;
    return profile.studentId;
  }

  static Future<_HttpResp> _requestGcourse(
      String path, Map<String, String> cookies, bool ajax, String refererPath) async {
    final headers = _gcourseHeaders(ajax, cookies, refererPath);
    final resp = await GradHttpClient.request(
      '${GradEasUrls.gcourseBase}$path',
      'GET',
      headers,
      '',
      20000,
    );
    GradHttpClient.mergeSetCookie(cookies, resp.setCookies);
    return resp;
  }

  static Map<String, String> _yjsglHeaders(bool ajaxPost, Map<String, String> cookies) {
    final h = <String, String>{
      'User-Agent': GradEasUrls.desktopUa,
      'Accept': ajaxPost ? 'application/json, text/plain, */*' : 'text/html,application/xhtml+xml,*/*',
      'Origin': GradEasUrls.yjsglBase,
      'Referer': GradEasUrls.yjsglIndex,
    };
    if (ajaxPost) {
      h['X-Requested-With'] = 'XMLHttpRequest';
      h['Content-Type'] = 'application/x-www-form-urlencoded; charset=UTF-8';
    }
    final ck = GradSession.buildCookieHeader(cookies);
    if (ck.isNotEmpty) h['Cookie'] = ck;
    return h;
  }

  static Map<String, String> _gcourseHeaders(
      bool ajax, Map<String, String> cookies, String refererPath) {
    final h = <String, String>{
      'User-Agent': GradEasUrls.desktopUa,
      'Accept': ajax ? 'application/json, text/plain, */*' : 'text/html,application/xhtml+xml,*/*',
    };
    if (ajax) h['X-Requested-With'] = 'XMLHttpRequest';
    if (refererPath.isNotEmpty) h['Referer'] = '${GradEasUrls.gcourseBase}$refererPath';
    final ck = GradSession.buildCookieHeader(cookies);
    if (ck.isNotEmpty) h['Cookie'] = ck;
    return h;
  }

  static String _extractHtmlRedirect(String html) {
    final jsLoc = RegExp(
            r'''(?:window\.)?location(?:\.href)?\s*=\s*["'](https?://gcourse-hit-edu-cn\.vpn\.hit\.edu\.cn:1080/[^"']+)["']''',
            caseSensitive: false)
        .firstMatch(html);
    if (jsLoc != null) return jsLoc.group(1)!;
    final meta = RegExp(
            r'''<meta\b[^>]*content\s*=\s*["'][^"']*url\s*=\s*(https?://gcourse-hit-edu-cn\.vpn\.hit\.edu\.cn:1080/[^"';\s]+)''',
            caseSensitive: false)
        .firstMatch(html);
    return meta != null ? meta.group(1)! : '';
  }

  // ==================== 学期解析 ====================

  static List<GradTerm> parseTermsJson(String body) {
    final out = <String, GradTerm>{};
    try {
      _collectTerms(jsonDecode(body), out, 0);
    } catch (_) {
      return [];
    }
    final list = out.values.toList()
      ..sort((a, b) {
        if (a.isCurrent == b.isCurrent) return b.getCode().compareTo(a.getCode());
        return a.isCurrent ? -1 : 1;
      });
    return list;
  }

  static void _collectTerms(Object? val, Map<String, GradTerm> out, int depth) {
    if (val == null || depth > 6) return;
    if (val is List) {
      for (final item in val) {
        _collectTerms(item, out, depth + 1);
      }
      return;
    }
    if (val is! Map) return;
    if (val['isSuccess'] == false) return;
    final values = val.values.toList();
    var code = '';
    for (final v in values) {
      final s = v?.toString() ?? '';
      if (RegExp(r'^\d{4}-\d{4}[1-4]$').hasMatch(s)) {
        code = s;
        break;
      }
    }
    if (code.isNotEmpty) {
      final term = GradTerm()
        ..yearCode = code.substring(0, 9)
        ..termCode = code.substring(9);
      final seasonIdx = int.tryParse(term.termCode) != null ? int.parse(term.termCode) - 1 : -1;
      final seasonName = seasonIdx >= 0 && seasonIdx < _seasons.length ? _seasons[seasonIdx] : term.termCode;
      term.name = '${term.yearCode}学年 $seasonName季学期';
      final curStr = (val['current'] ?? val['isCurrent'] ?? '').toString().toLowerCase();
      term.isCurrent = curStr == 'true' ||
          curStr == '1' ||
          values.any((f) => f == true || (f is String && RegExp(r'当前|本学期').hasMatch(f)));
      if (!out.containsKey(code) || term.isCurrent) out[code] = term;
    }
    for (final v in values) {
      _collectTerms(v, out, depth + 1);
    }
  }

  static List<GradTerm> parseTermsFromSelect(String html, String selectName) {
    final selectRe = RegExp(
        '<select\\b[^>]*(?:name|id)\\s*=\\s*["\']?${RegExp.escape(selectName)}["\']?[^>]*>([\\s\\S]*?)</select>',
        caseSensitive: false);
    final selectMatch = selectRe.firstMatch(html);
    if (selectMatch == null) return [];
    final body = selectMatch.group(1)!;
    final out = <GradTerm>[];
    final seen = <String>{};
    for (final m in RegExp(r'<option\b([^>]*)>([\s\S]*?)</option>', caseSensitive: false).allMatches(body)) {
      final attrs = m.group(1)!;
      final label = decodeHtml(m.group(2)!.replaceAll(RegExp(r'<[^>]*>'), '')).trim();
      final valMatch = RegExp(r'''\bvalue\s*=\s*["']?([^"'\s>]+)''', caseSensitive: false).firstMatch(attrs);
      final code = valMatch != null ? valMatch.group(1)!.trim() : '';
      if (RegExp(r'^\d{4}-\d{4}[1-4]$').hasMatch(code) && seen.add(code)) {
        final t = GradTerm()
          ..yearCode = code.substring(0, 9)
          ..termCode = code.substring(9);
        final seasonIdx = int.parse(t.termCode) - 1;
        t.name = label.isNotEmpty
            ? label
            : '${t.yearCode}学年 ${seasonIdx >= 0 && seasonIdx < _seasons.length ? _seasons[seasonIdx] : ''}季学期';
        t.isCurrent = RegExp(r'\bselected\b', caseSensitive: false).hasMatch(attrs);
        out.add(t);
      }
    }
    return out;
  }

  // ==================== 课表解析 ====================

  static List<GradCourse> parseTimetableJson(String body) {
    dynamic raw;
    try {
      raw = jsonDecode(body);
    } catch (_) {
      throw GradEasError(GradEasErrorKind.parse, '课表数据格式无法识别，请稍后重试');
    }
    final rows = _extractTimetableRows(raw, 0);
    if (rows == null) {
      throw GradEasError(GradEasErrorKind.parse, '课表数据格式无法识别，请稍后重试');
    }
    final courses = <GradCourse>[];
    final colorMap = <String, int>{};
    var nextColor = 0;

    for (final rowRaw in rows) {
      if (rowRaw is! Map) continue;
      final row = rowRaw.map((k, v) => MapEntry(k.toString(), v));
      final period = _parsePeriod((row['JCMC'] ?? row['jcmc'] ?? '').toString());
      if (period.length != 2) continue;
      for (var d = 0; d < _days.length; d++) {
        final cell = (row[_days[d]] ?? row[_days[d].toLowerCase()] ?? '').toString();
        if (cell.trim().isEmpty) continue;
        final lines = cell.split(RegExp(r'<br\s*/?>', caseSensitive: false));
        for (final line in lines) {
          final content = decodeHtml(line.replaceAll(RegExp(r'<[^>]*>'), ''))
              .trim()
              .replaceAll('【', '[')
              .replaceAll('】', ']');
          if (content.isEmpty || RegExp(r'^(?:-|—|无|暂无)$').hasMatch(content)) continue;
          final parsed = _parseCourseLine(content, d + 1, period);
          for (final c in parsed) {
            if (!colorMap.containsKey(c.name)) {
              colorMap[c.name] = nextColor % 10;
              nextColor++;
            }
            c.colorIndex = colorMap[c.name]!;
            courses.add(c);
          }
        }
      }
    }
    return courses;
  }

  static List<dynamic>? _extractTimetableRows(dynamic val, int depth) {
    if (val == null || depth > 3) return null;
    if (val is List) return val;
    if (val is! Map) return null;
    for (final key in ['data', 'rows', 'content', 'result']) {
      final nested = val[key];
      if (nested != null) {
        final found = _extractTimetableRows(nested, depth + 1);
        if (found != null) return found;
      }
    }
    return null;
  }

  static List<String> _splitWithCapture(String input, RegExp re) {
    final parts = <String>[];
    var last = 0;
    for (final m in re.allMatches(input)) {
      parts.add(input.substring(last, m.start));
      if (m.groupCount >= 1) parts.add(m.group(1) ?? '');
      last = m.end;
    }
    parts.add(input.substring(last));
    return parts;
  }

  static List<GradCourse> _parseCourseLine(String lineInput, int day, List<int> period) {
    var line = lineInput;
    final clock = RegExp(r'\[(\d+\s*(?:[-,，]\s*\d+)?)\](?:\s*节)?\s*[^\[\]◇周]*$').firstMatch(line);
    if (line.contains('◇') && clock != null) {
      final displayed = _parsePeriod(clock.group(1)!);
      if (displayed.length == 2 && displayed[0] == period[0] && displayed[1] == period[1]) {
        line = line.substring(0, clock.start).trim();
      }
    }
    final open = line.indexOf('[');
    if (open <= 0) return [];
    final identity = line.substring(0, open).split('◇');
    final name = identity[0].trim();
    var teacher = identity.length > 1 ? identity[1].trim() : '';
    final tail = line.substring(open).split('◇');
    if (name.isEmpty) return [];
    final chunks = _splitWithCapture(tail[0], RegExp(r'\[([^\[\]]*周[^\[\]]*)\]'));
    if (chunks.length < 3) return [];
    final sharedRoom = tail.length > 1 ? tail[1].trim() : '';
    final out = <GradCourse>[];
    for (var i = 1; i < chunks.length; i += 2) {
      final remaining = (i + 1 < chunks.length ? chunks[i + 1] : '').trim();
      final last = i + 2 >= chunks.length;
      final commaIdx = remaining.lastIndexOf('，');
      final asciiIdx = remaining.lastIndexOf(',');
      final divider = last ? -1 : (commaIdx > asciiIdx ? commaIdx : asciiIdx);
      var location = (divider >= 0 ? remaining.substring(0, divider) : remaining).trim();
      if (location.isEmpty) location = sharedRoom;
      final meta = last ? RegExp(r'^(.*?)\[([^\[\]]+)\](?:[^[]*)$').firstMatch(location) : null;
      final course = GradCourse();
      if (meta != null) {
        location = meta.group(1)!.trim();
        final fields = meta.group(2)!.split(RegExp(r'[,，]'));
        for (final f in fields) {
          final val = f.trim();
          if (RegExp(r'必修|选修|限选|任选|学位|公共').hasMatch(val)) {
            course.courseProperty = val;
          } else if (teacher.isEmpty) {
            teacher = val;
          }
        }
      }
      final weeks = parseWeeks(chunks[i]);
      if (weeks.isEmpty) continue;
      course
        ..name = name
        ..teacher = teacher
        ..classroom = location
        ..dayOfWeek = day
        ..beginSection = period[0]
        ..sectionCount = period[1] - period[0] + 1
        ..weeks = weeks;
      out.add(course);
      if (divider >= 0) {
        final nextTeacher = remaining.substring(divider + 1).trim();
        if (nextTeacher.isNotEmpty) teacher = nextTeacher;
      }
    }
    return out;
  }

  static List<int> parseWeeks(String rawSpec) {
    final cleaned = rawSpec.replaceAll(RegExp(r'\s'), '');
    final oddOnly = cleaned.contains('单');
    final evenOnly = cleaned.contains('双');
    final parts = cleaned.replaceAll(RegExp(r'[单双周()（）]'), '').split(RegExp(r'[,，、]'));
    final set = <int>{};
    for (final part in parts) {
      final range = RegExp(r'^(\d{1,2})(?:[-~至到](\d{1,2}))?$').firstMatch(part.trim());
      if (range == null) continue;
      final start = int.parse(range.group(1)!);
      final end = range.group(2) != null ? int.parse(range.group(2)!) : start;
      for (var w = start; w <= end && w <= 34; w++) {
        if (w < 1) continue;
        if (oddOnly && w % 2 == 0) continue;
        if (evenOnly && w % 2 != 0) continue;
        set.add(w);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  static List<int> _parsePeriod(String raw) {
    final m = RegExp(r'^(?:第\s*)?(\d+)(?:\s*[-,，]\s*(\d+))?\s*节?$').firstMatch(raw.trim());
    if (m == null) return [];
    final first = int.parse(m.group(1)!);
    final last = m.group(2) != null ? int.parse(m.group(2)!) : first;
    if (first < 1 || last < first || last > 12) return [];
    return [first, last];
  }

  // ==================== 成绩解析与绩点计算 ====================

  static bool hasExplicitEmptyGradeNotice(String html) {
    final cleaned = html
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<[^>]*>'), ' ');
    return RegExp(r'暂无(?:成绩|数据|记录|已公布)|没有(?:符合|查询到|成绩|数据)|无成绩记录|查询结果为空')
        .hasMatch(cleaned);
  }

  static List<GradGradeItem>? parseGradesHtml(String html) {
    final sanitized = html
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
        .replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '');
    const scoreHeaders = [
      '最终成绩', '总成绩', '成绩', '总评成绩', '考核成绩', '考试成绩', '百分制成绩', '等级成绩', '总评', '分数',
    ];
    List<GradGradeItem>? best;
    for (final tableMatch in RegExp(r'<table\b[^>]*>([\s\S]*?)</table>', caseSensitive: false).allMatches(sanitized)) {
      final rows = _extractTableRows(tableMatch.group(1)!);
      var headers = <String>[];
      var nameIdx = -1;
      final items = <GradGradeItem>[];
      for (final rawCells in rows) {
        if (headers.isEmpty) {
          final normalized = rawCells.map((c) => c.replaceAll(RegExp(r'[\s:：]'), '')).toList();
          var courseIdx = normalized.indexOf('课程名称');
          if (courseIdx < 0) courseIdx = normalized.indexOf('课程名');
          final hasExactScore = scoreHeaders.any((k) => normalized.contains(k));
          if (courseIdx >= 0 && hasExactScore) {
            headers = normalized;
            nameIdx = courseIdx;
          }
          continue;
        }
        if (rawCells.length <= nameIdx) continue;
        final courseName = _exactCell(headers, rawCells, ['课程名称', '课程名']);
        if (courseName.isEmpty || courseName == '课程名称' || courseName == '课程名') continue;
        final item = GradGradeItem()
          ..courseName = courseName
          ..courseCode = _exactCell(headers, rawCells, ['课程代码', '课程号', '课程编号', '课号'])
          ..scoreText = _exactCell(headers, rawCells, scoreHeaders);
        final numMatch = RegExp(r'^(\d+(?:\.\d+)?)$').firstMatch(item.scoreText.trim());
        if (numMatch != null) {
          final numVal = double.tryParse(numMatch.group(1)!) ?? -1;
          item.numericScore = numVal >= 0 && numVal <= 100 ? numVal : -1;
        } else {
          item.numericScore = -1;
        }
        item
          ..termName = _exactCell(headers, rawCells, ['学年学期', '开课学期', '学期', '修读学期', '成绩学期', '获得成绩时间'])
          ..courseProperty = _exactCell(headers, rawCells, ['课程性质', '课程类别', '修读方式', '类别']);
        final creditRaw = _exactCell(headers, rawCells, ['学分', '课程学分']);
        final creditVal = double.tryParse(creditRaw) ?? 0;
        item.credit = creditVal > 0 ? creditVal : 0;
        items.add(item);
      }
      if (headers.isNotEmpty && (best == null || items.length > best.length)) {
        best = items;
      }
    }
    return best;
  }

  static String _exactCell(List<String> headers, List<String> values, List<String> names) {
    for (final n in names) {
      final idx = headers.indexOf(n);
      if (idx >= 0 && idx < values.length) return values[idx].trim();
    }
    return '';
  }

  static GradGradeSummary computeGradeSummary(List<GradGradeItem> items) {
    final summary = GradGradeSummary()..totalCourses = items.length;
    var totalCredits = 0.0;
    var numericCredits = 0.0;
    var weightedScoreSum = 0.0;
    var weightedGpaSum = 0.0;
    final passedSeen = <String>{};
    for (final g in items) {
      final scoreTrim = g.scoreText.trim();
      final failed = (g.numericScore >= 0 && g.numericScore < 60) ||
          scoreTrim.contains('不及格') ||
          scoreTrim.contains('不通过') ||
          scoreTrim == 'F';
      if (!failed && g.credit > 0) {
        final dedupKey = g.courseCode.trim().isNotEmpty
            ? g.courseCode.trim()
            : g.courseName.trim();
        if (dedupKey.isEmpty || passedSeen.add(dedupKey)) {
          totalCredits += g.credit;
        }
      }
      if (g.numericScore >= 0 && g.credit > 0) {
        numericCredits += g.credit;
        weightedScoreSum += g.numericScore * g.credit;
        weightedGpaSum += _scoreToGpa(g.numericScore) * g.credit;
      }
    }
    summary.totalCredits = (totalCredits * 10).round() / 10;
    if (numericCredits > 0) {
      summary.weightedAvg = ((weightedScoreSum / numericCredits) * 100).round() / 100;
      summary.weightedGpa = ((weightedGpaSum / numericCredits) * 100).round() / 100;
    }
    return summary;
  }

  /// 按课程性质分类统计已通过学分（去重同一学期同门课程，兼容百分制与五级制）
  static List<GradCreditBreakdownItem> computeCreditBreakdown(List<GradGradeItem> items) {
    const palette = <int>[
      0xFF0A4DA2,
      0xFF0F766E,
      0xFF7C3AED,
      0xFFD97706,
      0xFF0284C7,
      0xFFBE185D,
    ];
    final seen = <String>{};
    final map = <String, ({double credits, int courses})>{};
    for (final g in items) {
      if (g.credit <= 0) continue;
      final scoreTrim = g.scoreText.trim();
      final failed = (g.numericScore >= 0 && g.numericScore < 60) ||
          scoreTrim.contains('不及格') ||
          scoreTrim.contains('不通过') ||
          scoreTrim == 'F';
      if (failed) continue;
      final dedupKey = '${g.courseCode.isNotEmpty ? g.courseCode : g.courseName}@${g.termName}';
      if (!seen.add(dedupKey)) continue;
      final prop = g.courseProperty.trim().isNotEmpty ? g.courseProperty.trim() : '其他课程';
      final prev = map[prop];
      map[prop] = (
        credits: (prev?.credits ?? 0) + g.credit,
        courses: (prev?.courses ?? 0) + 1,
      );
    }
    final entries = map.entries.toList()..sort((a, b) => b.value.credits.compareTo(a.value.credits));
    return [
      for (var i = 0; i < entries.length; i++)
        GradCreditBreakdownItem(
          label: entries[i].key,
          credits: (entries[i].value.credits * 10).round() / 10,
          courses: entries[i].value.courses,
          colorValue: palette[i % palette.length],
        ),
    ];
  }

  /// 哈工大常用 4.0 制换算参考
  static double _scoreToGpa(double score) {
    if (score >= 90) return 4.0;
    if (score >= 85) return 3.7;
    if (score >= 82) return 3.3;
    if (score >= 78) return 3.0;
    if (score >= 75) return 2.7;
    if (score >= 72) return 2.3;
    if (score >= 68) return 2.0;
    if (score >= 64) return 1.5;
    if (score >= 60) return 1.0;
    return 0;
  }

  static String normalizeGradeTerm(String label) {
    final value = label
        .replaceAll(RegExp(r'[\s学年期]'), '')
        .replaceAll(RegExp(r'[—－–]'), '-')
        .replaceFirst(RegExp(r'^(\d{4})(?=\d{4}[1-4]$)'), r'$1-')
        .replaceAll('寒', '冬');
    final code = RegExp(r'^(\d{4}(?:-\d{4})?)([1-4])$').firstMatch(value);
    if (code != null) return '${code.group(1)}${code.group(2)}';
    final year = RegExp(r'^(\d{4}(?:-\d{4})?)').firstMatch(value);
    if (year == null) return '';
    var season = -1;
    for (var i = 0; i < _seasons.length; i++) {
      if (value.contains(_seasons[i])) {
        season = i;
        break;
      }
    }
    var ordinal = -1;
    for (var i = 0; i < _ordinals.length; i++) {
      if (value.contains('第${_ordinals[i]}')) {
        ordinal = i;
        break;
      }
    }
    final idx = season >= 0 ? season : ordinal;
    return idx < 0 ? '' : '${year.group(1)}${idx + 1}';
  }

  static List<List<String>> _extractTableRows(String tableHtml) {
    final out = <List<String>>[];
    for (final tr in RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false).allMatches(tableHtml)) {
      final cells = <String>[];
      for (final td in RegExp(r'<t[hd]\b[^>]*>([\s\S]*?)</t[hd]>', caseSensitive: false).allMatches(tr.group(1)!)) {
        cells.add(decodeHtml(td.group(1)!.replaceAll(RegExp(r'<[^>]*>'), '')).trim());
      }
      if (cells.isNotEmpty) out.add(cells);
    }
    return out;
  }

  static String decodeHtml(String raw) {
    return raw
        .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'&amp;', caseSensitive: false), '&')
        .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
        .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>')
        .replaceAll(RegExp(r'&quot;', caseSensitive: false), '"')
        .replaceAll(RegExp(r'''&#0?39;|&apos;''', caseSensitive: false), "'")
        .replaceAll(RegExp(r'\s+'), ' ');
  }
}
