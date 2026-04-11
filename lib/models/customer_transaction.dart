import 'package:json_annotation/json_annotation.dart';
import 'package:intl/intl.dart';

part 'customer_transaction.g.dart';

// =====================
// Helpers (ANTI NULL)
// =====================
CustomerUser? _userFromJson(dynamic v) {
  if (v == null) return null;
  if (v is! Map<String, dynamic>) return null;

  final id = v['id'];
  final name = (v['name'] ?? '').toString().trim();
  final phone = (v['phone'] ?? '').toString().trim();

  // kalau user object kosong semua → anggap NULL
  if (id == null && name.isEmpty && phone.isEmpty) return null;

  return CustomerUser.fromJson(v);
}

int _intFromJson(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is num) return v.toInt();
  if (v is String) {
    final s = v.trim().replaceAll(RegExp(r'[^0-9-]'), '');
    if (s.isEmpty) return 0;
    return int.tryParse(s) ?? 0;
  }
  return 0;
}

int? _nullableIntFromJson(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is num) return v.toInt();
  if (v is String) {
    final s = v.trim();
    return int.tryParse(s) ?? double.tryParse(s)?.toInt();
  }
  return null;
}

DateTime? _nullableDateFromJson(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v.toUtc();

  final s = v.toString().trim();
  final dt = DateTime.tryParse(s);
  if (dt == null) return null;

  final hasTz =
      s.contains('Z') ||
      s.contains('+') ||
      RegExp(r'-\d{2}:\d{2}$').hasMatch(s);
  if (!hasTz) {
    // ✅ anggap WIB (UTC+7) kalau backend kirim tanpa timezone
    final wibAsUtc = DateTime.utc(
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    ).subtract(const Duration(hours: 7));
    return wibAsUtc;
  }

  return dt.toUtc();
}

double? _doubleFromJson(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  if (v is num) return v.toDouble();
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }
  return null;
}

