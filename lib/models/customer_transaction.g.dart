// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_transaction.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerTransaction _$CustomerTransactionFromJson(Map<String, dynamic> json) =>
    CustomerTransaction(
      id: json['id'] as String,
      user: json['user'] == null
          ? null
          : CustomerUser.fromJson(json['user'] as Map<String, dynamic>),
      transactionDate: DateTime.parse(json['transaction_date'] as String),
      grandTotal: (json['grand_total'] as num).toInt(),
      paymentStatus: json['payment_status'] as String,
      paymentMethod: json['payment_method'] as String?,
      customerPhone: json['customer_phone'] as String?,
      cashierName: json['cashier_name'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      details: (json['details'] as List<dynamic>)
          .map(
            (e) =>
                CustomerTransactionDetail.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      orderId: json['order_id'] as String?,
    );

Map<String, dynamic> _$CustomerTransactionToJson(
  CustomerTransaction instance,
) => <String, dynamic>{
  'id': instance.id,
  'user': instance.user?.toJson(),
  'transaction_date': instance.transactionDate.toIso8601String(),
  'grand_total': instance.grandTotal,
  'payment_status': instance.paymentStatus,
  'payment_method': instance.paymentMethod,
  'customer_phone': instance.customerPhone,
  'cashier_name': instance.cashierName,
  'created_at': instance.createdAt.toIso8601String(),
  'updated_at': instance.updatedAt.toIso8601String(),
  'details': instance.details.map((e) => e.toJson()).toList(),
  'order_id': instance.orderId,
};

CustomerTransactionDetail _$CustomerTransactionDetailFromJson(
  Map<String, dynamic> json,
) => CustomerTransactionDetail(
  id: json['id'] as String,
  saleEvent: CustomerSaleEvent.fromJson(
    json['sale_event'] as Map<String, dynamic>,
  ),
  qty: (json['qty'] as num).toInt(),
  companionQty: (json['companion_qty'] as num).toInt(),
  priceAtTransaction: (json['price_at_transaction'] as num).toInt(),
  total: (json['total'] as num).toInt(),
  tickets: (json['tickets'] as List<dynamic>?)
      ?.map((e) => CustomerTicket.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$CustomerTransactionDetailToJson(
  CustomerTransactionDetail instance,
) => <String, dynamic>{
  'id': instance.id,
  'sale_event': instance.saleEvent.toJson(),
  'qty': instance.qty,
  'companion_qty': instance.companionQty,
  'price_at_transaction': instance.priceAtTransaction,
  'total': instance.total,
  'tickets': instance.tickets?.map((e) => e.toJson()).toList(),
};

CustomerSaleEvent _$CustomerSaleEventFromJson(Map<String, dynamic> json) =>
    CustomerSaleEvent(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      price: (json['price'] as num).toInt(),
      description: json['description'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );

Map<String, dynamic> _$CustomerSaleEventToJson(CustomerSaleEvent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'price': instance.price,
      'description': instance.description,
      'created_at': instance.createdAt.toIso8601String(),
      'updated_at': instance.updatedAt.toIso8601String(),
    };

CustomerTicket _$CustomerTicketFromJson(Map<String, dynamic> json) =>
    CustomerTicket(
      id: json['id'] as String,
      qrCode: json['qr_code'] as String,
      status: json['status'] as String,
    );

Map<String, dynamic> _$CustomerTicketToJson(CustomerTicket instance) =>
    <String, dynamic>{
      'id': instance.id,
      'qr_code': instance.qrCode,
      'status': instance.status,
    };

CustomerUser _$CustomerUserFromJson(Map<String, dynamic> json) => CustomerUser(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  username: json['username'] as String,
  email: json['email'] as String,
  phone: json['phone'] as String,
  role: json['role'] as String?,
  isActive: json['is_active'] as bool,
  shift: json['shift'] as String?,
);

Map<String, dynamic> _$CustomerUserToJson(CustomerUser instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'username': instance.username,
      'email': instance.email,
      'phone': instance.phone,
      'role': instance.role,
      'is_active': instance.isActive,
      'shift': instance.shift,
    };
