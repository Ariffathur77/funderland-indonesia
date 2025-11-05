import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/transaction.dart';

abstract class SalesHistoryState extends Equatable {
  const SalesHistoryState();

  @override
  List<Object?> get props => [];
}

class SalesHistoryInitial extends SalesHistoryState {}

class SalesHistoryLoading extends SalesHistoryState {}

class SalesHistoryLoaded extends SalesHistoryState {
  final List<Transaction> transactions;

  const SalesHistoryLoaded({required this.transactions});

  @override
  List<Object?> get props => [transactions];
}

class SalesDetailLoaded extends SalesHistoryState {
  final Transaction transaction;

  const SalesDetailLoaded({required this.transaction});

  @override
  List<Object?> get props => [transaction];
}

class SalesHistoryError extends SalesHistoryState {
  final String message;

  const SalesHistoryError({required this.message});

  @override
  List<Object?> get props => [message];
}

class PrintSuccess extends SalesHistoryState {
  final String message;

  const PrintSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class ShareSuccess extends SalesHistoryState {
  final String message;

  const ShareSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class PdfExportSuccess extends SalesHistoryState {
  final String filePath;

  const PdfExportSuccess({required this.filePath});

  @override
  List<Object?> get props => [filePath];
}

class PdfExportError extends SalesHistoryState {
  final String message;

  const PdfExportError({required this.message});

  @override
  List<Object?> get props => [message];
}
