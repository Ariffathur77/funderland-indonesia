import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

part 'printer_event.dart';
part 'printer_state.dart';

class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  PrinterBloc() : super(PrinterInitial()) {
    on<PrinterEvent>((event, emit) {
      // TODO: implement event handler
    });
  }
}
