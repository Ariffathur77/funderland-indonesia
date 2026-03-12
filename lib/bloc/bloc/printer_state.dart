part of 'printer_bloc.dart';

sealed class PrinterState extends Equatable {
  const PrinterState();
  
  @override
  List<Object> get props => [];
}

final class PrinterInitial extends PrinterState {}
