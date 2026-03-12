import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'device.g.dart';

/// =========================
/// SAFE JSON HELPERS
/// =========================

String _stringOrEmpty(dynamic v) => (v ?? '').toString();

int _intOrZero(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim()) ?? 0;
}

int? _intOrNull(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return int.tryParse(s);
}

bool _boolOrFalse(dynamic v) {
  if (v == null) return false;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'y' || s == 'on';
  }
  return false;
}

DateTime? _dateTimeOrNull(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

Map<String, dynamic>? _mapOrNull(dynamic v) {
  if (v == null) return null;
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return null;
}

/// =========================
/// DEVICE MODEL
/// =========================
@JsonSerializable(explicitToJson: true)
class Device extends Equatable {
  /// Primary key
  @JsonKey(fromJson: _intOrZero)
  final int id;

  /// Device name
  @JsonKey(fromJson: _stringOrEmpty)
  final String name;

  /// Optional description
  @JsonKey(name: 'description', fromJson: _stringOrEmpty)
  final String description;

  /// API Key (manual)
  @JsonKey(name: 'api_key', fromJson: _stringOrEmpty)
  final String apiKey;

  /// Device type (printer, terminal, kiosk, etc)
  @JsonKey(fromJson: _stringOrEmpty)
  final String type;

  /// Location ID (nullable biar gak jadi 0 palsu)
  @JsonKey(name: 'location_id', fromJson: _intOrNull)
  final int? locationId;

  /// Active flag (aman dari 0/1/"true")
  @JsonKey(name: 'is_active', fromJson: _boolOrFalse)
  final bool isActive;

  /// Extra connection info (USB / Bluetooth / IP)
  @JsonKey(name: 'connection_details', fromJson: _mapOrNull)
  final Map<String, dynamic>? connectionDetails;

  /// Created timestamp
  @JsonKey(name: 'created_at', fromJson: _dateTimeOrNull)
  final DateTime? createdAt;

  /// Updated timestamp
  @JsonKey(name: 'updated_at', fromJson: _dateTimeOrNull)
  final DateTime? updatedAt;

  const Device({
    required this.id,
    required this.name,
    required this.description,
    required this.apiKey,
    required this.type,
    required this.locationId,
    required this.isActive,
    this.connectionDetails,
    this.createdAt,
    this.updatedAt,
  });

  factory Device.fromJson(Map<String, dynamic> json) => _$DeviceFromJson(json);
  Map<String, dynamic> toJson() => _$DeviceToJson(this);

  /// =========================
  /// UI HELPERS
  /// =========================
  bool get hasApiKey => apiKey.trim().isNotEmpty;
  bool get hasDescription => description.trim().isNotEmpty;

  String get safeName => name.trim().isEmpty ? 'Device' : name.trim();
  String get safeApiKey => apiKey.trim().isEmpty ? 'N/A' : apiKey.trim();

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    apiKey,
    type,
    locationId,
    isActive,
    connectionDetails,
    createdAt,
    updatedAt,
  ];
}
