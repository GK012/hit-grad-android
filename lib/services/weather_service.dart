import 'dart:convert';

import 'package:http/http.dart' as http;

class WeatherCityPreset {
  const WeatherCityPreset({
    required this.key,
    required this.name,
    required this.lat,
    required this.lng,
    required this.demoTempC,
    required this.demoDesc,
    required this.demoCode,
  });

  final String key;
  final String name;
  final double lat;
  final double lng;
  final int demoTempC;
  final String demoDesc;
  final int demoCode;
}

const weatherCityPresets = <WeatherCityPreset>[
  WeatherCityPreset(key: 'harbin', name: '哈尔滨', lat: 45.7429, lng: 126.6327, demoTempC: -9, demoDesc: '晴', demoCode: 0),
  WeatherCityPreset(key: 'zhengzhou', name: '郑州', lat: 34.7466, lng: 113.6253, demoTempC: 6, demoDesc: '多云', demoCode: 2),
  WeatherCityPreset(key: 'chongqing', name: '重庆', lat: 29.5630, lng: 106.5516, demoTempC: 11, demoDesc: '阴', demoCode: 3),
  WeatherCityPreset(key: 'suzhou', name: '苏州', lat: 31.2989, lng: 120.5853, demoTempC: 9, demoDesc: '晴', demoCode: 0),
  WeatherCityPreset(key: 'beijing', name: '北京', lat: 39.9042, lng: 116.4074, demoTempC: 1, demoDesc: '晴', demoCode: 0),
  WeatherCityPreset(key: 'shanghai', name: '上海', lat: 31.2304, lng: 121.4737, demoTempC: 10, demoDesc: '多云', demoCode: 1),
  WeatherCityPreset(key: 'shenzhen', name: '深圳', lat: 22.5431, lng: 114.0579, demoTempC: 21, demoDesc: '晴', demoCode: 0),
  WeatherCityPreset(key: 'weihai', name: '威海', lat: 37.5131, lng: 122.1204, demoTempC: 2, demoDesc: '多云', demoCode: 2),
];

WeatherCityPreset findWeatherCity(String cityKey) {
  for (final c in weatherCityPresets) {
    if (c.key == cityKey) return c;
  }
  return weatherCityPresets.first;
}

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
  String cityKey = 'harbin';
  String campusName = '哈尔滨';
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
  static final Map<String, CampusWeatherForecast> _cityCache = {};

  static CampusWeatherForecast? getCached([String cityKey = 'harbin']) =>
      _cityCache[cityKey] ?? _cityCache['harbin'];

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

  static CampusWeatherForecast createDemoForecast([int? nowMs, String cityKey = 'harbin']) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final preset = findWeatherCity(cityKey);
    final f = CampusWeatherForecast()
      ..cityKey = preset.key
      ..campusName = preset.name
      ..currentTempC = preset.demoTempC
      ..currentWeatherCode = preset.demoCode
      ..currentDesc = preset.demoDesc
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
          tempC: preset.demoTempC - 1 + (cosVal * 4).round(),
          precipProb: h >= 20 ? 10 : 0,
          uvIndex: (h >= 10 && h <= 15) ? 2.1 : 0.2,
          weatherCode: h >= 20 ? 2 : preset.demoCode,
        ));
      }
    }
    return f;
  }

  static double _cos(double x) {
    var t = x % 6.283185307179586;
    if (t > 3.141592653589793) t -= 6.283185307179586;
    final t2 = t * t;
    return 1 - t2 / 2 + t2 * t2 / 24 - t2 * t2 * t2 / 720;
  }

  static CampusWeatherForecast? parseOpenMeteoJson(
    String rawJson, [
    int? nowMs,
    String cityKey = 'harbin',
  ]) {
    try {
      final root = jsonDecode(rawJson);
      if (root is! Map) return null;
      final preset = findWeatherCity(cityKey);
      final f = CampusWeatherForecast()
        ..cityKey = preset.key
        ..campusName = preset.name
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

  static Future<CampusWeatherForecast?> fetchCityWeather(
    String cityKey, {
    bool demoMode = false,
    bool forceRefresh = false,
  }) async {
    final preset = findWeatherCity(cityKey);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (demoMode) {
      final demo = createDemoForecast(now, preset.key);
      _cityCache[preset.key] = demo;
      return demo;
    }
    final cached = _cityCache[preset.key];
    if (!forceRefresh &&
        cached != null &&
        !cached.isDemo &&
        (now - cached.fetchedAtMs) < _cacheTtlMs) {
      return cached;
    }
    final url = 'https://api.open-meteo.com/v1/forecast?latitude=${preset.lat}'
        '&longitude=${preset.lng}'
        '&current=temperature_2m,weather_code&hourly=temperature_2m,precipitation_probability,uv_index,weather_code'
        '&timezone=Asia%2FShanghai&forecast_days=2';
    try {
      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final parsed = parseOpenMeteoJson(resp.body, now, preset.key);
        if (parsed != null) {
          _cityCache[preset.key] = parsed;
          return parsed;
        }
      }
    } catch (_) {
    }
    return _cityCache[preset.key];
  }

  static Future<CampusWeatherForecast?> fetchHarbinCampusWeather({
    bool demoMode = false,
    bool forceRefresh = false,
  }) =>
      fetchCityWeather('harbin', demoMode: demoMode, forceRefresh: forceRefresh);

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
