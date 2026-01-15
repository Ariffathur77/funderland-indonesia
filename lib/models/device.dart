import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'device.g.dart';

/// =========================
/// SAFE JSON HELPERS
/// =========================

String _stringOrEmpty(dynamic v) {
  if (v == null) return '';
  return v.toString();
}

int _intOrZero(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

DateTime? _dateTimeOrNull(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) {
    return DateTime.tryParse(v);
  }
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

  /// Device name (WAJIB untuk UI)
  @JsonKey(fromJson: _stringOrEmpty)
  final String name;

  /// Optional description
  @JsonKey(name: 'description', fromJson: _stringOrEmpty)
  final String description;

  /// API Key (boleh kosong kalau belum generate)
  @JsonKey(name: 'api_key', fromJson: _stringOrEmpty)
  final String apiKey;

  /// Device type (printer, terminal, kiosk, etc)
  @JsonKey(fromJson: _stringOrEmpty)
  final String type;

  /// Location ID (optional)
  @JsonKey(name: 'location_id', fromJson: _intOrZero)
  final int locationId;

  /// Active flag
  @JsonKey(name: 'is_active')
  final bool isActive;

  /// Extra connection info (USB / Bluetooth / IP)
  @JsonKey(name: 'connection_details')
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

  /// JSON
  factory Device.fromJson(Map<String, dynamic> json) => _$DeviceFromJson(json);

  Map<String, dynamic> toJson() => _$DeviceToJson(this);

  /// =========================
  /// UI HELPERS (OPTIONAL)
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
