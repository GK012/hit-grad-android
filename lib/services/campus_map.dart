import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class HitBuildingInfo {
  const HitBuildingInfo(
    this.id,
    this.name,
    this.campus,
    this.category,
    this.latitude,
    this.longitude,
    this.aliases,
  );

  final String id;
  final String name;
  final String campus;
  final String category;
  final double latitude;
  final double longitude;
  final List<String> aliases;
}

class HitCampusMap {
  static const double mainCampusLat = 45.7429;
  static const double mainCampusLng = 126.6326;

  static const buildings = <HitBuildingInfo>[
    HitBuildingInfo('zhengxin', '正心楼', '哈工大一校区', '公共教学楼', 45.7438, 126.6309, ['正心', '正心楼', 'zx']),
    HitBuildingInfo('chengyi', '诚意楼', '哈工大一校区', '公共教学楼', 45.7430, 126.6345, ['诚意', '诚意楼', 'cy']),
    HitBuildingInfo('zhizhi', '致知楼', '哈工大一校区', '公共教学楼', 45.7445, 126.6331, ['致知', '致知楼', 'zz']),
    HitBuildingInfo('gewu', '格物楼', '哈工大一校区', '教学科研楼', 45.7453, 126.6305, ['格物', '格物楼', 'gw']),
    HitBuildingInfo('mingde', '明德楼', '哈工大一校区', '教学科研楼', 45.7448, 126.6285, ['明德', '明德楼']),
    HitBuildingInfo('lixue', '理学楼', '哈工大一校区', '理学教学楼', 45.7440, 126.6272, ['理学', '理学楼']),
    HitBuildingInfo('dianji', '电机楼', '哈工大一校区', '电气/机电楼', 45.7460, 126.6328, ['电机', '电机楼']),
    HitBuildingInfo('zhulou', '一校区主楼', '哈工大一校区', '标志教学楼', 45.7465, 126.6342, ['一区主楼', '一校区主楼', '主楼']),
    HitBuildingInfo('xinjishu', '新技术楼', '哈工大一校区', '计算机/控制楼', 45.7421, 126.6318, ['新技术', '新技术楼']),
    HitBuildingInfo('zhizao', '制造楼', '哈工大一校区', '机电科研楼', 45.7471, 126.6312, ['制造楼', '制造']),
    HitBuildingInfo('jixie', '机械楼', '哈工大一校区', '机电教学楼', 45.7468, 126.6355, ['机械楼', '机械']),
    HitBuildingInfo('cailiao', '材料楼', '哈工大一校区', '材料科研楼', 45.7456, 126.6362, ['材料楼', '材料']),
    HitBuildingInfo('huodong', '学生活动中心', '哈工大一校区', '活动与报告厅', 45.7407, 126.6306, ['活动中心', '学生活动中心']),
    HitBuildingInfo('tiyuguan', '一校区体育馆', '哈工大一校区', '体育场馆', 45.7405, 126.6348, ['体育馆', '风雨操场', '体操房', '健身房', '游泳馆']),
    HitBuildingInfo('lib1', '一校区图书馆', '哈工大一校区', '图书馆', 45.7426, 126.6327, ['图书馆', '一区图书馆', '一校区图书馆']),
    HitBuildingInfo('dongli', '动力楼', '哈工大一校区', '能源科研楼', 45.7474, 126.6335, ['动力楼', '动力']),
    HitBuildingInfo('kexueyuan', '科学园', '哈工大科学园', '科研园区', 45.7368, 126.6362, ['科学园', '2H', '2E', '2F', '2G', '2A', '2B', '2C', '2D', '科创大厦', '航天馆']),
    HitBuildingInfo('erqu_zhulou', '二校区主楼', '哈工大二校区', '公共教学楼', 45.7524, 126.6801, ['二区主楼', '二校区主楼', '二区B', '二区A']),
    HitBuildingInfo('erqu_jiaotong', '二校区交通楼', '哈工大二校区', '交通学院楼', 45.7535, 126.6822, ['交通楼', '交通学院']),
    HitBuildingInfo('erqu_tumu', '二校区土木楼', '哈工大二校区', '土木学院楼', 45.7512, 126.6815, ['土木楼', '土木科研楼', '土木']),
    HitBuildingInfo('erqu_shizheng', '二校区市政环境楼', '哈工大二校区', '环境学院楼', 45.7506, 126.6788, ['市政楼', '环境楼', '市政环境']),
    HitBuildingInfo('erqu_lib', '二校区图书馆', '哈工大二校区', '图书馆', 45.7518, 126.6795, ['二区图书馆', '二校区图书馆']),
    HitBuildingInfo('tumu_jianzhu', '建筑与设计学院馆', '哈工大建筑馆', '建筑学院', 45.7559, 126.6384, ['建筑馆', '土木楼西大直街', '建筑学院']),
    HitBuildingInfo('guoji', '留学生教学楼', '哈工大一校区', '教学楼', 45.7442, 126.6338, ['留学生', '国际教育']),
  ];

