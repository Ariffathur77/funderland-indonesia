// lib/models/transaction.dart
import 'dart:convert';

import 'package:funderland_indonesia/models/customer_transaction.dart';
import 'package:intl/intl.dart';

class Transaction {
  final String id;
  final DateTime transactionDate;

  final String? cashierName;
  final String? customerName;

  /// bisa null kalau belum paid (backend hide money)
  final int? grandTotal;

  final String paymentStatus; // PAID / PENDING / FAILED / UNKNOWN
  final String paymentStatusText;

  /// raw dari API (bisa "MIDTRANS", "POS", "CASH", "NON-TUNAI", dll)
  final String? paymentMethod;

  final String? customerPhone;
  final String? orderId;

  /// optional (kalau API ada)
  final DateTime? paymentDate;

  /// "pos" / "booking"
  final String transactionType;

  // ===== list_paid / list_transactions fields =====
  final String? saleEventName;
  final String? locationName;
  final int? locationId; // ✅ NEW: untuk lokasi ID
  final DateTime? createdAt;

  // ===== checkin =====
  final DateTime? checkinAt;
  final String? checkinCashierName;

  // ===== cash =====
  final int? cashReceived;
  final int? cashChange;

  // ===== details =====
  final List<CustomerTransactionDetail> details;

  // ===== from /transactions/detail flags =====
  final bool isPosTransaction;
  final bool isBookingTransaction;

  // ===== event-level fields (POS) =====
  final String? eventNameFromApi;
  final String? eventLocationName;
  final String? eventLocationAddress;

  // ===== optional addon totals from API (if any) =====
  final int? addOnsTotalFromApi;

  // ===== optional add-ons JSON string from API (if any) =====
  // API returns: add_ons: "[{\"name\": \"Gelang\", \"qty\": 2, \"price\": 1, \"total\": 2}]"
  final String? addOnsJson;

  final List<Map<String, dynamic>> addOns;
  final String? packageName;

  // ===== new fields from /transactions/paid API =====
  final int? qty;
  final int? companionQty;
  final int? usedQty;

  final DateTime? bookingDateFromApi;

  Transaction({
    required this.id,
    required this.transactionDate,
    required this.paymentStatus,
    required this.paymentStatusText,
    required this.transactionType,
    this.cashierName,
    this.customerName,
    this.grandTotal,
    this.paymentMethod,
    this.customerPhone,
    this.orderId,
    this.paymentDate,
    this.saleEventName,
    this.locationName,
    this.locationId, // ✅ NEW
    this.createdAt,
    this.checkinAt,
    this.checkinCashierName,
    this.cashReceived,
    this.cashChange,
    this.details = const <CustomerTransactionDetail>[],
    this.isPosTransaction = false,
    this.isBookingTransaction = false,
    this.eventNameFromApi,
    this.eventLocationName,
    this.eventLocationAddress,
    this.addOnsTotalFromApi,
    this.addOnsJson,
    this.addOns = const [],
    this.packageName,
    this.qty,
    this.companionQty,
    this.usedQty,
    this.bookingDateFromApi,
  });

