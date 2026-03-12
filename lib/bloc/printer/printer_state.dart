import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/agent_printer.dart';
import 'package:funderland_indonesia/models/agents.dart';

class PrinterState extends Equatable {
  final bool loadingAgents;
  final bool loadingPrinters;

  final List<AgentItem> agents;
  final List<AgentPrinter> printers;

  final String? selectedAgentId;
  final String? selectedAgentName;

  final int? selectedPrinterId; // ✅ FIX: int?
  final String? selectedPrinterName;

  final String? error;

  const PrinterState({
    required this.loadingAgents,
    required this.loadingPrinters,
    required this.agents,
    required this.printers,
    required this.selectedAgentId,
    required this.selectedAgentName,
    required this.selectedPrinterId,
    required this.selectedPrinterName,
    required this.error,
  });

  factory PrinterState.initial() => const PrinterState(
    loadingAgents: false,
    loadingPrinters: false,
    agents: [],
    printers: [],
    selectedAgentId: null,
    selectedAgentName: null,
    selectedPrinterId: null,
    selectedPrinterName: null,
    error: null,
  );

  PrinterState copyWith({
    bool? loadingAgents,
    bool? loadingPrinters,
    List<AgentItem>? agents,
    List<AgentPrinter>? printers,
    String? selectedAgentId,
    String? selectedAgentName,
    int? selectedPrinterId, // ✅ FIX: int?
    String? selectedPrinterName,
    String? error,
    bool clearError = false,
  }) {
    return PrinterState(
      loadingAgents: loadingAgents ?? this.loadingAgents,
      loadingPrinters: loadingPrinters ?? this.loadingPrinters,
      agents: agents ?? this.agents,
      printers: printers ?? this.printers,
      selectedAgentId: selectedAgentId ?? this.selectedAgentId,
      selectedAgentName: selectedAgentName ?? this.selectedAgentName,
      selectedPrinterId: selectedPrinterId ?? this.selectedPrinterId,
      selectedPrinterName: selectedPrinterName ?? this.selectedPrinterName,
      error: clearError ? null : (error ?? this.error),
    );
  }

  AgentItem? get selectedAgent {
    final id = (selectedAgentId ?? '').trim();
    if (id.isEmpty) return null;
    return agents.firstWhereOrNull((a) => a.agentId.trim() == id);
  }

  AgentPrinter? get selectedPrinter {
    final name = (selectedPrinterName ?? '').trim();
    if (name.isEmpty) return null;
    return printers.firstWhereOrNull((p) => p.name.trim() == name);
  }

  @override
  List<Object?> get props => [
    loadingAgents,
    loadingPrinters,
    agents,
    printers,
    selectedAgentId,
    selectedAgentName,
    selectedPrinterId,
    selectedPrinterName,
    error,
  ];
}
