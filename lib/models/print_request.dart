import 'package:json_annotation/json_annotation.dart';

part 'print_request.g.dart';

/// Request model for printing receipt
@JsonSerializable()
class ReceiptPrintRequest {
  @JsonKey(name: 'outlet_id')
  final String outletId;

  final List<ReceiptItem> items;

  final int paid;

  final String cashier;

  const ReceiptPrintRequest({
    required this.outletId,
    required this.items,
    required this.paid,
    required this.cashier,
  });

  factory ReceiptPrintRequest.fromJson(Map<String, dynamic> json) =>
      _$ReceiptPrintRequestFromJson(json);

  Map<String, dynamic> toJson() => _$ReceiptPrintRequestToJson(this);
}

@JsonSerializable()
class ReceiptItem {
  final String name;
  final int qty;
  final int price;

  const ReceiptItem({
    required this.name,
    required this.qty,
    required this.price,
  });

  factory ReceiptItem.fromJson(Map<String, dynamic> json) =>
      _$ReceiptItemFromJson(json);

  Map<String, dynamic> toJson() => _$ReceiptItemToJson(this);
}

/// Request model for printing QR code
@JsonSerializable()
class QRPrintRequest {
  @JsonKey(name: 'outlet_id')
  final String outletId;

  @JsonKey(name: 'qr_text')
  final String qrText;

  final String title;

  @JsonKey(name: 'event_date')
  final String eventDate;

  @JsonKey(name: 'event_time')
  final String eventTime;

  @JsonKey(name: 'event_location')
  final String eventLocation;

  @JsonKey(name: 'participant_name')
  final String participantName;

  @JsonKey(name: 'ticket_code')
  final String ticketCode;

  const QRPrintRequest({
    required this.outletId,
    required this.qrText,
    required this.title,
    required this.eventDate,
    required this.eventTime,
    required this.eventLocation,
    required this.participantName,
    required this.ticketCode,
  });

  factory QRPrintRequest.fromJson(Map<String, dynamic> json) =>
      _$QRPrintRequestFromJson(json);

  Map<String, dynamic> toJson() => _$QRPrintRequestToJson(this);
}

/// Request model for printing text
@JsonSerializable()
class TextPrintRequest {
  @JsonKey(name: 'outlet_id')
  final String? outletId;

  final String title;

  final List<String> lines;

  /// Optional: direct printer without outlet mapping
  @JsonKey(name: 'agent_id')
  final String? agentId;

  @JsonKey(name: 'printer_key')
  final String? printerKey;

  const TextPrintRequest({
    this.outletId,
    required this.title,
    required this.lines,
    this.agentId,
    this.printerKey,
  });

  factory TextPrintRequest.fromJson(Map<String, dynamic> json) =>
      _$TextPrintRequestFromJson(json);

  Map<String, dynamic> toJson() => _$TextPrintRequestToJson(this);
}

/// Response model for print operations
@JsonSerializable()
class PrintResponse {
  final bool ok;
  final String? message;
  final int? jobId;

  const PrintResponse({required this.ok, this.message, this.jobId});

  factory PrintResponse.fromJson(Map<String, dynamic> json) =>
      _$PrintResponseFromJson(json);

  Map<String, dynamic> toJson() => _$PrintResponseToJson(this);
}
