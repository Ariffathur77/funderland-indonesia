import 'package:json_annotation/json_annotation.dart';

part 'transaction.g.dart';

@JsonSerializable(explicitToJson: true)
class Transaction {
  final String id;

  @JsonKey(name: 'transaction_date')
  final DateTime transactionDate;

  @JsonKey(name: 'cashier_name')
  final String? cashierName;

  @JsonKey(name: 'customer_name')
  final String? customerName;

  @JsonKey(name: 'grand_total')
  final int grandTotal;

  @JsonKey(name: 'payment_status')
  final String paymentStatus;

  @JsonKey(name: 'payment_method')
  final String? paymentMethod;

  @JsonKey(name: 'customer_phone')
  final String? customerPhone;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  final List<TransactionDetail> details;

  @JsonKey(name: 'order_id')
  final String? orderId;

  Transaction({
    required this.id,
    required this.transactionDate,
    this.cashierName,
    this.customerName,
    required this.grandTotal,
    required this.paymentStatus,
    this.paymentMethod,
    this.customerPhone,
    required this.createdAt,
    required this.updatedAt,
    required this.details,
    this.orderId,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) =>
      _$TransactionFromJson(json);

  Map<String, dynamic> toJson() => _$TransactionToJson(this);

  // Computed properties for compatibility
  String get eventName {
    if (details.isNotEmpty) {
      return details.first.saleEvent.name;
    }
    return 'Unknown Event';
  }

  DateTime get bookingDate => transactionDate;

  int get totalAmount => grandTotal;

  List<String> get ticketQRCodes {
    final qrCodes = <String>[];
    for (final detail in details) {
      if (detail.tickets != null) {
        for (final ticket in detail.tickets!) {
          qrCodes.add(ticket.qrCode);
        }
      }
    }
    return qrCodes;
  }
}

@JsonSerializable(explicitToJson: true)
class TransactionDetail {
  final String id;

  @JsonKey(name: 'sale_event')
  final SaleEvent saleEvent;

  final int qty;

  @JsonKey(name: 'companion_qty')
  final int companionQty;

  @JsonKey(name: 'price_at_transaction')
  final int priceAtTransaction;

  final int total;
  final List<Ticket>? tickets;

  TransactionDetail({
    required this.id,
    required this.saleEvent,
    required this.qty,
    required this.companionQty,
    required this.priceAtTransaction,
    required this.total,
    this.tickets,
  });

  factory TransactionDetail.fromJson(Map<String, dynamic> json) =>
      _$TransactionDetailFromJson(json);

  Map<String, dynamic> toJson() => _$TransactionDetailToJson(this);
}

@JsonSerializable()
class SaleEvent {
  final int id;
  final String name;
  final int price;
  final String description;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  SaleEvent({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SaleEvent.fromJson(Map<String, dynamic> json) =>
      _$SaleEventFromJson(json);

  Map<String, dynamic> toJson() => _$SaleEventToJson(this);
}

@JsonSerializable()
class Ticket {
  final String id;

  @JsonKey(name: 'qr_code')
  final String qrCode;

  final String status;

  Ticket({required this.id, required this.qrCode, required this.status});

  factory Ticket.fromJson(Map<String, dynamic> json) => _$TicketFromJson(json);

  Map<String, dynamic> toJson() => _$TicketToJson(this);
}
