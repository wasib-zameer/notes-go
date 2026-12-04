import 'dart:ui' show Color;

/// Safe readers for loosely typed Realtime Database values.

Map<String, dynamic> asMap(Object? v) {
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}

List<String> asStringList(Object? v) {
  if (v is List) return v.whereType<Object>().map((e) => e.toString()).toList();
  if (v is Map) return v.values.whereType<Object>().map((e) => e.toString()).toList();
  return const [];
}

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

bool asBool(Object? v, [bool fallback = false]) => v is bool ? v : fallback;

String asStr(Object? v, [String fallback = '']) => v == null ? fallback : v.toString();

Color parseHex(String? hex, [Color fallback = const Color(0xFFFFFEF0)]) {
  if (hex == null) return fallback;
  final h = hex.replaceAll('#', '');
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return fallback;
  return Color(0xFF000000 | v);
}
