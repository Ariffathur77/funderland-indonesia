// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dashboard.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChartDataPoint _$ChartDataPointFromJson(Map<String, dynamic> json) =>
    ChartDataPoint(
      day: json['day'] as String,
      value: (json['value'] as num).toDouble(),
    );

Map<String, dynamic> _$ChartDataPointToJson(ChartDataPoint instance) =>
    <String, dynamic>{'day': instance.day, 'value': instance.value};

DashboardSummary _$DashboardSummaryFromJson(Map<String, dynamic> json) =>
    DashboardSummary(
      pendapatanHariIni: (json['pendapatan_hari_ini'] as num?)?.toInt(),
      totalTransaksi: (json['total_transaksi'] as num?)?.toInt(),
      eventAktif: (json['event_aktif'] as num?)?.toInt(),
      totalPengguna: (json['total_pengguna'] as num?)?.toInt(),
      grafikMingguan:
          (json['grafik_mingguan'] as List<dynamic>?)
              ?.map((e) => ChartDataPoint.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      recentTransactions:
          (json['recent_transactions'] as List<dynamic>?)
              ?.map(
                (e) => RecentTransaction.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );

Map<String, dynamic> _$DashboardSummaryToJson(DashboardSummary instance) =>
    <String, dynamic>{
      'pendapatan_hari_ini': instance.pendapatanHariIni,
      'total_transaksi': instance.totalTransaksi,
      'event_aktif': instance.eventAktif,
      'total_pengguna': instance.totalPengguna,
      'grafik_mingguan': instance.grafikMingguan,
      'recent_transactions': instance.recentTransactions,
    };

RecentTransaction _$RecentTransactionFromJson(Map<String, dynamic> json) =>
    RecentTransaction(
      orderId: json['order_id'] as String?,
      totalAmount: (json['total_amount'] as num?)?.toInt(),
      status: json['status'] as String?,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'] as String),
      event: json['event'] == null
          ? null
          : RecentTransactionEvent.fromJson(
              json['event'] as Map<String, dynamic>,
            ),
      ticketQuantity: (json['ticket_quantity'] as num?)?.toInt(),
      companionQuantity: (json['companion_quantity'] as num?)?.toInt(),
      location: json['location'] as String?,
      cashier: json['cashier'] as Map<String, dynamic>?,
      paymentMethod: json['payment_method'] as String?,
      customerName: json['customer_name'] as String?,
      customerPhone: json['customer_phone'] as String?,
      transactionDate: json['transaction_date'] == null
          ? null
          : DateTime.parse(json['transaction_date'] as String),
      priceAtTransaction: (json['price_at_transaction'] as num?)?.toInt(),
      companionPriceAtTransaction:
          (json['companion_price_at_transaction'] as num?)?.toInt(),
      totalTickets: (json['total_tickets'] as num?)?.toInt(),
      transactionType: json['transaction_type'] as String?,
      isBookingTransaction: json['is_booking_transaction'] as bool?,
      isPosTransaction: json['is_pos_transaction'] as bool?,
      details: (json['details'] as List<dynamic>?)
          ?.map((e) => e as Map<String, dynamic>)
          .toList(),
      tickets: (json['tickets'] as List<dynamic>?)
          ?.map((e) => e as Map<String, dynamic>)
          .toList(),
    );

Map<String, dynamic> _$RecentTransactionToJson(RecentTransaction instance) =>
    <String, dynamic>{
      'order_id': instance.orderId,
      'total_amount': instance.totalAmount,
      'status': instance.status,
      'created_at': instance.createdAt?.toIso8601String(),
      'event': instance.event,
      'ticket_quantity': instance.ticketQuantity,
      'companion_quantity': instance.companionQuantity,
      'location': instance.location,
      'cashier': instance.cashier,
      'payment_method': instance.paymentMethod,
      'customer_name': instance.customerName,
      'customer_phone': instance.customerPhone,
      'transaction_date': instance.transactionDate?.toIso8601String(),
      'price_at_transaction': instance.priceAtTransaction,
      'companion_price_at_transaction': instance.companionPriceAtTransaction,
      'total_tickets': instance.totalTickets,
      'transaction_type': instance.transactionType,
      'is_booking_transaction': instance.isBookingTransaction,
      'is_pos_transaction': instance.isPosTransaction,
      'details': instance.details,
      'tickets': instance.tickets,
    };

RecentTransactionEvent _$RecentTransactionEventFromJson(
  Map<String, dynamic> json,
) => RecentTransactionEvent(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String?,
  ticketPrice: (json['ticket_price'] as num?)?.toInt(),
  companionTicketPrice: (json['companion_ticket_price'] as num?)?.toInt(),
  freeCompanion: json['free_companion'] as bool?,
);

Map<String, dynamic> _$RecentTransactionEventToJson(
  RecentTransactionEvent instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'ticket_price': instance.ticketPrice,
  'companion_ticket_price': instance.companionTicketPrice,
  'free_companion': instance.freeCompanion,
};
