// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transaction.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Transaction _$TransactionFromJson(Map<String, dynamic> json) => Transaction(
  id: json['id'] as String,
  transactionDate: DateTime.parse(json['transaction_date'] as String),
  cashierName: json['cashier_name'] as String?,
  customerName: json['customer_name'] as String?,
  grandTotal: (json['grand_total'] as num).toInt(),
  paymentStatus: json['payment_status'] as String,
  paymentMethod: json['payment_method'] as String?,
  customerPhone: json['customer_phone'] as String?,
  createdAt: DateTime.parse(json['created_at'] as String),
  updatedAt: DateTime.parse(json['updated_at'] as String),
  details: (json['details'] as List<dynamic>)
      .map((e) => TransactionDetail.fromJson(e as Map<String, dynamic>))
      .toList(),
  orderId: json['order_id'] as String?,
);

Map<String, dynamic> _$TransactionToJson(Transaction instance) =>
    <String, dynamic>{
      'id': instance.id,
      'transaction_date': instance.transactionDate.toIso8601String(),
      'cashier_name': instance.cashierName,
      'customer_name': instance.customerName,
      'grand_total': instance.grandTotal,
      'payment_status': instance.paymentStatus,
      'payment_method': instance.paymentMethod,
      'customer_phone': instance.customerPhone,
      'created_at': instance.createdAt.toIso8601String(),
      'updated_at': instance.updatedAt.toIso8601String(),
      'details': instance.details.map((e) => e.toJson()).toList(),
      'order_id': instance.orderId,
    };

TransactionDetail _$TransactionDetailFromJson(Map<String, dynamic> json) =>
    TransactionDetail(
      id: json['id'] as String,
      saleEvent: SaleEvent.fromJson(json['sale_event'] as Map<String, dynamic>),
      qty: (json['qty'] as num).toInt(),
      companionQty: (json['companion_qty'] as num).toInt(),
      priceAtTransaction: (json['price_at_transaction'] as num).toInt(),
      total: (json['total'] as num).toInt(),
      tickets: (json['tickets'] as List<dynamic>?)
          ?.map((e) => Ticket.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$TransactionDetailToJson(TransactionDetail instance) =>
    <String, dynamic>{
      'id': instance.id,
      'sale_event': instance.saleEvent.toJson(),
      'qty': instance.qty,
      'companion_qty': instance.companionQty,
      'price_at_transaction': instance.priceAtTransaction,
      'total': instance.total,
      'tickets': instance.tickets?.map((e) => e.toJson()).toList(),
    };

SaleEvent _$SaleEventFromJson(Map<String, dynamic> json) => SaleEvent(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  price: (json['price'] as num).toInt(),
  description: json['description'] as String,
  createdAt: DateTime.parse(json['created_at'] as String),
  updatedAt: DateTime.parse(json['updated_at'] as String),
);

Map<String, dynamic> _$SaleEventToJson(SaleEvent instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'price': instance.price,
  'description': instance.description,
  'created_at': instance.createdAt.toIso8601String(),
  'updated_at': instance.updatedAt.toIso8601String(),
};

Ticket _$TicketFromJson(Map<String, dynamic> json) => Ticket(
  id: json['id'] as String,
  qrCode: json['qr_code'] as String,
  status: json['status'] as String,
);

Map<String, dynamic> _$TicketToJson(Ticket instance) => <String, dynamic>{
  'id': instance.id,
  'qr_code': instance.qrCode,
  'status': instance.status,
};
