import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/sales_event.dart';

abstract class SalesHistoryState extends Equatable {
  const SalesHistoryState();

  @override
  List<Object?> get props => [];
}

class SalesHistoryInitial extends SalesHistoryState {}

class SalesHistoryLoading extends SalesHistoryState {}

class SalesHistoryLoaded extends SalesHistoryState {
  final List<SalesEvent> salesEvents;

  const SalesHistoryLoaded({required this.salesEvents});

  @override
  List<Object?> get props => [salesEvents];
}

class SalesDetailLoaded extends SalesHistoryState {
  final SalesEvent salesEvent;

  const SalesDetailLoaded({required this.salesEvent});

  @override
  List<Object?> get props => [salesEvent];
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
