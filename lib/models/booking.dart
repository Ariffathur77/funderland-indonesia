// lib/models/booking.dart
import 'package:equatable/equatable.dart';

Map<String, dynamic>? _asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return null;
}

List<Map<String, dynamic>> _asListOfMap(dynamic v) {
  if (v is List) {
    return v
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }
  return <Map<String, dynamic>>[];
}

int _toInt(dynamic v, {int fallback = 0}) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is num) return v.toInt();
  final s = v.toString().trim();
  if (s.isEmpty) return fallback;
  return int.tryParse(s) ?? double.tryParse(s)?.toInt() ?? fallback;
}

bool _toBool(dynamic v, {bool fallback = false}) {
  if (v == null) return fallback;
  if (v is bool) return v;
  final s = v.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

String _toStr(dynamic v, {String fallback = ''}) {
  if (v == null) return fallback;
  return v.toString();
}

DateTime? _toDt(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

/// Normalize supaya payload konsisten ke backend.
/// NOTE: keputusan "customer harus MIDTRANS vs staff NON-TUNAI" dilakukan di UI (BookingForm),
/// bukan di model ini.
String _normalizePaymentMethod(String v) {
  final raw = v.toString();
  final m = raw
      .trim()
      .toUpperCase()
      .replaceAll('_', '-')
      .replaceAll(RegExp(r'\s+'), '-');

  if (m == 'CASH') return 'TUNAI';
  if (m == 'TUNAI') return 'TUNAI';

  if (m == 'NON-TUNAI' || m == 'NONTUNAI' || m == 'CARD' || m == 'DEBIT') {
    return 'NON-TUNAI';
  }

  if (m == 'MIDTRANS') return 'MIDTRANS';

  if (m.contains('MIDTRANS')) return 'MIDTRANS';
  if (m.contains('TUNAI') || m.contains('CASH')) return 'TUNAI';
  return 'NON-TUNAI';
}

bool _isPosPaymentMethod(String? v) {
  final m = _normalizePaymentMethod(v ?? '');
  return m == 'TUNAI' || m == 'NON-TUNAI' || m == 'POS' || m == 'KAS';
}

bool _isMidtransMethod(String? v) {
  final m = (v ?? '').toString().trim().toUpperCase();
  return m == 'MIDTRANS' || m.contains('MIDTRANS');
}

class BookingData extends Equatable {
  final int eventId;
  final DateTime bookingDate;

  /// boleh kosong untuk staff (TUNAI/NON-TUNAI)
  final String phoneNumber;

  /// opsional (staff bisa isi manual; customer biasanya dari akun login, tapi boleh dikirim juga)
  final String? customerName;

  final int ticketQuantity;
  final int companionQuantity;

  /// "TUNAI" / "NON-TUNAI" / "MIDTRANS"
  final String paymentMethod;

  /// Format: [{"add_on_id": 1, "qty": 2}, ...]
  final List<Map<String, dynamic>> addOns;

  /// OPTIONAL: jangan terlalu dipakai lagi,
  /// karena backend sudah handle cashier rule sendiri.
  final String? cashierName;

  /// ✅ Untuk trigger WhatsApp notification
  final bool? sendWhatsapp;

  const BookingData({
    required this.eventId,
    required this.bookingDate,
    required this.phoneNumber,
    this.customerName,
    required this.ticketQuantity,
    required this.companionQuantity,
    required this.paymentMethod,
    List<Map<String, dynamic>>? addOns,
    this.cashierName,
    this.sendWhatsapp,
  }) : addOns = addOns ?? const [];

  Map<String, dynamic> toJson() {
    final pm = _normalizePaymentMethod(paymentMethod);

    final selections = addOns
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final cn = (customerName ?? '').trim();
    final pn = phoneNumber.trim();

    // NOTE:
    // - cashier_name sebaiknya tidak perlu dikirim lagi kalau backend sudah menetapkan:
    //   POS => user login, CUSTOMER+MIDTRANS => Biantika
    // Tapi kalau kamu masih butuh, tetap aman dikirim hanya kalau tidak kosong.
    final cashier = (cashierName ?? '').trim();

    return <String, dynamic>{
      'event_id': eventId,
      'booking_date': bookingDate.toIso8601String(),
      if (pn.isNotEmpty) 'phone_number': pn,
      if (pn.isNotEmpty) 'customer_phone': pn,
      if (cn.isNotEmpty) 'customer_name': cn,
      'ticket_quantity': ticketQuantity,
      'companion_quantity': companionQuantity,
      'payment_method': pm,
      // backend kamu support dua key ini, aman kirim dua-duanya
      'add_ons': selections,
      'add_on_selections': selections,
      if (cashier.isNotEmpty) 'cashier_name': cashier,
      // ✅ Kirim WhatsApp kalau di-set
      if (sendWhatsapp != null) 'send_whatsapp': sendWhatsapp,
    };
  }

  @override
  List<Object?> get props => [
    eventId,
    bookingDate,
    phoneNumber,
    customerName,
    ticketQuantity,
    companionQuantity,
    paymentMethod,
    addOns,
    cashierName,
    sendWhatsapp,
  ];
}

/// ✅ Price lock dari backend (hasil fix kamu)
class BookingPriceLock extends Equatable {
  final int ticketPriceAtTransaction;
  final int companionPriceAtTransaction;
  final bool promoApplied;
  final String dayType; // "weekday" / "weekend"

  const BookingPriceLock({
    required this.ticketPriceAtTransaction,
    required this.companionPriceAtTransaction,
    required this.promoApplied,
    required this.dayType,
  });

  factory BookingPriceLock.fromJson(Map<String, dynamic> json) {
    return BookingPriceLock(
      ticketPriceAtTransaction: _toInt(
        json['ticket_price_at_transaction'] ?? json['ticketPriceAtTransaction'],
      ),
      companionPriceAtTransaction: _toInt(
        json['companion_price_at_transaction'] ??
            json['companionPriceAtTransaction'],
      ),
      promoApplied: _toBool(json['promo_applied'] ?? json['promoApplied']),
      dayType: _toStr(json['day_type'] ?? json['dayType']).trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'ticket_price_at_transaction': ticketPriceAtTransaction,
    'companion_price_at_transaction': companionPriceAtTransaction,
    'promo_applied': promoApplied,
    'day_type': dayType,
  };

  @override
  List<Object?> get props => [
    ticketPriceAtTransaction,
    companionPriceAtTransaction,
    promoApplied,
    dayType,
  ];
}

class BookingResponse extends Equatable {
  final int id;
  final String orderId;
  final int eventId;
  final String status;

  final String? redirectUrl;
  final DateTime? createdAt;

  final Map<String, dynamic>? eventManagement;

  /// total / grand_total
  final int totalAmount;

  /// add-ons from backend
  final int addOnTotal;
  final List<Map<String, dynamic>> addOns;

  final String? customerName;
  final String? customerPhone;
  final String? customerEmail;

  // optional extra
  final String? bookingDate;
  final String? phoneNumber;
  final int ticketQuantity;
  final int companionQuantity;
  final String? paymentMethod;

  final Map<String, dynamic>? user;
  final Map<String, dynamic>? cashier; // raw cashier map (from backend)
  final Map<String, dynamic>? customer; // raw customer map (from backend)

  // parsed
  final String? cashierName;
  final String? cashierPhone;

  // UI helpers
  final bool isPosPayment;
  final bool isMidtransPayment;

  /// Ini yang dipakai UI untuk tampil nama kasir
  final String? cashierNameUi;

  /// ✅ price lock (hasil backend fix)
  final BookingPriceLock? priceLock;

  const BookingResponse({
    required this.id,
    required this.orderId,
    required this.eventId,
    required this.status,
    this.redirectUrl,
    this.createdAt,
    this.eventManagement,
    required this.totalAmount,
    required this.addOnTotal,
    required this.addOns,
    this.customerName,
    this.customerPhone,
    this.customerEmail,
    this.bookingDate,
    this.phoneNumber,
    required this.ticketQuantity,
    required this.companionQuantity,
    this.paymentMethod,
    this.user,
    this.cashier,
    this.customer,
    this.cashierName,
    this.cashierPhone,
    required this.isPosPayment,
    required this.isMidtransPayment,
    this.cashierNameUi,
    this.priceLock,
  });

  /// Helper: ambil string dari map dengan beberapa key (prioritas)
  static String? _pickStr(Map<String, dynamic>? m, List<String> keys) {
    if (m == null) return null;
    for (final k in keys) {
      final v = m[k];
      final s = (v == null) ? '' : v.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  static bool _looksLikeBiantika(String? v) =>
      (v ?? '').trim().toLowerCase() == 'biantika';

  factory BookingResponse.fromJson(Map<String, dynamic> json) {
    final root = _asMap(json) ?? const <String, dynamic>{};

    // support wrapper {success, data}
    final data = _asMap(root['data']) ?? root;

    final customerMap = _asMap(data['customer']);
    final parsedCustomerName = (customerMap?['name'] ?? data['customer_name'])
        ?.toString();
    final parsedCustomerPhone =
        (customerMap?['phone'] ?? data['customer_phone'])?.toString();
    final parsedCustomerEmail =
        (customerMap?['email'] ?? data['customer_email'])?.toString();

    final redirect =
        data['redirect_url'] ??
        data['redirectUrl'] ??
        data['payment_url'] ??
        data['paymentUrl'];

    final eventMgmt =
        _asMap(data['event_management']) ?? _asMap(data['eventManagement']);

    final cashierMap = _asMap(data['cashier']);
    final userMap = _asMap(data['user']);

    final paymentMethod = data['payment_method']?.toString();
    final isPosPayment = _isPosPaymentMethod(paymentMethod);
    final isMidtransPayment = _isMidtransMethod(paymentMethod);

    // PRIORITY cashierName (raw)
    final cashierName = (() {
      final fromCashier = _pickStr(cashierMap, ['name', 'username']);
      if (fromCashier != null) return fromCashier;

      final legacy = (data['cashier_name'] ?? '').toString().trim();
      if (legacy.isNotEmpty) return legacy;

      final fromUser = _pickStr(userMap, ['name', 'username']);
      if (fromUser != null) return fromUser;

      return null;
    })();

    final cashierPhone = (() {
      final p = _pickStr(cashierMap, ['phone', 'phone_number', 'phoneNumber']);
      if (p != null) return p;

      final legacy = (data['cashier_phone'] ?? '').toString().trim();
      if (legacy.isNotEmpty) return legacy;

      return null;
    })();

    // UI guard:
    // kalau POS tapi cashierName == Biantika => coba fallback ke user/cashier username/name.
    final cashierNameUi = (() {
      final raw = (cashierName ?? '').trim();
      if (!isPosPayment) return raw.isEmpty ? null : raw;

      if (!_looksLikeBiantika(raw)) return raw.isEmpty ? null : raw;

      // fallback 1: cashier.username/name
      final c2 = _pickStr(cashierMap, ['username', 'name']);
      if (c2 != null && !_looksLikeBiantika(c2)) return c2;

      // fallback 2: user.username/name
      final u2 = _pickStr(userMap, ['username', 'name']);
      if (u2 != null && !_looksLikeBiantika(u2)) return u2;

      return raw.isEmpty ? null : raw;
    })();

    // ✅ PRICE LOCK parse (support 2 format):
    // - root['price_lock'] (yang kamu expose)
    // - direct fields di booking: ticket_price_at_transaction, etc.
    BookingPriceLock? priceLock;
    final lockMap = _asMap(data['price_lock']);
    if (lockMap != null) {
      priceLock = BookingPriceLock.fromJson(lockMap);
    } else {
      final hasAny =
          data.containsKey('ticket_price_at_transaction') ||
          data.containsKey('companion_price_at_transaction') ||
          data.containsKey('promo_applied') ||
          data.containsKey('day_type');
      if (hasAny) {
        priceLock = BookingPriceLock.fromJson(data);
      }
    }

    final totalAmount = (() {
      // backend bisa kirim total_amount / grand_total / totalAmount
      if (data['total_amount'] != null) return _toInt(data['total_amount']);
      if (data['grand_total'] != null) return _toInt(data['grand_total']);
      if (data['totalAmount'] != null) return _toInt(data['totalAmount']);
      return 0;
    })();

    final addOnTotal = (() {
      if (data['add_on_total'] != null) return _toInt(data['add_on_total']);
      if (data['addOnTotal'] != null) return _toInt(data['addOnTotal']);
      return 0;
    })();

    // add-ons list: backend bisa kirim add_ons atau addOns
    final addOns = (() {
      final a = data['add_ons'] ?? data['addOns'];
      return _asListOfMap(a);
    })();

    return BookingResponse(
      id: _toInt(data['id']),
      orderId: _toStr(data['order_id']).trim().isNotEmpty
          ? _toStr(data['order_id']).trim()
          : _toStr(data['orderId']).trim(),
      eventId: _toInt(data['event_management_id'] ?? data['event_id']),
      status: _toStr(data['status']).trim().isNotEmpty
          ? _toStr(data['status']).trim()
          : (_toStr(root['status']).trim().isNotEmpty
                ? _toStr(root['status']).trim()
                : 'unknown'),
      redirectUrl: (redirect == null || _toStr(redirect).trim().isEmpty)
          ? null
          : _toStr(redirect).trim(),
      createdAt: _toDt(data['created_at'] ?? data['createdAt']),
      eventManagement: eventMgmt,
      totalAmount: totalAmount,
      addOnTotal: addOnTotal,
      addOns: addOns,
      customerName: (parsedCustomerName ?? '').trim().isEmpty
          ? null
          : parsedCustomerName?.trim(),
      customerPhone: (parsedCustomerPhone ?? '').trim().isEmpty
          ? null
          : parsedCustomerPhone?.trim(),
      customerEmail: (parsedCustomerEmail ?? '').trim().isEmpty
          ? null
          : parsedCustomerEmail?.trim(),
      bookingDate: (data['booking_date'] ?? data['bookingDate'])?.toString(),
      phoneNumber: (data['phone_number'] ?? data['phoneNumber'])?.toString(),
      ticketQuantity: _toInt(data['ticket_quantity'] ?? data['ticketQuantity']),
      companionQuantity: _toInt(
        data['companion_quantity'] ?? data['companionQuantity'],
      ),
      paymentMethod: paymentMethod,
      user: userMap,
      cashier: cashierMap,
      customer: customerMap,
      cashierName: cashierName,
      cashierPhone: cashierPhone,
      isPosPayment: isPosPayment,
      isMidtransPayment: isMidtransPayment,
      cashierNameUi: cashierNameUi,
      priceLock: priceLock,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_id': orderId,
    'event_management_id': eventId,
    'status': status,
    if (redirectUrl != null) 'redirect_url': redirectUrl,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (eventManagement != null) 'event_management': eventManagement,
    'total_amount': totalAmount,
    'add_on_total': addOnTotal,
    'add_ons': addOns,
    if (customerName != null) 'customer_name': customerName,
    if (customerPhone != null) 'customer_phone': customerPhone,
    if (customerEmail != null) 'customer_email': customerEmail,
    if (paymentMethod != null) 'payment_method': paymentMethod,
    if (cashierName != null) 'cashier_name': cashierName,
    if (cashier != null) 'cashier': cashier,
    if (customer != null) 'customer': customer,
    if (user != null) 'user': user,
    if (priceLock != null) 'price_lock': priceLock!.toJson(),
  };

  // =========================
  // ✅ UI helper: harga yang harus dipakai untuk display
  // =========================

  int get ticketPriceDisplay {
    // prioritas: lock
    if (priceLock != null && priceLock!.ticketPriceAtTransaction > 0) {
      return priceLock!.ticketPriceAtTransaction;
    }
    // fallback: eventManagement ticket_price/promo/weekend (kalau masih dipakai)
    final em = eventManagement ?? const <String, dynamic>{};
    return _toInt(em['promo_price'] ?? em['ticket_price'] ?? em['price']);
  }

  int get companionPriceDisplay {
    if (priceLock != null && priceLock!.companionPriceAtTransaction > 0) {
      return priceLock!.companionPriceAtTransaction;
    }
    final em = eventManagement ?? const <String, dynamic>{};
    return _toInt(
      em['companion_ticket_price'] ??
          em['companion_price'] ??
          em['companionPrice'],
    );
  }

  @override
  List<Object?> get props => [
    id,
    orderId,
    eventId,
    status,
    redirectUrl,
    createdAt,
    eventManagement,
    totalAmount,
    addOnTotal,
    addOns,
    customerName,
    customerPhone,
    customerEmail,
    bookingDate,
    phoneNumber,
    ticketQuantity,
    companionQuantity,
    paymentMethod,
    user,
    cashier,
    customer,
    cashierName,
    cashierPhone,
    isPosPayment,
    isMidtransPayment,
    cashierNameUi,
    priceLock,
  ];
}

class PayBookingResponse {
  final String redirectUrl;

  PayBookingResponse({required this.redirectUrl});

  factory PayBookingResponse.fromJson(Map<String, dynamic> json) {
    final m = _asMap(json) ?? const <String, dynamic>{};
    final data = _asMap(m['data']) ?? m;

    final url =
        (data['redirect_url'] ??
                data['redirectUrl'] ??
                data['payment_url'] ??
                data['paymentUrl'] ??
                '')
            .toString()
            .trim();

    return PayBookingResponse(redirectUrl: url);
  }
}
