// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ticket_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ApiResponse<T> _$ApiResponseFromJson<T>(
  Map<String, dynamic> json,
  T Function(Object? json) fromJsonT,
) => ApiResponse<T>(
  success: json['success'] as bool,
  message: json['message'] as String,
  data: _$nullableGenericFromJson(json['data'], fromJsonT),
);

Map<String, dynamic> _$ApiResponseToJson<T>(
  ApiResponse<T> instance,
  Object? Function(T value) toJsonT,
) => <String, dynamic>{
  'success': instance.success,
  'message': instance.message,
  'data': _$nullableGenericToJson(instance.data, toJsonT),
};

T? _$nullableGenericFromJson<T>(
  Object? input,
  T Function(Object? json) fromJson,
) => input == null ? null : fromJson(input);

Object? _$nullableGenericToJson<T>(
  T? input,
  Object? Function(T value) toJson,
) => input == null ? null : toJson(input);

TicketData _$TicketDataFromJson(Map<String, dynamic> json) => TicketData(
  status: json['status'] as String,
  code: json['code'] as String,
  gate: json['gate'] as String?,
  purchasedAt: _dateFromJson(json['purchased_at']),
  qrCode: json['qr_code'] == null ? '' : _stringFromJson(json['qr_code']),
  eventName: json['event_name'] == null
      ? ''
      : _stringFromJson(json['event_name']),
  eventEndDate: _dateFromJson(json['event_end_date']),
  customerName: json['customer_name'] == null
      ? ''
      : _stringFromJson(json['customer_name']),
  customerPhone: json['customer_phone'] == null
      ? ''
      : _stringFromJson(json['customer_phone']),
  phoneNumber: json['phone_number'] == null
      ? ''
      : _stringFromJson(json['phone_number']),
  cashierName: json['cashier_name'] == null
      ? ''
      : _stringFromJson(json['cashier_name']),
  usedAt: _dateFromJson(json['used_at']),
  usedById: (json['used_by_id'] as num?)?.toInt(),
  usedDeviceId: (json['used_device_id'] as num?)?.toInt(),
);

Map<String, dynamic> _$TicketDataToJson(TicketData instance) =>
    <String, dynamic>{
      'status': instance.status,
      'code': instance.code,
      'gate': instance.gate,
      'purchased_at': instance.purchasedAt?.toIso8601String(),
      'qr_code': instance.qrCode,
      'event_name': instance.eventName,
      'event_end_date': instance.eventEndDate?.toIso8601String(),
      'customer_name': instance.customerName,
      'customer_phone': instance.customerPhone,
      'phone_number': instance.phoneNumber,
      'cashier_name': instance.cashierName,
      'used_at': instance.usedAt?.toIso8601String(),
      'used_by_id': instance.usedById,
      'used_device_id': instance.usedDeviceId,
    };

NotifyExpiredResponse _$NotifyExpiredResponseFromJson(
  Map<String, dynamic> json,
) => NotifyExpiredResponse(
  sent: json['sent'] == null ? 0 : _intFromJson(json['sent']),
  failed: json['failed'] == null ? 0 : _intFromJson(json['failed']),
);

Map<String, dynamic> _$NotifyExpiredResponseToJson(
  NotifyExpiredResponse instance,
) => <String, dynamic>{'sent': instance.sent, 'failed': instance.failed};
