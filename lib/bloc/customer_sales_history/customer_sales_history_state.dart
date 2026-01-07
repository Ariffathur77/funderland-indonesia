import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/customer_transaction.dart';

abstract class CustomerSalesHistoryState extends Equatable {
  const CustomerSalesHistoryState();

  @override
  List<Object?> get props => [];
}

class CustomerSalesHistoryInitial extends CustomerSalesHistoryState {}

class CustomerSalesHistoryLoading extends CustomerSalesHistoryState {}

/// ✅ Biar jelas: customer belum login / token tidak ada.
/// Ini bukan error kalau dipakai di flow staff.
class CustomerSalesHistoryUnauthenticated extends CustomerSalesHistoryState {
  final String message;
  const CustomerSalesHistoryUnauthenticated({
    this.message = 'Customer belum login.',
  });

  @override
  List<Object?> get props => [message];
}

class CustomerSalesHistoryLoaded extends CustomerSalesHistoryState {
  final List<CustomerTransaction> transactions;

  const CustomerSalesHistoryLoaded({required this.transactions});

  @override
  List<Object?> get props => [transactions];
}

class CustomerSalesDetailLoaded extends CustomerSalesHistoryState {
  final CustomerTransaction transaction;

  const CustomerSalesDetailLoaded({required this.transaction});

  @override
  List<Object?> get props => [transaction];
}

class CustomerSalesHistoryError extends CustomerSalesHistoryState {
  final String message;

  const CustomerSalesHistoryError({required this.message});

  @override
  List<Object?> get props => [message];
}

class CustomerDownloadSuccess extends CustomerSalesHistoryState {
  final String message;
  final CustomerTransaction? transaction;

  const CustomerDownloadSuccess({required this.message, this.transaction});

  @override
  List<Object?> get props => [message, transaction];
}
