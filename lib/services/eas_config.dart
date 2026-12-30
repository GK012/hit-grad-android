/// GradEasConfig — 哈工大本部研究生双教务系统 URL 与认证常量（已对齐鸿蒙 v1.4.1 HTTPS VPN）。
class GradEasUrls {
  static const portalBase = 'https://i-hit-edu-cn.vpn.hit.edu.cn:1080';
  static const portalHome = '$portalBase/portal/home/';

  static const yjsglBase = 'https://yjsgl-hit-edu-cn.vpn.hit.edu.cn:1080';
  static const yjsglCasLogin = '$yjsglBase/common/casLogin';
  static const yjsglIndex = '$yjsglBase/xs/index';
  static const yjsglProfilePath = '/yjsgl/common/getXsJbxx?sf_request_type=ajax';
  static const yjsglSemesterPath = '/yjsgl/common/getSemester';
  static const yjsglTimetableEntry = '/yjsgl/outInterface/grkb';
  static const yjsglGradeEntry = '/yjsgl/outInterface/cjcx';

  static const gcourseBase = 'https://gcourse-hit-edu-cn.vpn.hit.edu.cn:1080';
  static const gcourseTimetableCurrent = '/kbgl/queryXsckcb';
  static const gcourseTimetableHistory = '/kbgl/queryXsckcbyy';
  static const gcourseTimetableReferer = '/kbgl/queryxskbxsy';
  static const gcourseGradePage = '/xscjb/queryXscjbByXh';
  static const gcourseClassroomPage = '$yjsglBase/yjsgl/outInterface/cdkb';

  static const desktopUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15';

  /// 将校方历史返回或旧重定向中的 http://*.vpn.hit.edu.cn:1080 自动升级为 https://，避免 Nginx 400。
  static String secureBenbuVpnUrl(String url) {
    if (RegExp(r'^http://[a-z0-9-]+\.vpn\.hit\.edu\.cn:1080(?:[/?#;]|$)', caseSensitive: false)
        .hasMatch(url)) {
      return 'https://${url.substring('http://'.length)}';
    }
    return url;
  }

  static bool isBenbuGradHost(String url) {
    final normalized = secureBenbuVpnUrl(url);
    return normalized.startsWith('$yjsglBase/') ||
        normalized == yjsglBase ||
        normalized.startsWith('$gcourseBase/') ||
        normalized == gcourseBase ||
        normalized.startsWith('$portalBase/') ||
        normalized == portalBase;
  }

  static String hostOf(String url) {
    final clean = url.split('#')[0].split('?')[0];
    final m = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://([^/:?#]+)').firstMatch(clean);
    return m == null ? '' : m.group(1)!.toLowerCase();
  }

  static String pathOf(String url) {
    final clean = url.split('#')[0].split('?')[0];
    final m = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').firstMatch(clean);
    if (m == null) return clean.toLowerCase();
    final rest = clean.substring(m.group(0)!.length);
    final slash = rest.indexOf('/');
    return slash < 0 ? '' : rest.substring(slash).toLowerCase();
  }
}

/// 登录状态机 URL 分类器（兼容 VPN 代理域名与校内直连域名、SPA 门户子路径）。
class GradLoginMatcher {
  static bool isAuthPage(String url) {
    final host = GradEasUrls.hostOf(url);
    final path = GradEasUrls.pathOf(url);
    if (path.contains('/authserver/login') ||
        path.contains('/authserver/reauthcheck/') ||
        path.contains('/cas/login') ||
        path.contains('/wengine-vpn/login') ||
        path.contains('/controller/v1/public/verify')) {
      return true;
    }
    if ((host == 'ids.hit.edu.cn' || host.startsWith('ids-hit-edu-cn.')) &&
        path.contains('login')) {
      return true;
    }
    return false;
  }

  static bool isPortalHost(String url) {
    final host = GradEasUrls.hostOf(url);
    return host == GradEasUrls.hostOf(GradEasUrls.portalBase) || host == 'i.hit.edu.cn';
  }

  /// 门户登录成功后的着陆页（兼容 /portal、/portal/home、/portal/home/*、/portal/index*、/ 等 SPA 路由）。
  static bool isPortalHome(String url) {
    if (!isPortalHost(url)) return false;
    final path = GradEasUrls.pathOf(url).replaceAll(RegExp(r'/+$'), '');
    if (path.contains('login') ||
        path.contains('logout') ||
        path.contains('auth') ||
        path.contains('error') ||
        path.contains('verify')) {
      return false;
    }
    return path.isEmpty ||
        path == '/portal' ||
        path.startsWith('/portal/') ||
        path == '/home' ||
        path.startsWith('/home/') ||
        path.startsWith('/index');
  }

  static bool isYjsglReadyPage(String url) {
    final host = GradEasUrls.hostOf(url);
    final path = GradEasUrls.pathOf(url);
    if (host != GradEasUrls.hostOf(GradEasUrls.yjsglBase) && host != 'yjsgl.hit.edu.cn') {
      return false;
    }
    return path.contains('/xs/index') ||
        (path.length > 1 && !path.contains('login') && !path.contains('logout'));
  }

  static bool isGcourseHost(String url) {
    final host = GradEasUrls.hostOf(url);
    return host == GradEasUrls.hostOf(GradEasUrls.gcourseBase) || host == 'gcourse.hit.edu.cn';
  }
}