  static HitBuildingInfo? matchBuilding(String classroom) {
    final raw = classroom.trim();
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    HitBuildingInfo? best;
    var bestLen = 0;
    for (final b in buildings) {
      for (final alias in b.aliases) {
        final a = alias.toLowerCase();
        if (lower.contains(a) && a.length > bestLen) {
          best = b;
          bestLen = a.length;
        }
      }
    }
    return best;
  }

  static String buildAmapWebUrl(HitBuildingInfo building, [String roomText = '']) {
    final label = roomText.trim().isNotEmpty ? '${building.name} (${roomText.trim()})' : building.name;
    return 'https://uri.amap.com/marker?position=${building.longitude.toStringAsFixed(6)},${building.latitude.toStringAsFixed(6)}'
        '&name=${Uri.encodeComponent(label)}&coordinate=gaode&callnative=1';
  }

  /// 拉起系统地图导航（iOS 优先 Apple Maps / 高德 iOS Scheme，Android 使用 geo URI），失败时降级高德网页地图。
  static Future<bool> openNavigation(HitBuildingInfo building, [String roomText = '']) async {
    final label = roomText.trim().isNotEmpty ? '${building.name} ${roomText.trim()}' : building.name;
    final lat = building.latitude.toStringAsFixed(6);
    final lng = building.longitude.toStringAsFixed(6);
    if (Platform.isIOS) {
      final iosAmap = Uri.parse(
        'iosamap://viewMap?sourceApplication=HITGrad&poiname=${Uri.encodeComponent(label)}&lat=$lat&lon=$lng&dev=0',
      );
      try {
        if (await canLaunchUrl(iosAmap) &&
            await launchUrl(iosAmap, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (_) {}
      final appleMaps = Uri.parse(
        'https://maps.apple.com/?ll=$lat,$lng&q=${Uri.encodeComponent(label)}',
      );
      try {
        if (await launchUrl(appleMaps, mode: LaunchMode.externalApplication)) return true;
      } catch (_) {}
    } else {
      final geo = Uri.parse('geo:$lat,$lng?q=${Uri.encodeComponent(label)}');
      try {
        if (await launchUrl(geo, mode: LaunchMode.externalApplication)) return true;
      } catch (_) {}
    }
    try {
      final web = Uri.parse(buildAmapWebUrl(building, roomText));
      return await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('hitgrad/native');

  static Future<String> getCookies(String url) async {
    try {
      final res = await _channel.invokeMethod<String>('getCookies', {'url': url});
      return res ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<bool> setCookie(String url, String cookie) async {
    try {
      final res = await _channel.invokeMethod<bool>('setCookie', {'url': url, 'cookie': cookie});
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearAllCookies() async {
    try {
      await _channel.invokeMethod('clearAllCookies');
    } catch (_) {
    }
  }

  static Future<Map<String, dynamic>> syncCalendar(String eventsJson, String timetableId) async {
    try {
      final res = await _channel.invokeMethod('syncCalendar', {
        'events': eventsJson,
        'timetableId': timetableId,
      });
      if (res is Map) return Map<String, dynamic>.from(res);
      return {'success': false, 'created': 0, 'message': '系统日历同步失败'};
    } catch (e) {
      return {'success': false, 'created': 0, 'message': '系统日历同步失败：$e'};
    }
  }

  static Future<bool> syncWidgetSnapshot(String json) async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('syncWidgetSnapshot', {'json': json});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> pinHomeWidget() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('pinHomeWidget');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setLiveNotification(bool enabled) async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('setLiveNotification', {'enabled': enabled});
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
