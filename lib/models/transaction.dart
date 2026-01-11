import 'package:funderland_indonesia/models/customer_transaction.dart';

class Transaction {
  final String id;
  final DateTime transactionDate;
  final String? cashierName;
  final String? customerName;
  final int? grandTotal; // bisa null kalau belum paid
  final String paymentStatus;
  final String? paymentMethod;
  final String? customerPhone;
  final String? orderId;

  // ✅ details berisi sale_event + tickets (pakai model yang sama)
  final List<CustomerTransactionDetail> details;

  Transaction({
    required this.id,
    required this.transactionDate,
    required this.paymentStatus,
    this.cashierName,
    this.customerName,
    this.grandTotal,
    this.paymentMethod,
    this.customerPhone,
    this.orderId,
    this.details = const <CustomerTransactionDetail>[],
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId == null ? '' : rawId.toString();

    final rawDate =
        (json['transaction_date'] ??
                json['transactionDate'] ??
                json['created_at'] ??
                json['createdAt'])
            ?.toString();

    final txDate = rawDate != null && rawDate.isNotEmpty
        ? DateTime.parse(rawDate)
        : DateTime.fromMillisecondsSinceEpoch(0);

    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    final rawDetails = json['details'];
    final details = <CustomerTransactionDetail>[];
    if (rawDetails is List) {
      for (final item in rawDetails) {
        if (item is Map<String, dynamic>) {
          details.add(CustomerTransactionDetail.fromJson(item));
        }
      }
    }

    return Transaction(
      id: id,
      transactionDate: txDate,
      cashierName: (json['cashier_name'] ?? json['cashierName'])?.toString(),
      customerName: (json['customer_name'] ?? json['customerName'])?.toString(),
      grandTotal: parseInt(json['grand_total'] ?? json['grandTotal']),
      paymentStatus: (json['payment_status'] ?? json['paymentStatus'] ?? '')
          .toString(),
      paymentMethod: (json['payment_method'] ?? json['paymentMethod'])
          ?.toString(),
      customerPhone: (json['customer_phone'] ?? json['customerPhone'])
          ?.toString(),
      orderId: (json['order_id'] ?? json['orderId'])?.toString(),
      details: details,
    );
  }

  // =====================
  // Helpers untuk UI
  // =====================
  CustomerTransactionDetail? get firstDetail =>
      details.isNotEmpty ? details.first : null;

  CustomerSaleEvent? get saleEvent => firstDetail?.saleEvent;

  String get eventName => saleEvent?.name ?? '-';

  String get lokasiName => saleEvent?.displayLocationName ?? '-';

  String get alamatLokasi => saleEvent?.displayAddress ?? '-';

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
    final byTickets = allTickets.length;
    if (byTickets > 0) return byTickets;

    int byQty = 0;
    for (final d in details) {
      byQty += d.qty + d.companionQty;
    }
    return byQty;
  }
}
