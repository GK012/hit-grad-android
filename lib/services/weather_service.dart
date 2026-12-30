import 'dart:convert';

import 'package:http/http.dart' as http;

import 'campus_map.dart';

class HourlyWeatherPoint {
  HourlyWeatherPoint({
    required this.hourKey,
    required this.tempC,
    required this.precipProb,
    required this.uvIndex,
    required this.weatherCode,
  });

  String hourKey;
  int tempC;
  int precipProb;
  double uvIndex;
  int weatherCode;
}

class CampusWeatherForecast {
  String campusName = '哈尔滨校区';
  int currentTempC = 0;
  int currentWeatherCode = 0;
  String currentDesc = '晴';
  int fetchedAtMs = 0;
  List<HourlyWeatherPoint> hourly = [];
  bool isDemo = false;
}

class ClassWeatherSummary {
  bool available = false;
  String startHourLabel = '';
  String startTempText = '';
  String startDesc = '';
  String startUvText = '';
  String endHourLabel = '';
  String endTempText = '';
  String endPrecipText = '';
  String endDesc = '';
  String advice = '';
}

class HitWeatherService {
  static const int _cacheTtlMs = 60 * 60 * 1000;
  static CampusWeatherForecast? _cached;

  static CampusWeatherForecast? getCached() => _cached;

  static String describeWmoCode(int code) {
    if (code == 0) return '晴';
    if (code == 1 || code == 2) return '多云';
    if (code == 3) return '阴';
    if (code == 45 || code == 48) return '雾';
    if (code >= 51 && code <= 57) return '毛毛雨';
    if (code >= 61 && code <= 67) return '小到中雨';
    if (code >= 71 && code <= 77) return '降雪';
    if (code >= 80 && code <= 82) return '阵雨';
    if (code == 85 || code == 86) return '阵雪';
    if (code >= 95) return '雷暴';
    return '多云';
  }

  static String describeUv(double uv) {
    if (uv < 2) return '紫外线弱';
    if (uv < 5) return '紫外线中等';
    if (uv < 7) return '紫外线强';
    return '紫外线极强';
  }

