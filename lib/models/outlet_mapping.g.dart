// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outlet_mapping.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OutletMapping _$OutletMappingFromJson(Map<String, dynamic> json) =>
    OutletMapping(
      outletId: json['outlet_id'] as String,
      agentId: json['agent_id'] as String,
      receiptPrinterKey: json['receipt_printer_key'] as String,
    );

Map<String, dynamic> _$OutletMappingToJson(OutletMapping instance) =>
    <String, dynamic>{
      'outlet_id': instance.outletId,
      'agent_id': instance.agentId,
      'receipt_printer_key': instance.receiptPrinterKey,
    };

OutletMappingResponse _$OutletMappingResponseFromJson(
  Map<String, dynamic> json,
) => OutletMappingResponse(
  ok: json['ok'] as bool,
  message: json['message'] as String?,
  data: json['data'] == null
      ? null
      : OutletMapping.fromJson(json['data'] as Map<String, dynamic>),
);

Map<String, dynamic> _$OutletMappingResponseToJson(
  OutletMappingResponse instance,
) => <String, dynamic>{
  'ok': instance.ok,
  'message': instance.message,
  'data': instance.data,
};

OutletMappingsResponse _$OutletMappingsResponseFromJson(
  Map<String, dynamic> json,
) => OutletMappingsResponse(
  ok: json['ok'] as bool,
  outlets: (json['outlets'] as List<dynamic>)
      .map((e) => OutletMapping.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$OutletMappingsResponseToJson(
  OutletMappingsResponse instance,
) => <String, dynamic>{'ok': instance.ok, 'outlets': instance.outlets};
