import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/print/print_event.dart';
import 'package:funderland_indonesia/bloc/print/print_state.dart';
import 'package:funderland_indonesia/models/agents.dart';
import 'package:funderland_indonesia/models/printers_by_agent.dart';
import 'package:funderland_indonesia/services/print_node_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrintBloc extends Bloc<PrintEvent, PrintState> {
  final PrintNodeService _printService;

  PrintBloc({PrintNodeService? printService})
    : _printService = printService ?? PrintNodeService(),
      super(PrintState.initial()) {
    on<LoadAgents>(_onLoadAgents);
    on<LoadPrintersByAgent>(_onLoadPrintersByAgent);
    on<LoadPrintersByAgentGrouped>(_onLoadPrintersByAgentGrouped);
    on<LoadPrintersFromNewApi>(_onLoadPrintersFromNewApi);
    on<RefreshPrinterStatus>(_onRefreshPrinterStatus); // Real-time refresh
    on<SelectAgentEvent>(_onSelectAgent);
    on<SelectPrinterEvent>(_onSelectPrinter);
    on<CreateOutletMapping>(_onCreateOutletMapping);
    on<LoadOutletMappings>(_onLoadOutletMappings);
    on<PrintReceipt>(_onPrintReceipt);
    on<PrintQRCode>(_onPrintQRCode);
    on<PrintText>(_onPrintText);
    on<ClearPrintError>(_onClearError);
    on<SaveAgentKey>(_onSaveAgentKey);
  }

  Future<void> _onLoadAgents(LoadAgents event, Emitter<PrintState> emit) async {
    emit(state.copyWith(loadingAgents: true, clearError: true));
    try {
      final response = await _printService.fetchAgents();
      final agents = response.agents;

      emit(state.copyWith(loadingAgents: false, agents: agents));

      // ✅ AUTO SELECT: Pilih agent yang online
      // Kalau ada agent online, otomatis pilih yang pertama
      // Kalau tidak ada yang online, pilih yang pertama
      if (agents.isNotEmpty) {
        // Cari agent yang online dulu
        final onlineAgents = agents.where((a) => a.online).toList();

        if (onlineAgents.isNotEmpty) {
          // Pilih agent online pertama
          final selected = onlineAgents.first;
          add(
            SelectAgentEvent(
              agentId: selected.agentId,
              agentName: selected.name,
            ),
          );
        } else if (state.selectedAgentId == null) {
          // Tidak ada yang online, pilih yang pertama (kalau belum ada yang dipilih)
          final selected = agents.first;
          add(
            SelectAgentEvent(
              agentId: selected.agentId,
              agentName: selected.name,
            ),
          );
        }
      }
    } catch (e) {
      emit(
        state.copyWith(
          loadingAgents: false,
          error: 'Failed to load agents: $e',
        ),
      );
    }
  }

  Future<void> _onLoadPrintersByAgent(
    LoadPrintersByAgent event,
    Emitter<PrintState> emit,
  ) async {
    emit(state.copyWith(loadingPrinters: true, clearError: true));
    try {
      final printersData = await _printService.fetchPrintersByAgent(
        event.agentId,
      );
      emit(state.copyWith(loadingPrinters: false, printersData: printersData));
    } catch (e) {
      emit(
        state.copyWith(
          loadingPrinters: false,
          error: 'Failed to load printers: $e',
        ),
      );
    }
  }

  /// Handle loading printers by agent grouped - auto-detect current PC
  Future<void> _onLoadPrintersByAgentGrouped(
    LoadPrintersByAgentGrouped event,
    Emitter<PrintState> emit,
  ) async {
    await _loadPrintersGrouped(emit);
  }

  /// Refresh printer status for real-time updates
  Future<void> _onRefreshPrinterStatus(
    RefreshPrinterStatus event,
    Emitter<PrintState> emit,
  ) async {
    // Just reload the printers without showing loading indicator
    // This provides real-time status updates
    debugPrint('[PrintBloc] Refreshing printer status...');
    await _loadPrintersGrouped(emit, showLoading: false);
  }

  /// Load printers from new Print API (https://print.itmsmartsafety.biz.id/api/agent/me)
  Future<void> _onLoadPrintersFromNewApi(
    LoadPrintersFromNewApi event,
    Emitter<PrintState> emit,
  ) async {
    emit(
      state.copyWith(
        loadingAgents: true,
        loadingPrinters: true,
        clearError: true,
      ),
    );

    try {
      // Check SharedPreferences for saved printer
      final prefs = await SharedPreferences.getInstance();
      final savedPrinterJson = prefs.getString('selected_printer');

      String? savedPrinterKey;
      String? savedPrinterName;

      if (savedPrinterJson != null && savedPrinterJson.isNotEmpty) {
        try {
          final savedPrinter =
              jsonDecode(savedPrinterJson) as Map<String, dynamic>;
          savedPrinterKey = savedPrinter['printer_key'] as String?;
          savedPrinterName = savedPrinter['printer_name'] as String?;
          debugPrint(
            '[PrintBloc] Found saved printer: $savedPrinterName ($savedPrinterKey)',
          );
        } catch (e) {
          debugPrint('[PrintBloc] Error parsing saved printer: $e');
        }
      }

      debugPrint(
        '[PrintBloc] Fetching printers from new API: https://print.itmsmartsafety.biz.id/api/agent/me',
      );

      // Check if agent key is configured
      final agentKey = await PrintNodeService.getAgentKey();
      if (agentKey.isEmpty) {
        emit(
          state.copyWith(
            loadingAgents: false,
            loadingPrinters: false,
            error:
                'Agent key belum dikonfigurasi. Silakan masukkan agent key di pengaturan.',
          ),
        );
        return;
      }

      // Fetch agent info from new API
      final agentInfo = await _printService.fetchAgentInfo();

      debugPrint('[PrintBloc] Current PC: ${agentInfo.name} (${agentInfo.id})');

      // Get printers from agent info
      final printers = agentInfo.printers;

      debugPrint('[PrintBloc] Total printers: ${printers.length}');

      // Filter printers: only show connected printers
      final connectedPrinters = printers
          .where((p) => p.connected == true)
          .toList();

      debugPrint('[PrintBloc] Connected printers: ${connectedPrinters.length}');

      // Auto-select the saved printer if available, otherwise first connected printer
      PrinterItem? selectedPrinter;

      if (savedPrinterKey != null && savedPrinterKey.isNotEmpty) {
        // Try to find the saved printer in the list
        try {
          selectedPrinter = connectedPrinters.firstWhere(
            (p) =>
                p.name == savedPrinterKey || p.displayName == savedPrinterKey,
          );
          debugPrint(
            '[PrintBloc] Selected saved printer: ${selectedPrinter.display}',
          );
        } catch (e) {
          // Saved printer not found in list (maybe offline)
          if (connectedPrinters.isNotEmpty) {
            selectedPrinter = connectedPrinters.first;
            debugPrint(
              '[PrintBloc] Saved printer not found, auto-selected: ${selectedPrinter.display}',
            );
          }
        }
      } else if (connectedPrinters.isNotEmpty) {
        // Auto-select the first connected printer if no saved printer
        selectedPrinter = connectedPrinters.first;
        debugPrint(
          '[PrintBloc] Auto-selected printer: ${selectedPrinter.display}',
        );
      }

      emit(
        state.copyWith(
          loadingAgents: false,
          loadingPrinters: false,
          selectedAgentId: agentInfo.id,
          selectedAgentName: agentInfo.name,
          selectedPrinterKey:
              selectedPrinter?.name ?? selectedPrinter?.displayName,
          selectedPrinterName:
              selectedPrinter?.display ?? agentInfo.defaultPrinter,
          // Only store current agent
          agents: [
            AgentItem(
              agentId: agentInfo.id,
              name: agentInfo.name,
              location: agentInfo.hostname,
              ip: agentInfo.ipAddress ?? '',
              lastSeen: agentInfo.lastSeen ?? 0,
              online: agentInfo.online,
            ),
          ],
          onlinePrinters: connectedPrinters,
        ),
      );
    } catch (e) {
      debugPrint('[PrintBloc] Error loading printers from new API: $e');
      emit(
        state.copyWith(
          loadingAgents: false,
          loadingPrinters: false,
          error: 'Failed to load printers from new API: $e',
        ),
      );
    }
  }

  /// Internal method to load printers for current PC only
  /// Uses /printers/me endpoint which auto-detects PC based on X-Agent-Key
  Future<void> _loadPrintersGrouped(
    Emitter<PrintState> emit, {
    bool showLoading = true,
  }) async {
    if (showLoading) {
      emit(
        state.copyWith(
          loadingAgents: true,
          loadingPrinters: true,
          clearError: true,
        ),
      );
    }

    try {
      // Check SharedPreferences for saved printer
      final prefs = await SharedPreferences.getInstance();
      final savedPrinterJson = prefs.getString('selected_printer');

      String? savedPrinterKey;
      String? savedPrinterName;

      if (savedPrinterJson != null && savedPrinterJson.isNotEmpty) {
        try {
          final savedPrinter =
              jsonDecode(savedPrinterJson) as Map<String, dynamic>;
          savedPrinterKey = savedPrinter['printer_key'] as String?;
          savedPrinterName = savedPrinter['printer_name'] as String?;
          debugPrint(
            '[PrintBloc] Found saved printer: $savedPrinterName ($savedPrinterKey)',
          );
        } catch (e) {
          debugPrint('[PrintBloc] Error parsing saved printer: $e');
        }
      }

      debugPrint(
        '[PrintBloc] Fetching printers for current PC using /printers/me',
      );

      // Check if agent key is configured
      final agentKey = await PrintNodeService.getAgentKey();
      if (agentKey.isEmpty) {
        emit(
          state.copyWith(
            loadingAgents: false,
            loadingPrinters: false,
            error:
                'Agent key belum dikonfigurasi. Silakan masukkan agent key di pengaturan.',
          ),
        );
        return;
      }

      // Use /printers/me endpoint - auto-detects PC based on X-Agent-Key
      final printersResponse = await _printService.fetchMyPrinters();

      // Get agent_id and agent_name from response
      final agentId = printersResponse['agent_id'] as String? ?? 'unknown';
      final agentName =
          printersResponse['agent_name'] as String? ?? 'Unknown PC';
      debugPrint('[PrintBloc] Current PC: $agentName ($agentId)');

      // Parse printers from response
      List<PrinterItem> printers = [];
      if (printersResponse['printers'] != null) {
        final printersList = printersResponse['printers'] as List;
        printers = printersList.map((p) {
          final printerMap = Map<String, dynamic>.from(p as Map);
          return PrinterItem.fromJson(printerMap);
        }).toList();
      }

      debugPrint('[PrintBloc] Total printers: ${printers.length}');

      // Filter printers: only show printers with work_online: true
      final onlinePrinters = printers
          .where((p) => p.meta.workOnline == true)
          .toList();

      debugPrint(
        '[PrintBloc] Online printers (work_online: true): ${onlinePrinters.length}',
      );

      // Auto-select the saved printer if available, otherwise first online printer
      PrinterItem? selectedPrinter;

      if (savedPrinterKey != null && savedPrinterKey.isNotEmpty) {
        // Try to find the saved printer in the list
        try {
          selectedPrinter = onlinePrinters.firstWhere(
            (p) => p.printerKey == savedPrinterKey,
          );
          debugPrint(
            '[PrintBloc] Selected saved printer: ${selectedPrinter.displayName}',
          );
        } catch (e) {
          // Saved printer not found in list (maybe offline)
          if (onlinePrinters.isNotEmpty) {
            selectedPrinter = onlinePrinters.first;
            debugPrint(
              '[PrintBloc] Saved printer not found, auto-selected: ${selectedPrinter.displayName}',
            );
          }
        }
      } else if (onlinePrinters.isNotEmpty) {
        // Auto-select the first online printer if no saved printer
        selectedPrinter = onlinePrinters.first;
        debugPrint(
          '[PrintBloc] Auto-selected printer: ${selectedPrinter.displayName}',
        );
      }

      emit(
        state.copyWith(
          loadingAgents: false,
          loadingPrinters: false,
          selectedAgentId: agentId,
          selectedAgentName: agentName,
          selectedPrinterKey: selectedPrinter?.printerKey,
          selectedPrinterName: selectedPrinter?.displayName,
          // Only store current agent
          agents: [
            AgentItem(
              agentId: agentId,
              name: agentName,
              location: '',
              ip: '',
              lastSeen: 0,
              online: true,
            ),
          ],
          onlinePrinters: onlinePrinters,
        ),
      );
    } catch (e) {
      debugPrint('[PrintBloc] Error loading printers: $e');
      emit(
        state.copyWith(
          loadingAgents: false,
          loadingPrinters: false,
          error: 'Failed to load printers: $e',
        ),
      );
    }
  }

  void _onSelectAgent(SelectAgentEvent event, Emitter<PrintState> emit) {
    emit(
      state.copyWith(
        selectedAgentId: event.agentId,
        selectedAgentName: event.agentName,
        clearError: true,
      ),
    );
    // Auto load printers for selected agent
    add(LoadPrintersByAgent(event.agentId));
  }

  void _onSelectPrinter(SelectPrinterEvent event, Emitter<PrintState> emit) {
    emit(
      state.copyWith(
        selectedPrinterKey: event.printerKey,
        selectedPrinterName: event.printerName,
        clearError: true,
      ),
    );
  }

  Future<void> _onCreateOutletMapping(
    CreateOutletMapping event,
    Emitter<PrintState> emit,
  ) async {
    emit(
      state.copyWith(
        loadingOutletMappings: true,
        clearError: true,
        clearSuccess: true,
      ),
    );
    try {
      final response = await _printService.createOutletMapping(
        outletId: event.outletId,
        agentId: event.agentId,
        receiptPrinterKey: event.receiptPrinterKey,
      );

      if (response.ok) {
        emit(
          state.copyWith(
            loadingOutletMappings: false,
            successMessage: 'Outlet mapping created successfully',
          ),
        );
        // Refresh outlet mappings
        add(const LoadOutletMappings());
      } else {
        emit(
          state.copyWith(
            loadingOutletMappings: false,
            error: response.message ?? 'Failed to create outlet mapping',
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          loadingOutletMappings: false,
          error: 'Error creating outlet mapping: $e',
        ),
      );
    }
  }

  Future<void> _onLoadOutletMappings(
    LoadOutletMappings event,
    Emitter<PrintState> emit,
  ) async {
    emit(state.copyWith(loadingOutletMappings: true, clearError: true));
    try {
      final response = await _printService.fetchOutletMappings();
      emit(
        state.copyWith(
          loadingOutletMappings: false,
          outletMappings: response.outlets,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          loadingOutletMappings: false,
          error: 'Failed to load outlet mappings: $e',
        ),
      );
    }
  }

  Future<void> _onPrintReceipt(
    PrintReceipt event,
    Emitter<PrintState> emit,
  ) async {
    emit(state.copyWith(printing: true, clearError: true, clearSuccess: true));
    try {
      final response = await _printService.printReceipt(event.request);

      if (response.ok) {
        emit(
          state.copyWith(
            printing: false,
            successMessage:
                'Receipt printed successfully${response.jobId != null ? ' (Job ID: ${response.jobId})' : ''}',
          ),
        );
      } else {
        emit(
          state.copyWith(
            printing: false,
            error: response.message ?? 'Failed to print receipt',
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(printing: false, error: 'Error printing receipt: $e'),
      );
    }
  }

  Future<void> _onPrintQRCode(
    PrintQRCode event,
    Emitter<PrintState> emit,
  ) async {
    emit(state.copyWith(printing: true, clearError: true, clearSuccess: true));
    try {
      final response = await _printService.printQR(event.request);

      if (response.ok) {
        emit(
          state.copyWith(
            printing: false,
            successMessage:
                'QR Code printed successfully${response.jobId != null ? ' (Job ID: ${response.jobId})' : ''}',
          ),
        );
      } else {
        emit(
          state.copyWith(
            printing: false,
            error: response.message ?? 'Failed to print QR code',
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(printing: false, error: 'Error printing QR code: $e'),
      );
    }
  }

  Future<void> _onPrintText(PrintText event, Emitter<PrintState> emit) async {
    emit(state.copyWith(printing: true, clearError: true, clearSuccess: true));
    try {
      final response = await _printService.printText(event.request);

      if (response.ok) {
        emit(
          state.copyWith(
            printing: false,
            successMessage:
                'Text printed successfully${response.jobId != null ? ' (Job ID: ${response.jobId})' : ''}',
          ),
        );
      } else {
        emit(
          state.copyWith(
            printing: false,
            error: response.message ?? 'Failed to print text',
          ),
        );
      }
    } catch (e) {
      emit(state.copyWith(printing: false, error: 'Error printing text: $e'));
    }
  }

  void _onClearError(ClearPrintError event, Emitter<PrintState> emit) {
    emit(state.copyWith(clearError: true, clearSuccess: true));
  }

  Future<void> _onSaveAgentKey(
    SaveAgentKey event,
    Emitter<PrintState> emit,
  ) async {
    try {
      await PrintNodeService.setAgentKey(event.agentKey);
      emit(
        state.copyWith(
          successMessage: 'Agent key berhasil disimpan',
          clearError: true,
        ),
      );
      // Reload printers after saving agent key
      add(const LoadPrintersByAgentGrouped());
    } catch (e) {
      emit(state.copyWith(error: 'Gagal menyimpan agent key: $e'));
    }
  }
}