  // =====================
  // Static Helpers
  // =====================
  static int? parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is num) return v.toInt();
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return int.tryParse(s);
  }

  static int _toInt0(dynamic v) => parseInt(v) ?? 0;

  /// Normalisasi status bayar dari backend / midtrans
  static String normalizePaymentStatus(dynamic v) {
    final s = (v ?? '').toString().trim().toUpperCase();

    // backend text
    if (s == 'SUDAH BAYAR' || s == 'LUNAS') return 'PAID';
    if (s == 'MENUNGGU PEMBAYARAN') return 'PENDING';
    if (s == 'PEMBAYARAN GAGAL') return 'FAILED';

    // midtrans / gateway
    if (s == 'SETTLEMENT' || s == 'SUCCESS' || s == 'CAPTURE') return 'PAID';
    if (s == 'PENDING') return 'PENDING';
    if (s == 'CANCEL' || s == 'CANCELLED' || s == 'EXPIRED' || s == 'FAILED') {
      return 'FAILED';
    }

    return s.isEmpty ? 'UNKNOWN' : s;
  }

  static bool? _parseBool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is int) return v == 1;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no') return false;
    return null;
  }

  static DateTime? _parseDt(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;

    // ✅ FIX: date-only string → parse sebagai local midnight, hindari TZ shift
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) {
      return DateTime(
        int.parse(s.substring(0, 4)),
        int.parse(s.substring(5, 7)),
        int.parse(s.substring(8, 10)),
      );
    }

    // ✅ FIX: datetime dengan offset → toLocal() agar tidak kena UTC shift
    final dt = DateTime.tryParse(s);
    if (dt == null) return null;
    return dt.toLocal();
  }

  /// ✅ grand_total fallback dari details kalau API tidak kirim
  static int? _parseGrandTotal(
    Map<String, dynamic> json,
    List<CustomerTransactionDetail> details,
  ) {
    final standard = parseInt(
      json['grand_total'] ??
          json['grandTotal'] ??
          json['total_amount'] ??
          json['totalAmount'] ??
          json['amount'],
    );

    // kalau ada & >0, pakai
    if (standard != null && standard > 0) return standard;

    // kalau hide money (unpaid), backend bisa kirim null -> jangan “ngarang” total
    final status = normalizePaymentStatus(
      json['payment_status'] ?? json['paymentStatus'],
    );
    if (status != 'PAID') return standard;

    // fallback hitung dari details (kalau paid tapi field kosong)
    if (details.isNotEmpty) {
      int total = 0;
      for (final item in details) {
        final lineTotal = item.total;
        if (lineTotal > 0) {
          total += lineTotal;
          continue;
        }

        int? linePrice = item.priceAtTransaction;

        if (linePrice > 0) {
          final qty = item.qty > 0 ? item.qty : 1;
          final companionQty = item.companionQty;

          final companionPrice = (item.companionPriceAtTransaction > 0)
              ? item.companionPriceAtTransaction
              : linePrice;

          total += (qty * linePrice) + (companionQty * companionPrice);
        }
      }
      if (total > 0) return total;
    }

    return standard;
  }

  /// ✅ parse add-ons total jika backend punya field totalnya
  static int? _parseAddOnsTotalFromApi(Map<String, dynamic> json) {
    // banyak kemungkinan key
    final v =
        json['add_ons_total'] ??
        json['addons_total'] ??
        json['addOnsTotal'] ??
        json['addon_total'] ??
        json['add_on_total'] ??
        json['total_addon'] ??
        json['total_add_on'] ??
        json['total_addons'] ??
        json['total_add_ons'];

    final n = parseInt(v);
    if (n != null && n >= 0) return n;
    return null;
  }

  /// ✅ parse add-ons JSON string if backend sends it
  /// API returns: add_ons: "[{\"name\": \"Gelang\", \"qty\": 2, \"price\": 1, \"total\": 2}]"
  static String? _parseAddOnsJson(Map<String, dynamic> json) {
    // Try various possible keys for add-ons JSON string
    final v = json['add_ons'] ?? json['addOns'] ?? json['addons'];

    if (v == null) return null;

    // If it's already a string, return it
    if (v is String) {
      final trimmed = v.trim();
      // Only return if it looks like a JSON array
      if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        return trimmed;
      }
      return null;
    }

    // If it's a list, convert to JSON string
    if (v is List) {
      try {
        return jsonEncode(v);
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// ✅ infer type paling aman
  static String _inferTransactionType(String id) {
    if (id.toLowerCase().startsWith('booking-')) return 'booking';
    return 'pos';
  }

  /// ✅ Normalisasi payment method untuk UI label
  static String normalizePaymentMethod(dynamic v) {
    final s = (v ?? '').toString().trim().toUpperCase();
    if (s.isEmpty) return '';

    if (s.contains('MIDTRANS') ||
        s.contains('SNAP') ||
        s.contains('NON') ||
        s.contains('E-WALLET') ||
        s.contains('QRIS')) {
      return 'NON-TUNAI';
    }
    if (s == 'CASH' || s == 'TUNAI' || s == 'KAS') return 'TUNAI';
    if (s == 'POS') return 'POS';
    if (s == 'NON-TUNAI') return 'NON-TUNAI';

    return s;
  }

  factory Transaction.fromJson(Map<String, dynamic> json) {
    // ========= ID =========
    final rawId = json['id'];
    final id = rawId == null ? '' : rawId.toString();

    // ========= details =========
    final rawDetails = json['details'];
    final details = <CustomerTransactionDetail>[];
    if (rawDetails is List) {
      for (final item in rawDetails) {
        if (item is Map<String, dynamic>) {
          try {
            details.add(CustomerTransactionDetail.fromJson(item));
          } catch (_) {
            // skip detail invalid
          }
        }
      }
    }

    // ========= parse dates =========
    final createdAtDt = _parseDt(json['created_at'] ?? json['createdAt']);
    final transactionDateDt = _parseDt(
      json['transaction_date'] ?? json['transactionDate'],
    );
    final checkinAtDt =
        _parseDt(json['checkin_at'] ?? json['checkinAt']) ??
        _parseDt(json['used_at'] ?? json['usedAt']) ??
        _parseDt(json['scanned_at'] ?? json['scannedAt']);

    DateTime txDate =
        createdAtDt ??
        transactionDateDt ??
        DateTime.fromMillisecondsSinceEpoch(0);

    if (createdAtDt != null &&
        transactionDateDt != null &&
        checkinAtDt != null) {
      if (_sameIsoInstant(transactionDateDt, checkinAtDt)) {
        txDate = createdAtDt;
      }
    }

    final paymentDt = _parseDt(json['payment_date'] ?? json['paymentDate']);

    // ========= customer fields =========
    String? customerName;
    String? customerPhone;

    final rootCustomerName = json['customer_name']?.toString();
    final rootCustomerPhone = json['customer_phone']?.toString();

    if ((rootCustomerName ?? '').trim().isNotEmpty) {
      customerName = rootCustomerName!.trim();
    }
    if ((rootCustomerPhone ?? '').trim().isNotEmpty) {
      customerPhone = rootCustomerPhone!.trim();
    }

    if ((customerName ?? '').isEmpty) {
      final c = json['customer'];
      if (c is Map<String, dynamic>) {
        final n = c['name']?.toString();
        final p = c['phone']?.toString();
        if ((n ?? '').trim().isNotEmpty) customerName = n!.trim();
        if ((p ?? '').trim().isNotEmpty) customerPhone = p!.trim();
      }
    }

    // ✅ Fixed: Don't fall back to user phone as it might be the cashier's phone
    // Only get customer phone from customer fields, not from user (cashier) field
    if ((customerName ?? '').isEmpty) {
      final u = json['user'];
      if (u is Map<String, dynamic>) {
        final n = u['name']?.toString();
        // Don't get phone from user - that's the cashier's phone, not customer's!
        if ((n ?? '').trim().isNotEmpty) customerName = n!.trim();
      }
    }

    // ========= cashier fields =========
    String? cashierName;
    const directCashierFields = [
      'cashier_name',
      'cashierName',
      'kasir_name',
      'kasirName',
      'created_by_name',
      'createdByName',
      'user_name',
      'userName',
      'operator_name',
      'operatorName',
      'staff_name',
      'staffName',
      'admin_name',
      'adminName',
    ];

    for (final f in directCashierFields) {
      final val = json[f];
      if (val != null && val.toString().trim().isNotEmpty) {
        cashierName = val.toString().trim();
        break;
      }
    }

    if ((cashierName ?? '').isEmpty) {
      final u = json['user'];
      if (u is Map<String, dynamic>) {
        final n =
            u['name']?.toString() ??
            u['username']?.toString() ??
            u['email']?.toString();
        if ((n ?? '').trim().isNotEmpty) cashierName = n!.trim();
      }
    }

    final checkinCashierName =
        (json['checkin_cashier_name'] ?? json['checkinCashierName'])
            ?.toString()
            .trim();

    // ========= status =========
    final normalizedPaymentStatus = normalizePaymentStatus(
      json['payment_status'] ?? json['paymentStatus'],
    );

    final rawPaymentStatusText =
        json['payment_status_text'] ?? json['paymentStatusText'];
    final paymentStatusText =
        (rawPaymentStatusText?.toString().trim().isNotEmpty ?? false)
        ? rawPaymentStatusText.toString().trim()
        : getPaymentStatusText(normalizedPaymentStatus);

    // ========= payment method =========
    final rawPaymentMethod =
        (json['payment_method'] ??
                json['paymentMethod'] ??
                json['payment_type'] ??
                json['paymentType'] ??
                json['payment_channel'] ??
                json['channel'] ??
                json['provider'] ??
                json['payment_gateway'] ??
                json['gateway'] ??
                json['method'] ??
                json['payment'] ??
                json['payment_method_name'] ??
                json['paymentMethodName'] ??
                json['payment_source'] ??
                json['paymentSource'] ??
                json['cash_method'] ??
                json['metode_pembayaran'] ??
                json['metodePembayaran'] ??
                json['transaction_payment_method'] ??
                '')
            .toString()
            .trim();

    // ========= flags/type =========
    final isPos =
        _parseBool(json['is_pos_transaction']) ??
        _parseBool(json['isPosTransaction']) ??
        false;
    final isBooking =
        _parseBool(json['is_booking_transaction']) ??
        _parseBool(json['isBookingTransaction']) ??
        false;

    final type = isPos
        ? 'pos'
        : isBooking
        ? 'booking'
        : _inferTransactionType(id);

    return Transaction(
      id: id,
      transactionDate: txDate,
      cashierName: _cleanText(cashierName),
      customerName: _cleanText(customerName),
      paymentStatus: normalizedPaymentStatus,
      paymentStatusText: paymentStatusText,
      grandTotal: _parseGrandTotal(json, details),
      paymentMethod: rawPaymentMethod.isNotEmpty ? rawPaymentMethod : null,
      customerPhone: _cleanText(customerPhone),
      orderId:
          (json['order_id'] ??
                  json['orderId'] ??
                  json['orderID'] ??
                  json['orderId'])
              ?.toString(),
      paymentDate: paymentDt,
      saleEventName:
          json['sale_event_name']?.toString() ??
          json['saleEventName']?.toString() ??
          json['event']?.toString() ??
          json['event_name']?.toString() ??
          json['eventName']?.toString() ??
          json['nama_event']?.toString() ??
          json['title']?.toString(),
      locationName:
          json['location_name']?.toString() ??
          json['locationName']?.toString() ??
          json['location']?.toString() ??
          json['nama_lokasi']?.toString() ??
          json['namaLokasi']?.toString(),
      locationId: parseInt(
        json['location_id'] ??
            json['locationId'] ??
            json['lokasiId'] ??
            json['lokasi_id'],
      ),
      createdAt: createdAtDt,
      checkinAt: checkinAtDt,
      checkinCashierName: _cleanText(checkinCashierName),
      cashReceived: parseInt(json['cash_received'] ?? json['cashReceived']),
      cashChange: parseInt(json['cash_change'] ?? json['cashChange']),
      details: details,
      transactionType: type,
      isPosTransaction: isPos,
      isBookingTransaction: isBooking,
      eventNameFromApi:
          json['event_name']?.toString() ??
          json['eventName']?.toString() ??
          json['nama_event']?.toString() ??
          json['namaEvent']?.toString() ??
          json['title']?.toString() ??
          json['event_title']?.toString() ??
          json['eventTitle']?.toString() ??
          json['name']?.toString(),
      eventLocationName:
          json['event_location_name']?.toString() ??
          json['eventLocationName']?.toString() ??
          json['lokasi_event']?.toString() ??
          json['lokasiEvent']?.toString() ??
          json['location']?.toString(),
      eventLocationAddress:
          json['event_location_address']?.toString() ??
          json['eventLocationAddress']?.toString() ??
          json['alamat_lokasi']?.toString() ??
          json['alamatLokasi']?.toString(),
      addOnsTotalFromApi: _parseAddOnsTotalFromApi(json),
      addOnsJson: _parseAddOnsJson(json),
      addOns: (json['add_ons'] as List<dynamic>? ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      qty: parseInt(json['qty'] ?? json['Qty']),
      companionQty: parseInt(json['companion_qty'] ?? json['companionQty']),
      usedQty: parseInt(json['used_qty'] ?? json['usedQty']),
      packageName: () {
        final v =
            (json['package_name'] ?? json['packageName'])?.toString().trim() ??
            '';
        return v.isNotEmpty ? v : null;
      }(),
      bookingDateFromApi: _parseDt(json['booking_date'] ?? json['bookingDate']),
    );
  }

  // =====================
  // UI Helpers
  // =====================
  CustomerTransactionDetail? get firstDetail =>
      details.isNotEmpty ? details.first : null;
  CustomerSaleEvent? get saleEvent => firstDetail?.saleEvent;

  /// ✅ bookingDate - returns createdAt as fallback (for weekend/weekday pricing)
  DateTime get bookingDate =>
      bookingDateFromApi ?? createdAt ?? transactionDate;

  String get paymentMethodLabel {
    final normalized = normalizePaymentMethod(paymentMethod);
    if (normalized.isNotEmpty) return normalized;

    if (transactionType == 'booking') return 'NON-TUNAI';
    return 'POS';
  }

  String get eventName {
    final a = (eventNameFromApi ?? '').trim();
    if (_isGoodText(a)) return a;

    final b = (saleEventName ?? '').trim();
    if (_isGoodText(b)) return b;

    for (final detail in details) {
      final dn = (detail.saleEvent.name).trim();
      if (_isGoodText(dn) && dn != 'Unknown Event') return dn;
    }
    return '-';
  }

  String get lokasiName {
    final a = (eventLocationName ?? '').trim();
    if (_isGoodText(a)) {
      return a;
    }

    final seLoc = (saleEvent?.displayLocationName ?? '').trim();
    if (_isGoodText(seLoc)) {
      return seLoc;
    }

    final old = (locationName ?? '').trim();
    return _isGoodText(old) ? old : '-';
  }

  String get alamatLokasi {
    final a = (eventLocationAddress ?? '').trim();
    if (_isGoodText(a)) return a;

    final addr = (saleEvent?.displayAddress ?? '').trim();
    return _isGoodText(addr) ? addr : '-';
  }

  double? get latitude => saleEvent?.location?.latitude;
  double? get longitude => saleEvent?.location?.longitude;

  List<CustomerTicket> get allTickets {
    final out = <CustomerTicket>[];
    for (final d in details) {
      out.addAll(d.tickets);
    }
    return out;
  }

  int get totalTicketCount {
    // Priority 1: Use qty + companionQty from API list endpoint (new fields)
    if (qty != null && qty! > 0) {
      return qty! + (companionQty ?? 0);
    }

    // Priority 2: Use ticket objects if available
    final byTickets = allTickets.length;
    if (byTickets > 0) return byTickets;

    // Priority 3: Fallback to details
    int byQty = 0;
    for (final d in details) {
      byQty += d.qty + d.companionQty;
    }
    return byQty;
  }

  int get usedTicketCount {
    // Priority 1: Use usedQty from API list endpoint (new field)
    if (usedQty != null && usedQty! > 0) {
      return usedQty!;
    }

    // Priority 2: Fallback to counting from ticket objects
    return allTickets
        .where((t) => t.statusSafe.toLowerCase().trim() == 'used')
        .length;
  }

  int get remainingTicketCount => totalTicketCount - usedTicketCount;

  /// =====================
  /// ✅ Add-Ons Total (FULL SAFE)
  /// - prefer compute from details (if present)
  /// - fallback to backend totals (if any)
  /// =====================
  int get addOnsTotal {
    // 1) kalau details ada -> hitung dari details (paling akurat per transaksi)
    if (details.isNotEmpty) {
      int total = 0;

      for (final d in details) {
        if (!_detailLooksLikeAddon(d)) continue;

        // prioritas line total
        final lineTotal = _toInt0(
          _safeRead(d, const ['total', 'lineTotal', 'subtotal']),
        );

        if (lineTotal > 0) {
          total += lineTotal;
          continue;
        }

        final price = d.priceAtTransaction;

        final qty = _toInt0(_safeRead(d, const ['qty', 'quantity'])) > 0
            ? _toInt0(_safeRead(d, const ['qty', 'quantity']))
            : d.qty > 0
            ? d.qty
            : 1;

        final companionQty = _toInt0(
          _safeRead(d, const ['companionQty', 'companion_qty']),
        );

        total += (price) * (qty + companionQty);
      }

      if (total > 0) return total;
    }

    // 2) fallback: kalau backend punya total add-ons
    final api = addOnsTotalFromApi ?? 0;
    if (api > 0) return api;

    // 3) default 0
    return 0;
  }

  /// =====================
  /// ✅ Add-Ons Quantity
  /// - count from details if available
  /// - fallback to addOnsTotalFromApi (treating it as quantity based on API response)
  /// =====================
  int get addOnsQty {
    // 1) Count from details if available
    if (details.isNotEmpty) {
      int qty = 0;

      for (final d in details) {
        if (!_detailLooksLikeAddon(d)) continue;

        // Get qty from detail
        final detailQty = _toInt0(_safeRead(d, const ['qty', 'quantity']));
        if (detailQty > 0) {
          qty += detailQty;
          continue;
        }

        // Fallback to d.qty
        if (d.qty > 0) {
          qty += d.qty;
        }
      }

      if (qty > 0) return qty;
    }

    // 2) Fallback: use addOnsTotalFromApi as quantity (based on user's API response)
    final api = addOnsTotalFromApi ?? 0;
    if (api > 0) return api;

    // 3) Default 0
    return 0;
  }

  /// heuristik deteksi addon yang aman terhadap model berbeda-beda
  static bool _detailLooksLikeAddon(CustomerTransactionDetail d) {
    final type =
        (_safeRead(d, const [
                  'type',
                  'itemType',
                  'item_type',
                  'detailType',
                  'detail_type',
                  'productType',
                  'product_type',
                ]) ??
                '')
            .toString()
            .trim()
            .toUpperCase();

    final name =
        (_safeRead(d, const [
                  'name',
                  'title',
                  'itemName',
                  'item_name',
                  'productName',
                  'product_name',
                ]) ??
                '')
            .toString()
            .trim()
            .toLowerCase();

    final isAddOnFlag = _parseBool(
      _safeRead(d, const [
        'isAddOn',
        'is_add_on',
        'is_addon',
        'addon',
        'add_on',
      ]),
    );

    if (isAddOnFlag == true) return true;

    if (type.contains('ADD')) {
      // ADD_ON / ADDON / ADD-ON / ADDONS
      if (type.contains('ADDON') ||
          type.contains('ADD_ON') ||
          type.contains('ADD-ON')) {
        return true;
      }
      // beberapa backend pakai "ADDONS"
      if (type.contains('ADDONS')) return true;
    }

    // fallback heuristik name
    if (name.contains('add-on') ||
        name.contains('addon') ||
        name.contains('add on')) {
      return true;
    }

    return false;
  }

  /// baca property secara aman (kalau modelnya beda)
  /// - mencoba akses getter property via dynamic (noSuchMethod safe) menggunakan try/catch
  static dynamic _safeRead(Object obj, List<String> keys) {
    for (final k in keys) {
      try {
        final v = (obj as dynamic).__jsonLikeValue(k);
        if (v != null) return v;
      } catch (_) {
        // ignore
      }

      // fallback: coba akses property langsung
      try {
        final v = (obj as dynamic).toJson?.call();
        if (v is Map && v.containsKey(k)) return v[k];
      } catch (_) {
        // ignore
      }

      // terakhir: direct property access (kalau field nya ada)
      try {
        final v = (obj as dynamic).toMap?.call();
        if (v is Map && v.containsKey(k)) return v[k];
      } catch (_) {
        // ignore
      }

      try {
        final v = (obj as dynamic)[k];
        if (v != null) return v;
      } catch (_) {
        // ignore
      }
    }
    return null;
  }

  String get formattedPaymentDate {
    if (paymentDate == null) return '-';
    return DateFormat('dd MMMM yyyy, HH:mm:ss', 'id_ID').format(paymentDate!);
  }

  bool get isPaid => paymentStatus.trim().toUpperCase() == 'PAID';

  static String getPaymentStatusText(String paymentStatus) {
    final status = paymentStatus.toUpperCase().trim();
    switch (status) {
      case 'PAID':
        return 'Sudah Bayar';
      case 'PENDING':
        return 'Menunggu Pembayaran';
      case 'FAILED':
        return 'Pembayaran Gagal';
      case 'CANCELLED':
      case 'CANCEL':
        return 'Pembayaran Dibatalkan';
      case 'EXPIRED':
        return 'Pembayaran Kadaluarsa';
      case 'REFUND':
        return 'Dana Dikembalikan';
      default:
        return paymentStatus;
    }
  }

  String get operatorLabel {
    final op = (cashierName ?? '').trim();
    return _isGoodText(op) ? op : '-';
  }

  String get cashierDisplay {
    final scan = (checkinCashierName ?? '').trim();
    final cashier = (cashierName ?? '').trim();

    final cleanCashier = _isGoodText(cashier) ? cashier : '';
    final cleanScan = _isGoodText(scan) ? scan : '';

    if (cleanScan.isNotEmpty) return cleanScan;
    if (cleanCashier.isNotEmpty) return cleanCashier;
    return '-';
  }

  // =====================
  // internal helpers
  // =====================
  static String? _cleanText(String? s) {
    final v = (s ?? '').trim();
    if (!_isGoodText(v)) return null;
    return v;
  }

  static bool _isGoodText(String s) {
    final v = s.trim();
    if (v.isEmpty) return false;
    if (v == '-') return false;
    if (v.toLowerCase() == 'null') return false;
    return true;
  }

  static bool _sameIsoInstant(DateTime a, DateTime b) {
    return a.toUtc().millisecondsSinceEpoch == b.toUtc().millisecondsSinceEpoch;
  }
}

// =====================
// Extension helpers for gate cashier
// =====================
extension GateCashierExt on Transaction {
  String get gateCashierLabel {
    final usedTicket = allTickets.firstWhere(
      (t) => t.statusSafe.toLowerCase().trim() == 'used',
      orElse: () => const CustomerTicket(),
    );

    if (usedTicket.statusSafe.toLowerCase().trim() != 'used') {
      return 'Belum di-scan';
    }

    if (usedTicket.scannerName.isNotEmpty) {
      return usedTicket.scannerName;
    }

    return 'Sudah di-scan (kasir tidak terekam)';
  }

  String get gateScannedAtLabel {
    final used = allTickets.firstWhere(
      (t) => t.statusSafe.toLowerCase().trim() == 'used',
      orElse: () => const CustomerTicket(),
    );
    if (used.usedAt == null) return '';
    return DateFormat(
      'd MMMM yyyy, HH:mm',
      'id_ID',
    ).format(toWib(used.usedAt!));
  }
}

// ✅ Safe WIB conversion (avoids double-convert if DateTime already has offset)
DateTime toWib(DateTime dt) {
  if (!dt.isUtc) return dt;
  return dt.add(const Duration(hours: 7));
}

/// ---------------------------------------------------------
/// NOTE:
/// Ini extension kecil supaya _safeRead bisa coba ambil value
/// dari object detail tanpa tau bentuk modelnya.
/// Kalau model detail kamu TIDAK punya ini, tetap aman.
/// ---------------------------------------------------------
extension _JsonLikeAccessor on Object {}
