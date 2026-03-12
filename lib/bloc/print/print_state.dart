import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/agents.dart';
import 'package:funderland_indonesia/models/outlet_mapping.dart';
import 'package:funderland_indonesia/models/printers_by_agent.dart';

class PrintState extends Equatable {
  // Loading states
  final bool loadingAgents;
  final bool loadingPrinters;
  final bool loadingOutletMappings;
  final bool printing;

  // Agents and printers data
  final List<AgentItem> agents;
  final Map<String, dynamic>? printersData;
  
  // Online printers (filtered - only work_online: true)
  final List<PrinterItem> onlinePrinters;

  // Selected agent and printer
  final String? selectedAgentId;
  final String? selectedAgentName;
  final String? selectedPrinterKey;
  final String? selectedPrinterName;

  // Outlet mappings
  final List<OutletMapping> outletMappings;

  // Error and success messages
  final String? error;
  final String? successMessage;

  const PrintState({
    this.loadingAgents = false,
    this.loadingPrinters = false,
    this.loadingOutletMappings = false,
    this.printing = false,
    this.agents = const [],
    this.printersData,
    this.onlinePrinters = const [],
    this.selectedAgentId,
    this.selectedAgentName,
    this.selectedPrinterKey,
    this.selectedPrinterName,
    this.outletMappings = const [],
    this.error,
    this.successMessage,
  });

  factory PrintState.initial() => const PrintState();

  PrintState copyWith({
    bool? loadingAgents,
    bool? loadingPrinters,
    bool? loadingOutletMappings,
    bool? printing,
    List<AgentItem>? agents,
    Map<String, dynamic>? printersData,
    List<PrinterItem>? onlinePrinters,
    String? selectedAgentId,
    String? selectedAgentName,
    String? selectedPrinterKey,
    String? selectedPrinterName,
    List<OutletMapping>? outletMappings,
    String? error,
    String? successMessage,
    bool clearError = false,
    bool clearSuccess = false,
  }) {
    return PrintState(
      loadingAgents: loadingAgents ?? this.loadingAgents,
      loadingPrinters: loadingPrinters ?? this.loadingPrinters,
      loadingOutletMappings:
          loadingOutletMappings ?? this.loadingOutletMappings,
      printing: printing ?? this.printing,
      agents: agents ?? this.agents,
      printersData: printersData ?? this.printersData,
      onlinePrinters: onlinePrinters ?? this.onlinePrinters,
      selectedAgentId: selectedAgentId ?? this.selectedAgentId,
      selectedAgentName: selectedAgentName ?? this.selectedAgentName,
      selectedPrinterKey: selectedPrinterKey ?? this.selectedPrinterKey,
      selectedPrinterName: selectedPrinterName ?? this.selectedPrinterName,
      outletMappings: outletMappings ?? this.outletMappings,
      error: clearError ? null : (error ?? this.error),
      successMessage: clearSuccess
          ? null
          : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
    loadingAgents,
    loadingPrinters,
    loadingOutletMappings,
    printing,
    agents,
    printersData,
    onlinePrinters,
    selectedAgentId,
    selectedAgentName,
    selectedPrinterKey,
    selectedPrinterName,
    outletMappings,
    error,
    successMessage,
  ];

  // ✅ Helper: Ambil agent yang online saja
  List<AgentItem> get onlineAgents => agents.where((a) => a.online).toList();

  // ✅ Helper: Cek apakah ada agent online
  bool get hasOnlineAgent => agents.any((a) => a.online);
}
