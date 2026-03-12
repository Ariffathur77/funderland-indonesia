import 'package:json_annotation/json_annotation.dart';

class IntFromAnyConverter implements JsonConverter<int, Object?> {
  const IntFromAnyConverter();

  @override
  int fromJson(Object? json) {
    if (json == null) return 0;
    if (json is int) return json;
    if (json is double) return json.toInt();
    if (json is String) return int.tryParse(json.trim()) ?? 0;
    return 0;
  }

  @override
  Object toJson(int object) => object;
}

class BoolFromAnyConverter implements JsonConverter<bool, Object?> {
  const BoolFromAnyConverter();

  @override
  bool fromJson(Object? json) {
    if (json == null) return false;
    if (json is bool) return json;
    if (json is int) return json != 0;
    if (json is double) return json != 0;
    if (json is String) {
      final v = json.trim().toLowerCase();
      return v == 'true' || v == '1' || v == 'yes' || v == 'y';
    }
    return false;
  }

  @override
  Object toJson(bool object) => object;
}
