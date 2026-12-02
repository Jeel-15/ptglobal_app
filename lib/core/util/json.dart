/// Tolerant JSON readers: the API is Laravel (numbers sometimes arrive as
/// strings, nulls are common). Models never throw on a missing field.
int? asInt(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

double? asDouble(Object? v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

String? asStr(Object? v) {
  if (v == null) return null;
  final s = '$v';
  return s.isEmpty ? null : s;
}

bool asBool(Object? v) => v == true || v == 1 || v == '1' || v == 'true';

Map<String, dynamic> asMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> asMapList(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map) Map<String, dynamic>.from(e),
      ]
    : const [];