  static CampusWeatherForecast createDemoForecast([int? nowMs]) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final f = CampusWeatherForecast()
      ..campusName = '哈尔滨校区'
      ..currentTempC = -9
      ..currentWeatherCode = 0
      ..currentDesc = '晴'
      ..fetchedAtMs = now
      ..isDemo = true;
    final baseDate = DateTime.fromMillisecondsSinceEpoch(now);
    for (var dayOffset = 0; dayOffset <= 1; dayOffset++) {
      final d = DateTime(baseDate.year, baseDate.month, baseDate.day + dayOffset);
      final ymd = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      for (var h = 0; h < 24; h++) {
        final cosVal = _cos((h - 14) / 24 * 6.283185307179586);
        f.hourly.add(HourlyWeatherPoint(
          hourKey: '${ymd}T${h.toString().padLeft(2, '0')}',
          tempC: -10 + (cosVal * 4).round(),
          precipProb: h >= 20 ? 10 : 0,
          uvIndex: (h >= 10 && h <= 15) ? 2.1 : 0.2,
          weatherCode: h >= 20 ? 2 : 0,
        ));
      }
    }
    return f;
  }

  static double _cos(double x) {
    // 0.5 周期的近似足够展示天气演示
    var t = x % 6.283185307179586;
    if (t > 3.141592653589793) t -= 6.283185307179586;
    final t2 = t * t;
    return 1 - t2 / 2 + t2 * t2 / 24 - t2 * t2 * t2 / 720;
  }

  static CampusWeatherForecast? parseOpenMeteoJson(String rawJson, [int? nowMs]) {
    try {
      final root = jsonDecode(rawJson);
      if (root is! Map) return null;
      final f = CampusWeatherForecast()
        ..campusName = '哈尔滨校区'
        ..fetchedAtMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
      final cur = root['current'];
      if (cur is Map) {
        f.currentTempC = (cur['temperature_2m'] as num?)?.round() ?? 0;
        f.currentWeatherCode = (cur['weather_code'] as num?)?.toInt() ?? 0;
        f.currentDesc = describeWmoCode(f.currentWeatherCode);
      }
      final hourlyObj = root['hourly'];
      if (hourlyObj is Map) {
        final times = (hourlyObj['time'] is List) ? hourlyObj['time'] as List : const [];
        final temps = (hourlyObj['temperature_2m'] is List) ? hourlyObj['temperature_2m'] as List : const [];
        final precips =
            (hourlyObj['precipitation_probability'] is List) ? hourlyObj['precipitation_probability'] as List : const [];
        final uvs = (hourlyObj['uv_index'] is List) ? hourlyObj['uv_index'] as List : const [];
        final codes = (hourlyObj['weather_code'] is List) ? hourlyObj['weather_code'] as List : const [];
        for (var i = 0; i < times.length; i++) {
          final tStr = times[i].toString();
          if (tStr.length < 13) continue;
          f.hourly.add(HourlyWeatherPoint(
            hourKey: tStr.substring(0, 13),
            tempC: ((temps.length > i ? temps[i] as num? : null) ?? f.currentTempC).round(),
            precipProb: ((precips.length > i ? precips[i] as num? : null) ?? 0).round(),
            uvIndex: ((uvs.length > i ? uvs[i] as num? : null) ?? 0).toDouble(),
            weatherCode: ((codes.length > i ? codes[i] as num? : null) ?? f.currentWeatherCode).toInt(),
          ));
        }
      }
      return f;
    } catch (_) {
      return null;
    }
  }

  static Future<CampusWeatherForecast?> fetchHarbinCampusWeather({
    bool demoMode = false,
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (demoMode) {
      final demo = createDemoForecast(now);
      _cached = demo;
      return demo;
    }
    if (!forceRefresh &&
        _cached != null &&
        !_cached!.isDemo &&
        (now - _cached!.fetchedAtMs) < _cacheTtlMs) {
      return _cached;
    }
    final url = 'https://api.open-meteo.com/v1/forecast?latitude=${HitCampusMap.mainCampusLat}'
        '&longitude=${HitCampusMap.mainCampusLng}'
        '&current=temperature_2m,weather_code&hourly=temperature_2m,precipitation_probability,uv_index,weather_code'
        '&timezone=Asia%2FShanghai&forecast_days=2';
    try {
      final resp = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final parsed = parseOpenMeteoJson(resp.body, now);
        if (parsed != null) {
          _cached = parsed;
          return parsed;
        }
      }
    } catch (_) {
    }
    return _cached;
  }

  /// 为一节课提取「上课时间」与「下课时间」双时段天气与穿衣/带伞建议。
  static ClassWeatherSummary buildClassWeather(
    CampusWeatherForecast? forecast,
    String dateYmd,
    int startHour,
    String startLabel,
    int endHour,
    String endLabel,
  ) {
    final out = ClassWeatherSummary()
      ..startHourLabel = startLabel
      ..endHourLabel = endLabel;
    if (forecast == null) return out;

    HourlyWeatherPoint? findHour(int h) {
      final clamped = h.clamp(0, 23);
      final key = '${dateYmd}T${clamped.toString().padLeft(2, '0')}';
      for (final p in forecast.hourly) {
        if (p.hourKey == key) return p;
      }
      final suffix = 'T${clamped.toString().padLeft(2, '0')}';
      for (final p in forecast.hourly) {
        if (p.hourKey.endsWith(suffix)) return p;
      }
      return null;
    }

    final pStart = findHour(startHour);
    final pEnd = findHour(endHour);
    final sTemp = pStart?.tempC ?? forecast.currentTempC;
    final eTemp = pEnd?.tempC ?? forecast.currentTempC;
    final sUv = pStart?.uvIndex ?? 0;
    final ePrecip = pEnd?.precipProb ?? 0;
    final sPrecip = pStart?.precipProb ?? 0;
    final sCode = pStart?.weatherCode ?? forecast.currentWeatherCode;
    final eCode = pEnd?.weatherCode ?? forecast.currentWeatherCode;

    out.available = true;
    out.startTempText = '$sTemp°C';
    out.startDesc = describeWmoCode(sCode);
    out.startUvText = describeUv(sUv);
    out.endTempText = '$eTemp°C';
    out.endDesc = describeWmoCode(eCode);
    out.endPrecipText = '降水 $ePrecip%';

    final maxPrecip = sPrecip > ePrecip ? sPrecip : ePrecip;
    final minTemp = sTemp < eTemp ? sTemp : eTemp;
    if (maxPrecip >= 40) {
      out.advice = minTemp <= 0 ? '上下课时段有降雪可能，注意防滑保暖' : '降水概率 $maxPrecip%，建议带伞出行';
    } else if (eTemp <= -15) {
      out.advice = '下课气温低至 $eTemp°C，务必穿厚羽绒服与手套';
    } else if (sTemp - eTemp >= 4) {
      out.advice = '下课降温约 ${sTemp - eTemp}°C，晚归注意添衣';
    } else if (minTemp <= -5) {
      out.advice = '室外偏冷，跨楼上课注意防风保暖';
    } else {
      out.advice = '天气适宜出行，祝学习科研顺利';
    }
    return out;
  }
}
