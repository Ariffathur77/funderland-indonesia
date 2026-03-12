// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'agent_printer.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AgentPrinter _$AgentPrinterFromJson(Map<String, dynamic> json) => AgentPrinter(
  id: const IntFromAnyConverter().fromJson(json['id']),
  name: AgentPrinter._readPrinterName(json, 'name') as String? ?? '',
  description: json['description'] as String? ?? '',
  state: json['state'] as String? ?? '',
  printerId: const IntFromAnyConverter().fromJson(json['printer_id']),
  computerId: const IntFromAnyConverter().fromJson(json['computer_id']),
  createTimestamp: const IntFromAnyConverter().fromJson(
    json['create_timestamp'],
  ),
);

Map<String, dynamic> _$AgentPrinterToJson(AgentPrinter instance) =>
    <String, dynamic>{
      'id': const IntFromAnyConverter().toJson(instance.id),
      'name': instance.name,
      'description': instance.description,
      'state': instance.state,
      'printer_id': const IntFromAnyConverter().toJson(instance.printerId),
      'computer_id': const IntFromAnyConverter().toJson(instance.computerId),
      'create_timestamp': const IntFromAnyConverter().toJson(
        instance.createTimestamp,
      ),
    };
