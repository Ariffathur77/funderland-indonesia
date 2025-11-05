import 'package:json_annotation/json_annotation.dart';

part 'customer_transaction.g.dart';

@JsonSerializable(explicitToJson: true)
class CustomerTransaction {
  final String id;

  @JsonKey(name: 'user')
  final CustomerUser? user;

  @JsonKey(name: 'transaction_date')
  final DateTime transactionDate;

  @JsonKey(name: 'grand_total')
  final int grandTotal;

  @JsonKey(name: 'payment_status')
  final String paymentStatus;

  @JsonKey(name: 'payment_method')
  final String? paymentMethod;

  @JsonKey(name: 'customer_phone')
  final String? customerPhone;

  @JsonKey(name: 'cashier_name')
  final String? cashierName;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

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
    required this.createdAt,
    required this.updatedAt,
    required this.details,
    this.orderId,
  });

  factory CustomerTransaction.fromJson(Map<String, dynamic> json) =>
      _$CustomerTransactionFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerTransactionToJson(this);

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

  String get displayCustomerName => user?.name ?? 'Unknown Customer';
  String get displayCashierName => cashierName ?? 'Unknown Cashier';
  String get phoneNumber => customerPhone ?? user?.phone ?? 'N/A';
}

@JsonSerializable(explicitToJson: true)
class CustomerTransactionDetail {
  final String id;

  @JsonKey(name: 'sale_event')
  final CustomerSaleEvent saleEvent;

  final int qty;

  @JsonKey(name: 'companion_qty')
  final int companionQty;

  @JsonKey(name: 'price_at_transaction')
  final int priceAtTransaction;

  final int total;
  final List<CustomerTicket>? tickets;

  CustomerTransactionDetail({
    required this.id,
    required this.saleEvent,
    required this.qty,
    required this.companionQty,
    required this.priceAtTransaction,
    required this.total,
    this.tickets,
  });

  factory CustomerTransactionDetail.fromJson(Map<String, dynamic> json) =>
      _$CustomerTransactionDetailFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerTransactionDetailToJson(this);
}

@JsonSerializable()
class CustomerSaleEvent {
  final int id;
  final String name;
  final int price;
  final String description;

  @JsonKey(name: 'created_at')
  final DateTime createdAt;

  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  CustomerSaleEvent({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CustomerSaleEvent.fromJson(Map<String, dynamic> json) =>
      _$CustomerSaleEventFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerSaleEventToJson(this);
}

@JsonSerializable()
class CustomerTicket {
  final String id;

  @JsonKey(name: 'qr_code')
  final String qrCode;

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
  final int id;
  final String name;
  final String username;
  final String email;
  final String phone;
  final String? role;

  @JsonKey(name: 'is_active')
  final bool isActive;

  final String? shift;

  CustomerUser({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    this.role,
    required this.isActive,
    this.shift,
  });

  factory CustomerUser.fromJson(Map<String, dynamic> json) =>
      _$CustomerUserFromJson(json);

  Map<String, dynamic> toJson() => _$CustomerUserToJson(this);
}
