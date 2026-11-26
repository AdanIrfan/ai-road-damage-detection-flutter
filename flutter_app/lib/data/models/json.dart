/// Small helpers for reading the backend's JSON. A missing required field throws a
/// [FormatException], so a contract change shows up as an error instead of wrong data.
typedef Json = Map<String, dynamic>;

Json asJson(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw FormatException('Expected an object, got ${value.runtimeType}');
}

String reqString(Json json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('Missing text field "$key"');
}

String? optString(Json json, String key) {
  final value = json[key];
  return value is String ? value : null;
}

int reqInt(Json json, String key) {
  final value = json[key];
  if (value is num) return value.toInt();
  throw FormatException('Missing number field "$key"');
}

int? optInt(Json json, String key) {
  final value = json[key];
  return value is num ? value.toInt() : null;
}

double reqDouble(Json json, String key) {
  final value = json[key];
  if (value is num) return value.toDouble();
  throw FormatException('Missing number field "$key"');
}

double? optDouble(Json json, String key) {
  final value = json[key];
  return value is num ? value.toDouble() : null;
}

bool reqBool(Json json, String key) {
  final value = json[key];
  if (value is bool) return value;
  throw FormatException('Missing boolean field "$key"');
}

bool? optBool(Json json, String key) {
  final value = json[key];
  return value is bool ? value : null;
}

DateTime reqDate(Json json, String key) => DateTime.parse(reqString(json, key));

DateTime? optDate(Json json, String key) {
  final value = optString(json, key);
  return value == null ? null : DateTime.parse(value);
}

Json reqObject(Json json, String key) => asJson(json[key]);

Json? optObject(Json json, String key) => json[key] == null ? null : asJson(json[key]);

List<T> reqList<T>(Json json, String key, T Function(dynamic item) map) {
  final value = json[key];
  if (value is List) return value.map(map).toList(growable: false);
  throw FormatException('Missing list field "$key"');
}

List<String> stringList(Json json, String key) => reqList(json, key, (e) => '$e');

/// Reads `{ KEY: number }` maps (e.g. counts by status) into a typed map.
Map<K, int> countMap<K>(Json json, String key, List<K> keys, String Function(K) name) {
  final source = reqObject(json, key);
  return {for (final k in keys) k: (source[name(k)] as num?)?.toInt() ?? 0};
}
