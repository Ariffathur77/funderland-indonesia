// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'print_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReceiptPrintRequest _$ReceiptPrintRequestFromJson(Map<String, dynamic> json) =>
    ReceiptPrintRequest(
      outletId: json['outlet_id'] as String,
      items: (json['items'] as List<dynamic>)
          .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      paid: (json['paid'] as num).toInt(),
      cashier: json['cashier'] as String,
    );

Map<String, dynamic> _$ReceiptPrintRequestToJson(
  ReceiptPrintRequest instance,
) => <String, dynamic>{
  'outlet_id': instance.outletId,
  'items': instance.items,
  'paid': instance.paid,
  'cashier': instance.cashier,
};

ReceiptItem _$ReceiptItemFromJson(Map<String, dynamic> json) => ReceiptItem(
  name: json['name'] as String,
  qty: (json['qty'] as num).toInt(),
  price: (json['price'] as num).toInt(),
);

Map<String, dynamic> _$ReceiptItemToJson(ReceiptItem instance) =>
    <String, dynamic>{
      'name': instance.name,
      'qty': instance.qty,
      'price': instance.price,
    };

QRPrintRequest _$QRPrintRequestFromJson(Map<String, dynamic> json) =>
    QRPrintRequest(
      outletId: json['outlet_id'] as String,
      qrText: json['qr_text'] as String,
      title: json['title'] as String,
      eventDate: json['event_date'] as String,
      eventTime: json['event_time'] as String,
      eventLocation: json['event_location'] as String,
      participantName: json['participant_name'] as String,
      ticketCode: json['ticket_code'] as String,
    );

Map<String, dynamic> _$QRPrintRequestToJson(QRPrintRequest instance) =>
    <String, dynamic>{
      'outlet_id': instance.outletId,
      'qr_text': instance.qrText,
      'title': instance.title,
      'event_date': instance.eventDate,
      'event_time': instance.eventTime,
      'event_location': instance.eventLocation,
      'participant_name': instance.participantName,
      'ticket_code': instance.ticketCode,
    };

TextPrintRequest _$TextPrintRequestFromJson(Map<String, dynamic> json) =>
    TextPrintRequest(
      outletId: json['outlet_id'] as String?,
      title: json['title'] as String,
      lines: (json['lines'] as List<dynamic>).map((e) => e as String).toList(),
      agentId: json['agent_id'] as String?,
      printerKey: json['printer_key'] as String?,
    );

Map<String, dynamic> _$TextPrintRequestToJson(TextPrintRequest instance) =>
    <String, dynamic>{
      'outlet_id': instance.outletId,
      'title': instance.title,
      'lines': instance.lines,
      'agent_id': instance.agentId,
      'printer_key': instance.printerKey,
    };

PrintResponse _$PrintResponseFromJson(Map<String, dynamic> json) =>
    PrintResponse(
      ok: json['ok'] as bool,
      message: json['message'] as String?,
      jobId: (json['jobId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PrintResponseToJson(PrintResponse instance) =>
    <String, dynamic>{
      'ok': instance.ok,
      'message': instance.message,
      'jobId': instance.jobId,
    };
