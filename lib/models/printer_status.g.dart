// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'printer_status.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrinterStatusResponse _$PrinterStatusResponseFromJson(
  Map<String, dynamic> json,
) => PrinterStatusResponse(
  ok: json['ok'] as bool,
  id: (json['id'] as num).toInt(),
  agentId: json['agent_id'] as String,
  printerKey: json['printer_key'] as String,
  displayName: json['display_name'] as String,
  status: PrinterStatus.fromJson(json['status'] as Map<String, dynamic>),
);

Map<String, dynamic> _$PrinterStatusResponseToJson(
  PrinterStatusResponse instance,
) => <String, dynamic>{
  'ok': instance.ok,
  'id': instance.id,
  'agent_id': instance.agentId,
  'printer_key': instance.printerKey,
  'display_name': instance.displayName,
  'status': instance.status,
};

PrinterStatus _$PrinterStatusFromJson(Map<String, dynamic> json) =>
    PrinterStatus(
      statusCode: (json['status_code'] as num).toInt(),
      workOffline: json['work_offline'] as bool,
      isDefault: json['is_default'] as bool,
      port: json['port'] as String,
      driver: json['driver'] as String,
    );

Map<String, dynamic> _$PrinterStatusToJson(PrinterStatus instance) =>
    <String, dynamic>{
      'status_code': instance.statusCode,
      'work_offline': instance.workOffline,
      'is_default': instance.isDefault,
      'port': instance.port,
      'driver': instance.driver,
    };
