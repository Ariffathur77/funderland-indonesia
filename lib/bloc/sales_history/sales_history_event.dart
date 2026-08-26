import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/transaction.dart';

/// ✅ Mode untuk SalesHistory: checkin, paid, atau all
enum SalesHistoryMode { checkin, paid, all }

abstract class SalesHistoryEvent extends Equatable {
  const SalesHistoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadSalesHistory extends SalesHistoryEvent {
  final SalesHistoryMode mode;
  final String? currentUserName;
  final String? currentUserPhone;
  final String? searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? locationId;

  final String? paymentCategory;

  /// pagination (dipakai UI list normal)
  final int page;
  final int pageSize;

  /// true kalau user refresh / filter berubah, cache diambil ulang
  final bool forceRefresh;

  /// ✅ NEW:
  /// kalau true => Bloc return SEMUA hasil filtered (buat export PDF/Excel)
  final bool fetchAll;

  const LoadSalesHistory({
    this.mode = SalesHistoryMode.checkin,
    this.currentUserName,
    this.currentUserPhone,
    this.searchQuery,
    this.startDate,
    this.endDate,
    this.locationId,
    this.paymentCategory,
    this.page = 1,
    this.pageSize = 20,
    this.forceRefresh = false,
    this.fetchAll = false,
  });

  @override
  List<Object?> get props => [
    mode,
    currentUserName,
    currentUserPhone,
    searchQuery,
    startDate,
    endDate,
    locationId,
    paymentCategory,
    page,
    pageSize,
    forceRefresh,
    fetchAll,
  ];
}

class ClearSalesHistoryCache extends SalesHistoryEvent {
  const ClearSalesHistoryCache();
}

class LoadSalesDetail extends SalesHistoryEvent {
  final String salesId;
  final String? cashierName;
  final String? customerPhone;

  const LoadSalesDetail({
    required this.salesId,
    this.cashierName,
    this.customerPhone,
  });

  @override
  List<Object?> get props => [salesId, cashierName, customerPhone];
}

class PrintTickets extends SalesHistoryEvent {
  final String salesId;

  const PrintTickets({required this.salesId});

  @override
  List<Object?> get props => [salesId];
}

class ShareTicketsViaWhatsApp extends SalesHistoryEvent {
  final String salesId;
  final String phoneNumber;

  const ShareTicketsViaWhatsApp({
    required this.salesId,
    required this.phoneNumber,
  });

  @override
  List<Object?> get props => [salesId, phoneNumber];
}

class ExportSalesReportToPdf extends SalesHistoryEvent {
  final List<Transaction> transactions;

  const ExportSalesReportToPdf({required this.transactions});

  @override
  List<Object?> get props => [transactions];
}
