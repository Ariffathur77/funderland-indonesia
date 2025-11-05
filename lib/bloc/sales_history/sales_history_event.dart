import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/transaction.dart';

abstract class SalesHistoryEvent extends Equatable {
  const SalesHistoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadSalesHistory extends SalesHistoryEvent {
  final String? currentUserName;
  final String? currentUserPhone;
  final String? searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;

  const LoadSalesHistory({
    this.currentUserName,
    this.currentUserPhone,
    this.searchQuery,
    this.startDate,
    this.endDate,
  });

  @override
  List<Object?> get props => [
    currentUserName,
    currentUserPhone,
    searchQuery,
    startDate,
    endDate,
  ];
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
