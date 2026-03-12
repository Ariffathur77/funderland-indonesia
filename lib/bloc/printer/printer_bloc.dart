import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/printer/printer_event.dart';
import 'package:funderland_indonesia/bloc/printer/printer_state.dart';
import 'package:funderland_indonesia/repositories/printnode_repository.dart';

class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  final PrintnodeRepository repo;

  PrinterBloc({required this.repo}) : super(PrinterState.initial()) {
    on<PrinterBoot>(_onBoot);
    on<LoadAgents>(_onLoadAgents);
    on<SelectAgent>(_onSelectAgent);
    on<LoadPrinters>(_onLoadPrinters);
    on<SelectPrinter>(_onSelectPrinter);
    on<ClearPrinterError>(_onClearError);
  }

  Future<void> _onBoot(PrinterBoot event, Emitter<PrinterState> emit) async {
    // boot: load agents dulu, printers kosong sampai agent dipilih
    add(LoadAgents(locationId: event.locationId));
  }

  Future<void> _onLoadAgents(
    LoadAgents event,
    Emitter<PrinterState> emit,
  ) async {
    emit(state.copyWith(loadingAgents: true, clearError: true));
    try {
      final agents = await repo.fetchAgents();

      emit(state.copyWith(loadingAgents: false, agents: agents));

      // ✅ AUTO PILIH "PC INI" kalau belum kepilih
      final alreadySelected = (state.selectedAgentId ?? '').isNotEmpty;
      if (!alreadySelected && agents.isNotEmpty) {
        // 1) pilih yang online dulu (repo kamu sudah sort online dulu)
        final pick = agents.firstWhere(
          (a) => a.online == true,
          orElse: () => agents.first,
        );

        add(SelectAgent(pick)); // ini otomatis trigger LoadPrinters
      } else if (alreadySelected) {
        // kalau sudah ada selectedAgentId, refresh printers
        add(LoadPrinters(agentId: state.selectedAgentId!));
      }
    } catch (e) {
      emit(state.copyWith(loadingAgents: false, error: e.toString()));
    }
  }

  Future<void> _onSelectAgent(
    SelectAgent event,
    Emitter<PrinterState> emit,
  ) async {
    final agentIdStr = event.agent.agentId.toString();

    // set selected agent + reset printer selection & list
    emit(
      state.copyWith(
        selectedAgentId: agentIdStr,
        selectedAgentName: event.agent.name,
        printers: const [],
        selectedPrinterId: null,
        selectedPrinterName: null,
        clearError: true,
      ),
    );

    // auto load printers by selected agent
    add(LoadPrinters(agentId: agentIdStr));
  }

  Future<void> _onLoadPrinters(
    LoadPrinters event,
    Emitter<PrinterState> emit,
  ) async {
    emit(state.copyWith(loadingPrinters: true, clearError: true));
    try {
      final printers = await repo.fetchPrintersByAgentId(event.agentId);

      emit(state.copyWith(loadingPrinters: false, printers: printers));
    } catch (e) {
      emit(state.copyWith(loadingPrinters: false, error: e.toString()));
    }
  }

  void _onSelectPrinter(SelectPrinter event, Emitter<PrinterState> emit) {
    emit(
      state.copyWith(
        selectedPrinterId: event.printer.id,
        selectedPrinterName: event.printer.name,
        clearError: true,
      ),
    );
  }

  void _onClearError(ClearPrinterError event, Emitter<PrinterState> emit) {
    emit(state.copyWith(clearError: true));
  }
}