DateTime _dateFromJson(dynamic v) {
  if (v == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  if (v is DateTime) return v.toUtc();

  final s = v.toString().trim();
  final dt = DateTime.tryParse(s);
  if (dt == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  final hasTz =
      s.contains('Z') ||
      s.contains('+') ||
      RegExp(r'-\d{2}:\d{2}$').hasMatch(s);
  if (!hasTz) {
    // ✅ anggap WIB (UTC+7)
    return DateTime.utc(
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    ).subtract(const Duration(hours: 7));
  }

  return dt.toUtc();
}

String _idFromJson(dynamic v) {
  if (v == null) return '';
  return v.toString(); // int -> "123", "booking-81" tetap ok
}

// ✅ FIX UTAMA: kalau backend kirim null, tetap jadi []
List<CustomerTransactionDetail> _detailsFromJson(dynamic v) {
  if (v == null) return <CustomerTransactionDetail>[];
  if (v is! List) return <CustomerTransactionDetail>[];
  return v
      .whereType<Map<String, dynamic>>()
      .map(CustomerTransactionDetail.fromJson)
      .toList();
}

List<CustomerTicket> _ticketsFromJson(dynamic v) {
  if (v == null) return <CustomerTicket>[];
  if (v is! List) return <CustomerTicket>[];
  return v
      .whereType<Map<String, dynamic>>()
      .map(CustomerTicket.fromJson)
      .toList();
}

CustomerLocation? _locationFromJson(dynamic v) {
  if (v == null) return null;
  if (v is! Map<String, dynamic>) return null;

  final name = (v['name'] ?? '').toString().trim();
  final address = (v['address'] ?? '').toString().trim();

  // kalau kosong semua → null
  if (name.isEmpty && address.isEmpty) return null;

  return CustomerLocation.fromJson(v);
}

// =====================
// Models
// =====================
@JsonSerializable(explicitToJson: true)
class CustomerTransaction {
  @JsonKey(fromJson: _idFromJson, defaultValue: '')
  final String id;

  @JsonKey(name: 'user', fromJson: _userFromJson)
  final CustomerUser? user;

  @JsonKey(name: 'transaction_date', fromJson: _dateFromJson)
  final DateTime transactionDate;

  @JsonKey(name: 'grand_total', fromJson: _nullableIntFromJson)
  final int? grandTotal;

  @JsonKey(name: 'payment_status', defaultValue: 'Tidak Diketahui')
  final String paymentStatus;

  @JsonKey(name: 'payment_method')
  final String? paymentMethod;

  @JsonKey(name: 'customer_phone')
  final String? customerPhone;

  @JsonKey(name: 'cashier_name')
  final String? cashierName;

  @JsonKey(name: 'customer_name')
  final String? customerName;

  @JsonKey(name: 'created_at', fromJson: _dateFromJson)
  final DateTime createdAt;

  @JsonKey(name: 'updated_at', fromJson: _dateFromJson)
  final DateTime updatedAt;

  @JsonKey(fromJson: _detailsFromJson)
  final List<CustomerTransactionDetail> details;

  @JsonKey(name: 'order_id')
  final String? orderId;

  @JsonKey(name: 'checkin_cashier_name')
  final String? checkinCashierName;

  @JsonKey(name: 'payment_date', fromJson: _dateFromJson)
  final DateTime? paymentDate; // Tanggal/jam pembayaran (saat PAID)

  // ✅ Event name dari API (untuk POS transactions)
  @JsonKey(name: 'event_name')
  final String? eventNameFromApi;

  @JsonKey(name: 'package_name')
  final String? packageName;

  CustomerTransaction({
    required this.id,
    this.user,
    required this.transactionDate,
    required this.grandTotal,
    required this.paymentStatus,
    this.paymentMethod,
    this.customerPhone,
    this.cashierName,
    this.customerName,
    required this.createdAt,
    required this.updatedAt,
    required this.details,
    this.orderId,
    this.checkinCashierName,
    this.paymentDate,
    this.eventNameFromApi,
    this.packageName,
  });

  factory CustomerTransaction.fromJson(Map<String, dynamic> json) =>
      _$CustomerTransactionFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerTransactionToJson(this);

  // =====================
  // Derived / helpers
  // =====================
  CustomerTransactionDetail? get firstDetail =>
      details.isNotEmpty ? details.first : null;

  CustomerSaleEvent? get saleEvent => firstDetail?.saleEvent;

  // ✅ Event name - prioritas event_name dari API, fallback ke saleEvent.name
  String get eventName {
    // Prioritas 1: event_name dari API (untuk POS transactions)
    if ((eventNameFromApi ?? '').trim().isNotEmpty) {
      return eventNameFromApi!;
    }

    // Prioritas 2: saleEvent.name (untuk booking/Midtrans transactions)
    final seName = saleEvent?.name ?? '';
    if (seName.trim().isNotEmpty && seName.trim() != 'Unknown Event') {
      return seName;
    }

    // Prioritas 3: Check details for any event info
    for (final detail in details) {
      final detailEventName = detail.saleEvent.name;
      if (detailEventName.trim().isNotEmpty &&
          detailEventName.trim() != 'Unknown Event') {
        return detailEventName;
      }
    }

    return '-';
  }

  DateTime get bookingDate => createdAt;

  int get totalAmount => grandTotal ?? 0;

  String get locationName => saleEvent?.displayLocationName ?? '-';

  String get locationAddress => saleEvent?.displayAddress ?? '-';

  double? get latitude => saleEvent?.location?.latitude;

  double? get longitude => saleEvent?.location?.longitude;

  List<CustomerTicket> get allTickets {
    final out = <CustomerTicket>[];
    for (final d in details) {
      if (d.tickets.isNotEmpty) out.addAll(d.tickets);
    }
    return out;
  }

  List<String> get ticketQRCodes => allTickets
      .map((t) => t.qrCodeSafe)
      .where((qr) => qr.trim().isNotEmpty)
      .toList();

  /// ✅ Get all QR code images (base64) from all tickets
  List<String> get ticketQRImages => allTickets
      .map((t) => t.qrImage ?? '')
      .where((img) => img.trim().isNotEmpty)
      .toList();

  /// ✅ Get ticket by QR code
  CustomerTicket getTicketByQRCode(String qrCode) {
    final trimmed = qrCode.trim();
    return allTickets.firstWhere(
      (t) => t.qrCodeSafe.trim() == trimmed,
      orElse: () => const CustomerTicket(),
    );
  }

  int get ticketAvailableCount =>
      allTickets.where((t) => t.statusSafe == 'available').length;

  int get ticketUsedCount =>
      allTickets.where((t) => t.statusSafe == 'used').length;

  int get ticketExpiredCount =>
      allTickets.where((t) => t.statusSafe == 'expired').length;

  String get displayCustomerName {
    final un = (user?.name ?? '').trim();
    if (un.isNotEmpty) return un;

    final cn = (customerName ?? '').trim();
    if (cn.isNotEmpty) return cn;

    final cp = (customerPhone ?? '').trim();
    if (cp.isNotEmpty) return cp;

    return 'Unknown Customer';
  }

  String get displayCashierName {
    // Backend sudah mengirim format: "John Doe" atau "Jane Doe - Kasir Siang"
    // Jadi cukup gunakan cashierName langsung
    final name = (cashierName ?? '').trim();
    return name.isNotEmpty ? name : '-';
  }

  // ✅ Helper: display cashier dengan prioritas checkinCashierName
  String get cashierDisplay {
    final scan = (checkinCashierName ?? '').trim();
    final cashier = (cashierName ?? '').trim();
    if (scan.isNotEmpty) return scan;
    if (cashier.isNotEmpty) return cashier;
    return '-';
  }

  // ✅ Fixed: Don't fall back to user.phone as it might be the cashier's phone
  // Only return customer phone or empty string
  String get phoneNumber {
    final p = (customerPhone ?? '').trim();
    if (p.isNotEmpty) return p;

    return '';
  }

  // ✅ Helper untuk formatted payment date
  // Format: "01 Februari 2026, 17:05:29"
  String get formattedPaymentDate {
    if (paymentDate == null) return '-';
    return DateFormat('dd MMMM yyyy, HH:mm:ss', 'id_ID').format(paymentDate!);
  }

  // ✅ Helper untuk check apakah sudah paid
  bool get isPaid =>
      paymentStatus.toLowerCase() == 'paid' ||
      paymentStatus.toLowerCase() == 'settlement';
}

@JsonSerializable(explicitToJson: true)
class CustomerTransactionDetail {
  final String id;

  @JsonKey(name: 'sale_event')
  final CustomerSaleEvent saleEvent;

  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int qty;

  @JsonKey(name: 'companion_qty', fromJson: _intFromJson, defaultValue: 0)
  final int companionQty;

  @JsonKey(
    name: 'price_at_transaction',
    fromJson: _intFromJson,
    defaultValue: 0,
  )
  final int priceAtTransaction;

  // ✅ NEW: companion price at transaction
  @JsonKey(
    name: 'companion_price_at_transaction',
    fromJson: _intFromJson,
    defaultValue: 0,
  )
  final int companionPriceAtTransaction;

  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int total;

  @JsonKey(fromJson: _ticketsFromJson)
  final List<CustomerTicket> tickets;

  CustomerTransactionDetail({
    required this.id,
    required this.saleEvent,
    required this.qty,
    required this.companionQty,
    required this.priceAtTransaction,
    required this.companionPriceAtTransaction, // ✅ NEW
    required this.total,
    required this.tickets,
  });

  // ✅ Manual fromJson that supports both snake_case and camelCase
  factory CustomerTransactionDetail.fromJson(Map<String, dynamic> json) {
    final se = json['sale_event'] ?? json['saleEvent'];
    CustomerSaleEvent? saleEvent;
    if (se is Map<String, dynamic>) {
      saleEvent = CustomerSaleEvent.fromJson(se);
    }

    final rawTickets =
        json['tickets'] ?? json['ticketList'] ?? json['ticket_list'];
    final tickets = <CustomerTicket>[];
    if (rawTickets is List) {
      for (final t in rawTickets) {
        if (t is Map<String, dynamic>) {
          tickets.add(CustomerTicket.fromJson(t));
        }
      }
    }

    final defaultSaleEvent = CustomerSaleEvent(
      id: 0,
      name: '',
      price: 0,
      description: null,
      locationId: null,
      locationName: null,
      location: null,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    return CustomerTransactionDetail(
      id: (json['id'] ?? '').toString(),
      saleEvent: saleEvent ?? defaultSaleEvent,
      qty: _intFromJson(json['qty']),
      companionQty: _intFromJson(json['companion_qty'] ?? json['companionQty']),
      priceAtTransaction: _intFromJson(
        json['price_at_transaction'] ?? json['priceAtTransaction'],
      ),

      // ✅ NEW: parse companion price
      companionPriceAtTransaction: _intFromJson(
        json['companion_price_at_transaction'] ??
            json['companionPriceAtTransaction'] ??
            json['companion_price'] ??
            json['companionPrice'],
      ),

      total: _intFromJson(json['total']),
      tickets: tickets,
    );
  }

  Map<String, dynamic> toJson() => _$CustomerTransactionDetailToJson(this);
}

@JsonSerializable()
class CustomerLocation {
  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int id;

  @JsonKey(defaultValue: '')
  final String name;

  @JsonKey(defaultValue: '')
  final String address;

  @JsonKey(fromJson: _doubleFromJson)
  final double? latitude;

  @JsonKey(fromJson: _doubleFromJson)
  final double? longitude;

  CustomerLocation({
    required this.id,
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
  });

  factory CustomerLocation.fromJson(Map<String, dynamic> json) =>
      _$CustomerLocationFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerLocationToJson(this);
}

@JsonSerializable(explicitToJson: true)
class CustomerSaleEvent {
  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int id;

  @JsonKey(defaultValue: 'Unknown Event')
  final String name;

  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int price;

  // ✅ Weekend price field
  @JsonKey(name: 'weekend_price', defaultValue: 0)
  final int weekendPrice;

  final String? description;

  // ✅ tambahan dari API kamu
  @JsonKey(name: 'location_id', fromJson: _nullableIntFromJson)
  final int? locationId;

  @JsonKey(name: 'location_name')
  final String? locationName;

  @JsonKey(fromJson: _locationFromJson)
  final CustomerLocation? location;

  @JsonKey(name: 'created_at', fromJson: _dateFromJson)
  final DateTime createdAt;

  @JsonKey(name: 'updated_at', fromJson: _dateFromJson)
  final DateTime updatedAt;

  // ✅ New: dayType (weekday/weekend) and eventManagementId
  @JsonKey(name: 'day_type')
  final String? dayType;

  @JsonKey(name: 'event_management_id', fromJson: _nullableIntFromJson)
  final int? eventManagementId;

  CustomerSaleEvent({
    required this.id,
    required this.name,
    required this.price,
    this.weekendPrice = 0,
    this.description,
    this.locationId,
    this.locationName,
    this.location,
    required this.createdAt,
    required this.updatedAt,
    this.dayType,
    this.eventManagementId,
  });

  // ✅ Manual fromJson that supports both snake_case and camelCase
  factory CustomerSaleEvent.fromJson(Map<String, dynamic> json) {
    final loc = json['location'];
    return CustomerSaleEvent(
      id: _intFromJson(json['id']),
      name: (json['name'] ?? 'Unknown Event').toString(),
      price: _intFromJson(json['price']),
      // ✅ Parse weekend price from multiple possible field names
      weekendPrice:
          _nullableIntFromJson(json['weekend_price']) ??
          _nullableIntFromJson(json['weekendPrice']) ??
          _nullableIntFromJson(json['price_weekend']) ??
          0,
      description: json['description']?.toString(),
      locationId: _nullableIntFromJson(
        json['location_id'] ?? json['locationId'],
      ),
      locationName: (json['location_name'] ?? json['locationName'])?.toString(),
      location: (loc is Map<String, dynamic>)
          ? CustomerLocation.fromJson(loc)
          : null,
      createdAt: _dateFromJson(json['created_at']),
      updatedAt: _dateFromJson(json['updated_at']),
      // ✅ New fields
      dayType: json['day_type']?.toString() ?? json['dayType']?.toString(),
      eventManagementId: _nullableIntFromJson(
        json['event_management_id'] ?? json['eventManagementId'],
      ),
    );
  }

  Map<String, dynamic> toJson() => _$CustomerSaleEventToJson(this);

  // ✅ helpers aman untuk UI
  String get displayLocationName {
    final a = (locationName ?? '').trim();
    if (a.isNotEmpty) return a;

    final b = (location?.name ?? '').trim();
    if (b.isNotEmpty) return b;

    return '-';
  }

  String get displayAddress {
    final a = (location?.address ?? '').trim();
    return a.isNotEmpty ? a : '-';
  }
}

@JsonSerializable()
class CustomerTicket {
  @JsonKey(fromJson: _nullableIntFromJson)
  final int? id;

  // transaksi detail mungkin kirim qr_code
  @JsonKey(name: 'qr_code')
  final String? qrCode;

  // scan endpoint kirim code
  @JsonKey(name: 'code')
  final String? code;

  @JsonKey(name: 'qr_image')
  final String? qrImage;

  @JsonKey(name: 'status')
  final String? status;

  @JsonKey(name: 'used_by_name')
  final String? usedByName;

  /// From scan /ticket endpoint
  @JsonKey(name: 'cashier_name')
  final String? cashierName;

  @JsonKey(name: 'used_at', fromJson: _nullableDateFromJson)
  final DateTime? usedAt;

  @JsonKey(name: 'used_by_id', fromJson: _nullableIntFromJson)
  final int? usedById;

  @JsonKey(name: 'used_device_id', fromJson: _nullableIntFromJson)
  final int? usedDeviceId;

  @JsonKey(name: 'ticket_type')
  final String? ticketType;

  const CustomerTicket({
    this.id,
    this.qrCode,
    this.code,
    this.qrImage,
    this.status,
    this.usedByName,
    this.cashierName,
    this.usedAt,
    this.usedById,
    this.usedDeviceId,
    this.ticketType,
  });

  String get statusSafe => (status ?? '').trim();

  /// Fallback ke `code`
  String get qrCodeSafe {
    String clean(String v) {
      var s = v.trim();
      if (s.isEmpty) return '';
      final low = s.toLowerCase();
      if (low == 'null' || low == '-' || low == 'n/a' || low == 'na') return '';

      // ✅ extra safety: buang whitespace aneh
      s = s.replaceAll(RegExp(r'\s+'), '');

      return s;
    }

    final a = clean(qrCode ?? '');
    if (a.isNotEmpty) {
      // ✅ kalau sudah ada tanda kurung, jangan tambah lagi
      if (a.startsWith('(') && a.endsWith(')')) {
        return a;
      }
      return '($a)';
    }

    final b = clean(code ?? '');
    if (b.isNotEmpty) {
      // ✅ kalau sudah ada tanda kurung, jangan tambah lagi
      if (b.startsWith('(') && b.endsWith(')')) {
        return b;
      }
      return '($b)';
    }

    return '';
  }

  /// Scanner name: prioritize usedByName, fallback to cashierName
  String get scannerName {
    final a = (usedByName ?? '').trim();
    if (a.isNotEmpty && a.toLowerCase() != 'null' && a != '-') return a;

    final b = (cashierName ?? '').trim();
    if (b.isNotEmpty && b.toLowerCase() != 'null' && b != '-') return b;

    return '';
  }

  /// true kalau tiket ini adalah tiket COMPANION
  bool get isCompanion {
    final t = (ticketType ?? '').trim().toUpperCase();
    return t == 'COMPANION';
  }

  /// true kalau tiket ini adalah tiket REGULAR / utama
  bool get isRegular {
    final t = (ticketType ?? '').trim().toUpperCase();
    // kalau field kosong, anggap REGULAR (fallback aman)
    return t.isEmpty || t == 'REGULAR' || t == 'MAIN' || t == 'UTAMA';
  }

  // ✅ Manual fromJson that supports both snake_case and camelCase
  factory CustomerTicket.fromJson(Map<String, dynamic> json) {
    return CustomerTicket(
      id: _nullableIntFromJson(json['id']),
      qrCode:
          (json['qr_code'] ??
                  json['qrCode'] ??
                  json['qr_data'] ??
                  json['qrData'] ??
                  '')
              .toString(),
      code: json['code']?.toString(),
      qrImage: json['qr_image']?.toString() ?? json['qrImage']?.toString(),
      status: (json['status'] ?? '').toString(),
      usedByName:
          json['used_by_name']?.toString() ?? json['usedByName']?.toString(),
      cashierName:
          json['cashier_name']?.toString() ?? json['cashierName']?.toString(),
      usedAt: _nullableDateFromJson(json['used_at'] ?? json['usedAt']),
      usedById: _nullableIntFromJson(json['used_by_id'] ?? json['usedById']),
      usedDeviceId: _nullableIntFromJson(
        json['used_device_id'] ?? json['usedDeviceId'],
      ),
      ticketType: (json['ticket_type'] ?? json['ticketType'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() => _$CustomerTicketToJson(this);
}

@JsonSerializable()
class CustomerUser {
  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int id;

  @JsonKey(defaultValue: '')
  final String name;

  @JsonKey(defaultValue: '')
  final String username;

  final String? email;
  final String? phone;

  final dynamic role;

  @JsonKey(name: 'is_active', defaultValue: true)
  final bool isActive;

  final String? shift;

  CustomerUser({
    required this.id,
    required this.name,
    required this.username,
    this.email,
    this.phone,
    this.role,
    required this.isActive,
    this.shift,
  });

  factory CustomerUser.fromJson(Map<String, dynamic> json) =>
      _$CustomerUserFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerUserToJson(this);
}
