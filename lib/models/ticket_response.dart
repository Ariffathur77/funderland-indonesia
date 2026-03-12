import 'package:json_annotation/json_annotation.dart';

part 'ticket_response.g.dart';

// =====================
// Helpers (ANTI NULL)
// =====================
int _intFromJson(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is num) return v.toInt();
  return 0;
}

String _stringFromJson(dynamic v, {String fallback = ''}) {
  if (v == null) return fallback;
  return v.toString();
}

DateTime _dateFromJson(dynamic v) {
  if (v == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  if (v is DateTime) return v.toUtc();

  final s = v.toString().trim();
  final dt = DateTime.tryParse(s);

  if (dt == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  // ✅ Cek timezone yang benar: Z atau offset (+/-) di akhir string
  // Regex untuk match offset seperti +07:00, -05:00
  final hasTz = s.contains('Z') || RegExp(r'([+-]\d{2}:\d{2})$').hasMatch(s);

  // ✅ Kalau string tanpa timezone, anggap UTC+7 (Asia/Jakarta)
  if (!hasTz) {
    // Konversi ke UTC dengan menambah 7 jam
    return DateTime.utc(
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    ).add(const Duration(hours: 7));
  }

  return dt.toUtc();
}

// =====================
// Models
// =====================

/// Generic API response wrapper
@JsonSerializable(genericArgumentFactories: true, explicitToJson: true)
class ApiResponse<T> {
  final bool success;
  final String message;
  final T? data;

  ApiResponse({required this.success, required this.message, this.data});

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => _$ApiResponseFromJson(json, fromJsonT);

  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) =>
      _$ApiResponseToJson(this, toJsonT);
}

/// Ticket data from scan response
@JsonSerializable()
class TicketData {
  @JsonKey(name: 'status')
  final String status;

  @JsonKey(name: 'code')
  final String code;

  @JsonKey(name: 'gate')
  final String? gate;

  @JsonKey(name: 'purchased_at', fromJson: _dateFromJson)
  final DateTime? purchasedAt;

  @JsonKey(name: 'qr_code', fromJson: _stringFromJson, defaultValue: '')
  final String qrCode;

  @JsonKey(name: 'event_name', fromJson: _stringFromJson, defaultValue: '')
  final String eventName;

  @JsonKey(name: 'event_end_date', fromJson: _dateFromJson)
  final DateTime? eventEndDate;

  @JsonKey(name: 'customer_name', fromJson: _stringFromJson, defaultValue: '')
  final String customerName;

  @JsonKey(name: 'customer_phone', fromJson: _stringFromJson, defaultValue: '')
  final String customerPhone;

  @JsonKey(name: 'phone_number', fromJson: _stringFromJson, defaultValue: '')
  final String phoneNumber;

  @JsonKey(name: 'cashier_name', fromJson: _stringFromJson, defaultValue: '')
  final String? cashierName;

  @JsonKey(name: 'used_at', fromJson: _dateFromJson)
  final DateTime? usedAt;

  @JsonKey(name: 'used_by_id')
  final int? usedById;

  @JsonKey(name: 'used_device_id')
  final int? usedDeviceId;

  TicketData({
    required this.status,
    required this.code,
    this.gate,
    this.purchasedAt,
    this.qrCode = '',
    this.eventName = '',
    this.eventEndDate,
    this.customerName = '',
    this.customerPhone = '',
    this.phoneNumber = '',
    this.cashierName,
    this.usedAt,
    this.usedById,
    this.usedDeviceId,
  });

  factory TicketData.fromJson(Map<String, dynamic> json) =>
      _$TicketDataFromJson(json);

  Map<String, dynamic> toJson() => _$TicketDataToJson(this);

  // =====================
  // Helpers
  // =====================

  bool get isAvailable => status.toLowerCase() == 'available';
  bool get isUsed => status.toLowerCase() == 'used';
  bool get isExpired => status.toLowerCase() == 'expired';

  String get displayStatus {
    switch (status.toLowerCase()) {
      case 'available':
        return 'Tersedia';
      case 'used':
        return 'Sudah Digunakan';
      case 'expired':
        return 'Expired';
      default:
        return status;
    }
  }

  String get formattedPurchasedAt {
    if (purchasedAt == null) return '-';
    // Format: 01 Februari 2026, 17:04:33
    return '${purchasedAt!.day.toString().padLeft(2, '0')} ${_monthName(purchasedAt!.month)} ${purchasedAt!.year}, ${purchasedAt!.hour.toString().padLeft(2, '0')}:${purchasedAt!.minute.toString().padLeft(2, '0')}:${purchasedAt!.second.toString().padLeft(2, '0')}';
  }

  String get formattedEventEndDate {
    if (eventEndDate == null) return '-';
    // Format: 02 Februari 2026, 23:59
    return '${eventEndDate!.day.toString().padLeft(2, '0')} ${_monthName(eventEndDate!.month)} ${eventEndDate!.year}, ${eventEndDate!.hour.toString().padLeft(2, '0')}:${eventEndDate!.minute.toString().padLeft(2, '0')}';
  }

  String _monthName(int month) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return months[month - 1];
  }
}

/// Response for notify expired tickets
@JsonSerializable()
class NotifyExpiredResponse {
  @JsonKey(name: 'sent', fromJson: _intFromJson, defaultValue: 0)
  final int sent;

  @JsonKey(name: 'failed', fromJson: _intFromJson, defaultValue: 0)
  final int failed;

  NotifyExpiredResponse({required this.sent, required this.failed});

  factory NotifyExpiredResponse.fromJson(Map<String, dynamic> json) =>
      _$NotifyExpiredResponseFromJson(json);

  Map<String, dynamic> toJson() => _$NotifyExpiredResponseToJson(this);
}
