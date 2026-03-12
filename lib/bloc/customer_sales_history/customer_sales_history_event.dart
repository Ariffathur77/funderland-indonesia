import 'package:equatable/equatable.dart';

abstract class CustomerSalesHistoryEvent extends Equatable {
  const CustomerSalesHistoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadCustomerSalesHistory extends CustomerSalesHistoryEvent {
  final String? customerPhone;
  final String? searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;

  const LoadCustomerSalesHistory({
    this.customerPhone,
    this.searchQuery,
    this.startDate,
    this.endDate,
  });

  @override
  List<Object?> get props => [customerPhone, searchQuery, startDate, endDate];
}

class LoadCustomerSalesDetail extends CustomerSalesHistoryEvent {
  final String salesId;
  final String? customerPhone;

  const LoadCustomerSalesDetail({required this.salesId, this.customerPhone});

  @override
  List<Object?> get props => [salesId, customerPhone];
}

class DownloadCustomerTickets extends CustomerSalesHistoryEvent {
  final String salesId;

  const DownloadCustomerTickets({required this.salesId});

  @override
  List<Object?> get props => [salesId];
}

class SendCustomerTicketViaWhatsApp extends CustomerSalesHistoryEvent {
  final String salesId;
  final String customerPhone;
  final String barcodeMessage;

  const SendCustomerTicketViaWhatsApp({
    required this.salesId,
    required this.customerPhone,
    required this.barcodeMessage,
  });

  @override
  List<Object?> get props => [salesId, customerPhone, barcodeMessage];
}

/// Safety Fix #3: Reset bloc state on logout/login to prevent data leakage
class ResetCustomerSalesHistory extends CustomerSalesHistoryEvent {
  const ResetCustomerSalesHistory();

  @override
  List<Object?> get props => [];
}
