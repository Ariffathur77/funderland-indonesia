import 'package:json_annotation/json_annotation.dart';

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
    final s = v.trim();
    return int.tryParse(s) ?? double.tryParse(s)?.toInt() ?? 0;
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

DateTime _dateFromJson(dynamic v) {
  if (v == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  if (v is DateTime) return v;
  return DateTime.parse(v.toString());
}

String _stringFromJson(dynamic v, {String fallback = ''}) {
  if (v == null) return fallback;
  return v.toString();
}

String _ticketStatusFromJson(dynamic v) {
  final s = (v ?? 'available').toString().trim().toLowerCase();
  if (s == 'available' || s == 'used' || s == 'expired') return s;
  if (s == 'valid') return 'available';
  return 'available';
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

// =====================
// Models
// =====================
@JsonSerializable(explicitToJson: true)
class CustomerTransaction {
  final String id;

  @JsonKey(name: 'user', fromJson: _userFromJson)
  final CustomerUser? user;

  @JsonKey(name: 'transaction_date', fromJson: _dateFromJson)
  final DateTime transactionDate;

  @JsonKey(name: 'grand_total', fromJson: _intFromJson, defaultValue: 0)
  final int grandTotal;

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

  // ✅ FIX: pakai fromJson anti-null (bukan defaultValue)
  @JsonKey(fromJson: _detailsFromJson)
  final List<CustomerTransactionDetail> details;

  @JsonKey(name: 'order_id')
  final String? orderId;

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
  });

  factory CustomerTransaction.fromJson(Map<String, dynamic> json) =>
      _$CustomerTransactionFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerTransactionToJson(this);

  // =====================
  // Derived / helpers
  // =====================
  String get eventName =>
      details.isNotEmpty ? details.first.saleEvent.name : 'Unknown Event';

  DateTime get bookingDate => transactionDate;

  int get totalAmount => grandTotal;

  List<CustomerTicket> get allTickets {
    final out = <CustomerTicket>[];
    for (final d in details) {
      if (d.tickets.isNotEmpty) out.addAll(d.tickets);
    }
    return out;
  }

  List<String> get ticketQRCodes => allTickets
      .map((t) => t.qrCode)
      .where((qr) => qr.trim().isNotEmpty)
      .toList();

  int get ticketAvailableCount =>
      allTickets.where((t) => t.status == 'available').length;

  int get ticketUsedCount => allTickets.where((t) => t.status == 'used').length;

  int get ticketExpiredCount =>
      allTickets.where((t) => t.status == 'expired').length;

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
    final c = (cashierName ?? '').trim();
    return c.isNotEmpty ? c : '-';
  }

  String get phoneNumber {
    final p = (customerPhone ?? '').trim();
    if (p.isNotEmpty) return p;

    final up = (user?.phone ?? '').trim();
    if (up.isNotEmpty) return up;

    return 'N/A';
  }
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

  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int total;

  // ✅ FIX: anti-null
  @JsonKey(fromJson: _ticketsFromJson)
  final List<CustomerTicket> tickets;

  CustomerTransactionDetail({
    required this.id,
    required this.saleEvent,
    required this.qty,
    required this.companionQty,
    required this.priceAtTransaction,
    required this.total,
    required this.tickets,
  });

  factory CustomerTransactionDetail.fromJson(Map<String, dynamic> json) =>
      _$CustomerTransactionDetailFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerTransactionDetailToJson(this);
}

@JsonSerializable()
class CustomerSaleEvent {
  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int id;

  @JsonKey(defaultValue: 'Unknown Event')
  final String name;

  @JsonKey(fromJson: _intFromJson, defaultValue: 0)
  final int price;

  final String? description;

  @JsonKey(name: 'created_at', fromJson: _dateFromJson)
  final DateTime createdAt;

  @JsonKey(name: 'updated_at', fromJson: _dateFromJson)
  final DateTime updatedAt;

  CustomerSaleEvent({
    required this.id,
    required this.name,
    required this.price,
    this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CustomerSaleEvent.fromJson(Map<String, dynamic> json) =>
      _$CustomerSaleEventFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerSaleEventToJson(this);
}

@JsonSerializable()
class CustomerTicket {
  @JsonKey(fromJson: _nullableIntFromJson)
  final int? id;

  @JsonKey(name: 'qr_code', fromJson: _stringFromJson, defaultValue: '')
  final String qrCode;

  @JsonKey(fromJson: _ticketStatusFromJson, defaultValue: 'available')
  final String status;

  CustomerTicket({
    required this.id,
    required this.qrCode,
    required this.status,
  });

  factory CustomerTicket.fromJson(Map<String, dynamic> json) =>
      _$CustomerTicketFromJson(json);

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
