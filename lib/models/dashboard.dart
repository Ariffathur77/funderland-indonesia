import 'package:json_annotation/json_annotation.dart';
part 'dashboard.g.dart';

@JsonSerializable()
class ChartDataPoint {
  final String day;
  final double value;

  ChartDataPoint({required this.day, required this.value});

  factory ChartDataPoint.fromJson(Map<String, dynamic> json) =>
      _$ChartDataPointFromJson(json);
  Map<String, dynamic> toJson() => _$ChartDataPointToJson(this);
}

@JsonSerializable()
class DashboardSummary {
  @JsonKey(name: 'pendapatan_hari_ini')
  final int? pendapatanHariIni;
  @JsonKey(name: 'total_transaksi')
  final int? totalTransaksi;
  @JsonKey(name: 'event_aktif')
  final int? eventAktif;
  @JsonKey(name: 'total_pengguna')
  final int? totalPengguna;
  @JsonKey(name: 'grafik_mingguan', defaultValue: [])
  final List<ChartDataPoint> grafikMingguan;
  @JsonKey(name: 'recent_transactions', defaultValue: [])
  final List<RecentTransaction>? recentTransactions;

  DashboardSummary({
    this.pendapatanHariIni,
    this.totalTransaksi,
    this.eventAktif,
    this.totalPengguna,
    required this.grafikMingguan,
    this.recentTransactions,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) =>
      _$DashboardSummaryFromJson(json);
  Map<String, dynamic> toJson() => _$DashboardSummaryToJson(this);
}

@JsonSerializable()
class RecentTransaction {
  @JsonKey(name: 'order_id')
  final String? orderId;
  @JsonKey(name: 'total_amount')
  final int? totalAmount;
  final String? status;
  @JsonKey(name: 'created_at')
  final DateTime? createdAt;

  // New fields from backend update
  final RecentTransactionEvent? event;
  @JsonKey(name: 'ticket_quantity')
  final int? ticketQuantity;
  @JsonKey(name: 'companion_quantity')
  final int? companionQuantity;
  final String? location; // Location field from API response
  final Map<String, dynamic>? cashier; // Cashier data from API response
  @JsonKey(name: 'payment_method')
  final String? paymentMethod; // Payment method field

  // New fields from latest backend update
  @JsonKey(name: 'customer_name')
  final String? customerName;
  @JsonKey(name: 'customer_phone')
  final String? customerPhone;
  @JsonKey(name: 'transaction_date')
  final DateTime? transactionDate;
  @JsonKey(name: 'price_at_transaction')
  final int? priceAtTransaction;
  @JsonKey(name: 'companion_price_at_transaction')
  final int? companionPriceAtTransaction;
  @JsonKey(name: 'total_tickets')
  final int? totalTickets;
  @JsonKey(name: 'transaction_type')
  final String? transactionType;
  @JsonKey(name: 'is_booking_transaction')
  final bool? isBookingTransaction;
  @JsonKey(name: 'is_pos_transaction')
  final bool? isPosTransaction;

  // New fields for transaction details
  final List<Map<String, dynamic>>? details;
  final List<Map<String, dynamic>>? tickets;

  // PERBAIKAN: Nama constructor harus sama dengan nama class
  const RecentTransaction({
    this.orderId,
    this.totalAmount,
    this.status,
    this.createdAt,
    this.event,
    this.ticketQuantity,
    this.companionQuantity,
    this.location,
    this.cashier,
    this.paymentMethod,
    this.customerName,
    this.customerPhone,
    this.transactionDate,
    this.priceAtTransaction,
    this.companionPriceAtTransaction,
    this.totalTickets,
    this.transactionType,
    this.isBookingTransaction,
    this.isPosTransaction,
    this.details,
    this.tickets,
  });

  // PERBAIKAN: Nama factory dan fungsi generated harus sesuai dengan class
  factory RecentTransaction.fromJson(Map<String, dynamic> json) =>
      _$RecentTransactionFromJson(json);

  // PERBAIKAN: Nama method dan fungsi generated harus sesuai dengan class
  Map<String, dynamic> toJson() => _$RecentTransactionToJson(this);
}

@JsonSerializable()
class RecentTransactionEvent {
  final int? id;
  final String? name;
  @JsonKey(name: 'ticket_price')
  final int? ticketPrice;
  @JsonKey(name: 'companion_ticket_price')
  final int? companionTicketPrice;
  @JsonKey(name: 'free_companion')
  final bool? freeCompanion;

  const RecentTransactionEvent({
    this.id,
    this.name,
    this.ticketPrice,
    this.companionTicketPrice,
    this.freeCompanion,
  });

  factory RecentTransactionEvent.fromJson(Map<String, dynamic> json) =>
      _$RecentTransactionEventFromJson(json);

  Map<String, dynamic> toJson() => _$RecentTransactionEventToJson(this);
}
