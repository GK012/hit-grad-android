String asString(Object? v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString();
}

int asInt(Object? v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

double asDouble(Object? v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

bool asBool(Object? v, [bool fallback = false]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  final s = v.toString().toLowerCase();
  return s == 'true' || s == '1';
}

List<String> asStringList(Object? v) {
  if (v is! List) return <String>[];
  final out = <String>[];
  for (final item in v) {
    final s = asString(item).trim();
    if (s.isNotEmpty) out.add(s);
  }
  return out;
}

List<int> asIntList(Object? v) {
  if (v is! List) return <int>[];
  final out = <int>[];
  for (final item in v) {
    final n = asInt(item, -1);
    if (n > 0) out.add(n);
  }
  return out;
}

Map<String, dynamic> asMap(Object? v) {
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}
