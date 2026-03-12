import 'package:json_annotation/json_annotation.dart';

part 'printer_status.g.dart';

@JsonSerializable()
class PrinterStatusResponse {
  final bool ok;
  final int id;

  @JsonKey(name: 'agent_id')
  final String agentId;

  @JsonKey(name: 'printer_key')
  final String printerKey;

  @JsonKey(name: 'display_name')
  final String displayName;

  final PrinterStatus status;

  const PrinterStatusResponse({
    required this.ok,
    required this.id,
    required this.agentId,
    required this.printerKey,
    required this.displayName,
    required this.status,
  });

  factory PrinterStatusResponse.fromJson(Map<String, dynamic> json) =>
      _$PrinterStatusResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PrinterStatusResponseToJson(this);
}

@JsonSerializable()
class PrinterStatus {
  @JsonKey(name: 'status_code')
  final int statusCode;

  @JsonKey(name: 'work_offline')
  final bool workOffline;

  @JsonKey(name: 'is_default')
  final bool isDefault;

  final String port;
  final String driver;

  const PrinterStatus({
    required this.statusCode,
    required this.workOffline,
    required this.isDefault,
    required this.port,
    required this.driver,
  });

  factory PrinterStatus.fromJson(Map<String, dynamic> json) =>
      _$PrinterStatusFromJson(json);

  Map<String, dynamic> toJson() => _$PrinterStatusToJson(this);

  String get statusText => workOffline ? 'Offline' : 'Online';
}
