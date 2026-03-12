// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'printers.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Printers _$PrintersFromJson(Map<String, dynamic> json) => Printers(
  ok: json['ok'] as bool,
  printers:
      (json['printers'] as List<dynamic>?)
          ?.map((e) => BackendPrinter.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$PrintersToJson(Printers instance) => <String, dynamic>{
  'ok': instance.ok,
  'printers': instance.printers.map((e) => e.toJson()).toList(),
};

BackendPrinter _$BackendPrinterFromJson(Map<String, dynamic> json) =>
    BackendPrinter(
      id: const IntFromAnyConverter().fromJson(json['id']),
      agentId: json['agent_id'] as String? ?? '',
      printerKey: json['printer_key'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      meta: PrinterMeta.fromJson(json['meta'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$BackendPrinterToJson(BackendPrinter instance) =>
    <String, dynamic>{
      'id': const IntFromAnyConverter().toJson(instance.id),
      'agent_id': instance.agentId,
      'printer_key': instance.printerKey,
      'display_name': instance.displayName,
      'meta': instance.meta.toJson(),
    };

PrinterMeta _$PrinterMetaFromJson(Map<String, dynamic> json) => PrinterMeta(
  port: json['port'] as String,
  driver: json['driver'] as String,
  isDefault: const BoolFromAnyConverter().fromJson(json['is_default']),
  statusCode: const IntFromAnyConverter().fromJson(json['status_code']),
  workOffline: const BoolFromAnyConverter().fromJson(json['work_offline']),
);

Map<String, dynamic> _$PrinterMetaToJson(PrinterMeta instance) =>
    <String, dynamic>{
      'port': instance.port,
      'driver': instance.driver,
      'is_default': const BoolFromAnyConverter().toJson(instance.isDefault),
      'status_code': const IntFromAnyConverter().toJson(instance.statusCode),
      'work_offline': const BoolFromAnyConverter().toJson(instance.workOffline),
    };
