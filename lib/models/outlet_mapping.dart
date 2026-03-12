import 'package:json_annotation/json_annotation.dart';

part 'outlet_mapping.g.dart';

@JsonSerializable()
class OutletMapping {
  @JsonKey(name: 'outlet_id')
  final String outletId;

  @JsonKey(name: 'agent_id')
  final String agentId;

  @JsonKey(name: 'receipt_printer_key')
  final String receiptPrinterKey;

  const OutletMapping({
    required this.outletId,
    required this.agentId,
    required this.receiptPrinterKey,
  });

  factory OutletMapping.fromJson(Map<String, dynamic> json) =>
      _$OutletMappingFromJson(json);

  Map<String, dynamic> toJson() => _$OutletMappingToJson(this);
}

@JsonSerializable()
class OutletMappingResponse {
  final bool ok;
  final String? message;
  final OutletMapping? data;

  const OutletMappingResponse({required this.ok, this.message, this.data});

  factory OutletMappingResponse.fromJson(Map<String, dynamic> json) =>
      _$OutletMappingResponseFromJson(json);

  Map<String, dynamic> toJson() => _$OutletMappingResponseToJson(this);
}

@JsonSerializable()
class OutletMappingsResponse {
  final bool ok;
  final List<OutletMapping> outlets;

  const OutletMappingsResponse({required this.ok, required this.outlets});

  factory OutletMappingsResponse.fromJson(Map<String, dynamic> json) =>
      _$OutletMappingsResponseFromJson(json);

  Map<String, dynamic> toJson() => _$OutletMappingsResponseToJson(this);
}
