// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_transaction.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerTransaction _$CustomerTransactionFromJson(Map<String, dynamic> json) =>
    CustomerTransaction(
      id: json['id'] == null ? '' : _idFromJson(json['id']),
      user: _userFromJson(json['user']),
      transactionDate: _dateFromJson(json['transaction_date']),
      grandTotal: _nullableIntFromJson(json['grand_total']),
      paymentStatus: json['payment_status'] as String? ?? 'Tidak Diketahui',
      paymentMethod: json['payment_method'] as String?,
      customerPhone: json['customer_phone'] as String?,
      cashierName: json['cashier_name'] as String?,
      customerName: json['customer_name'] as String?,
      createdAt: _dateFromJson(json['created_at']),
      updatedAt: _dateFromJson(json['updated_at']),
      details: _detailsFromJson(json['details']),
      orderId: json['order_id'] as String?,
      checkinCashierName: json['checkin_cashier_name'] as String?,
      paymentDate: _dateFromJson(json['payment_date']),
      eventNameFromApi: json['event_name'] as String?,
      packageName: json['package_name'] as String?,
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
  'customer_name': instance.customerName,
  'created_at': instance.createdAt.toIso8601String(),
  'updated_at': instance.updatedAt.toIso8601String(),
  'details': instance.details.map((e) => e.toJson()).toList(),
  'order_id': instance.orderId,
  'checkin_cashier_name': instance.checkinCashierName,
  'payment_date': instance.paymentDate?.toIso8601String(),
  'event_name': instance.eventNameFromApi,
  'package_name': instance.packageName,
};

CustomerTransactionDetail _$CustomerTransactionDetailFromJson(
  Map<String, dynamic> json,
) => CustomerTransactionDetail(
  id: json['id'] as String,
  saleEvent: CustomerSaleEvent.fromJson(
    json['sale_event'] as Map<String, dynamic>,
  ),
  qty: json['qty'] == null ? 0 : _intFromJson(json['qty']),
  companionQty: json['companion_qty'] == null
      ? 0
      : _intFromJson(json['companion_qty']),
  priceAtTransaction: json['price_at_transaction'] == null
      ? 0
      : _intFromJson(json['price_at_transaction']),
  companionPriceAtTransaction: json['companion_price_at_transaction'] == null
      ? 0
      : _intFromJson(json['companion_price_at_transaction']),
  total: json['total'] == null ? 0 : _intFromJson(json['total']),
  tickets: _ticketsFromJson(json['tickets']),
);

Map<String, dynamic> _$CustomerTransactionDetailToJson(
  CustomerTransactionDetail instance,
) => <String, dynamic>{
  'id': instance.id,
  'sale_event': instance.saleEvent.toJson(),
  'qty': instance.qty,
  'companion_qty': instance.companionQty,
  'price_at_transaction': instance.priceAtTransaction,
  'companion_price_at_transaction': instance.companionPriceAtTransaction,
  'total': instance.total,
  'tickets': instance.tickets.map((e) => e.toJson()).toList(),
};

CustomerLocation _$CustomerLocationFromJson(Map<String, dynamic> json) =>
    CustomerLocation(
      id: json['id'] == null ? 0 : _intFromJson(json['id']),
      name: json['name'] as String? ?? '',
      address: json['address'] as String? ?? '',
      latitude: _doubleFromJson(json['latitude']),
      longitude: _doubleFromJson(json['longitude']),
    );

Map<String, dynamic> _$CustomerLocationToJson(CustomerLocation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'address': instance.address,
      'latitude': instance.latitude,
      'longitude': instance.longitude,
    };

CustomerSaleEvent _$CustomerSaleEventFromJson(Map<String, dynamic> json) =>
    CustomerSaleEvent(
      id: json['id'] == null ? 0 : _intFromJson(json['id']),
      name: json['name'] as String? ?? 'Unknown Event',
      price: json['price'] == null ? 0 : _intFromJson(json['price']),
      weekendPrice: (json['weekend_price'] as num?)?.toInt() ?? 0,
      description: json['description'] as String?,
      locationId: _nullableIntFromJson(json['location_id']),
      locationName: json['location_name'] as String?,
      location: _locationFromJson(json['location']),
      createdAt: _dateFromJson(json['created_at']),
      updatedAt: _dateFromJson(json['updated_at']),
      dayType: json['day_type'] as String?,
      eventManagementId: _nullableIntFromJson(json['event_management_id']),
    );

Map<String, dynamic> _$CustomerSaleEventToJson(CustomerSaleEvent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'price': instance.price,
      'weekend_price': instance.weekendPrice,
      'description': instance.description,
      'location_id': instance.locationId,
      'location_name': instance.locationName,
      'location': instance.location?.toJson(),
      'created_at': instance.createdAt.toIso8601String(),
      'updated_at': instance.updatedAt.toIso8601String(),
      'day_type': instance.dayType,
      'event_management_id': instance.eventManagementId,
    };

CustomerTicket _$CustomerTicketFromJson(Map<String, dynamic> json) =>
    CustomerTicket(
      id: _nullableIntFromJson(json['id']),
      qrCode: json['qr_code'] as String?,
      code: json['code'] as String?,
      qrImage: json['qr_image'] as String?,
      status: json['status'] as String?,
      usedByName: json['used_by_name'] as String?,
      cashierName: json['cashier_name'] as String?,
      usedAt: _nullableDateFromJson(json['used_at']),
      usedById: _nullableIntFromJson(json['used_by_id']),
      usedDeviceId: _nullableIntFromJson(json['used_device_id']),
      ticketType: json['ticket_type'] as String?,
    );

Map<String, dynamic> _$CustomerTicketToJson(CustomerTicket instance) =>
    <String, dynamic>{
      'id': instance.id,
      'qr_code': instance.qrCode,
      'code': instance.code,
      'qr_image': instance.qrImage,
      'status': instance.status,
      'used_by_name': instance.usedByName,
      'cashier_name': instance.cashierName,
      'used_at': instance.usedAt?.toIso8601String(),
      'used_by_id': instance.usedById,
      'used_device_id': instance.usedDeviceId,
      'ticket_type': instance.ticketType,
    };

CustomerUser _$CustomerUserFromJson(Map<String, dynamic> json) => CustomerUser(
  id: json['id'] == null ? 0 : _intFromJson(json['id']),
  name: json['name'] as String? ?? '',
  username: json['username'] as String? ?? '',
  email: json['email'] as String?,
  phone: json['phone'] as String?,
  role: json['role'],
  isActive: json['is_active'] as bool? ?? true,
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
