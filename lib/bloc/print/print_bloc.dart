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
    on<RefreshPrinterStatus>(_onRefreshPrinterStatus);
    on<SelectAgentEvent>(_onSelectAgent);
    on<SelectPrinterEvent>(_onSelectPrinter);
    on<CreateOutletMapping>(_onCreateOutletMapping);
    on<LoadOutletMappings>(_onLoadOutletMappings);
    on<PrintReceipt>(_onPrintReceipt);
    on<PrintQRCode>(_onPrintQRCode);
    on<PrintText>(_onPrintText);
    on<ClearPrintError>(_onClearError);
    on<SaveAgentKey>(_onSaveAgentKey);

    // WebSocket handlers
    on<PrintersUpdatedFromWs>(_onPrintersUpdatedFromWs);
    on<PrinterStatusChanged>(_onPrinterStatusChanged);
    on<AgentDisconnected>(_onAgentDisconnected);
  }

  // ─────────────────────────────────────────────────────────
  // WebSocket handlers
  // ─────────────────────────────────────────────────────────

  /// Server mengirim daftar printer lengkap via WS.
  Future<void> _onPrintersUpdatedFromWs(
    PrintersUpdatedFromWs event,
    Emitter<PrintState> emit,
  ) async {
    debugPrint(
      '[PrintBloc][WS] Received printer list (${event.printers.length} items)',
    );

    try {
      final allPrinters = event.printers.map((p) {
        return PrinterItem.fromJson(Map<String, dynamic>.from(p as Map));
      }).toList();

      // Hanya printer yang connected (null-safe)
      final connectedPrinters = allPrinters
          .where((p) => p.connected == true)
          .toList();

      debugPrint(
        '[PrintBloc][WS] Connected printers: ${connectedPrinters.length}',
      );

      // Pertahankan pilihan aktif jika masih ada di list baru
      PrinterItem? selectedPrinter;
      final currentKey = state.selectedPrinterKey ?? '';

      if (currentKey.isNotEmpty) {
        try {
          selectedPrinter = connectedPrinters.firstWhere(
            (p) =>
                (p.name ?? '') == currentKey ||
                (p.displayName ?? '') == currentKey,
          );
        } catch (_) {
          selectedPrinter = connectedPrinters.isNotEmpty
              ? connectedPrinters.first
              : null;
        }
      } else if (connectedPrinters.isNotEmpty) {
        selectedPrinter = connectedPrinters.first;
      }

      emit(
        state.copyWith(
          loadingPrinters: false,
          onlinePrinters: connectedPrinters,
          selectedPrinterKey:
              selectedPrinter?.name ?? selectedPrinter?.displayName,
          selectedPrinterName:
              selectedPrinter?.display ?? selectedPrinter?.displayName,
          clearError: true,
        ),
      );
    } catch (e) {
      debugPrint('[PrintBloc][WS] Error parsing printer list: $e');
      // Jangan emit error — list lama tetap dipakai
    }
  }

  /// Server mengirim perubahan status satu printer via WS.
  /// PrinterItem tidak punya copyWith, jadi:
  /// - Offline → keluarkan dari list
  /// - Online  → reload via API agar data lengkap
  void _onPrinterStatusChanged(
    PrinterStatusChanged event,
    Emitter<PrintState> emit,
  ) {
    debugPrint(
      '[PrintBloc][WS] Printer ${event.printerKey} -> ${event.status}',
    );

    final isOnline = event.status == 'online' || event.status == 'connected';

    if (isOnline) {
      // Printer baru online — reload agar dapat data lengkap dari API
      debugPrint('[PrintBloc][WS] Printer came online, reloading list...');
      add(const LoadPrintersFromNewApi());
      return;
    }

    // Printer jadi offline → keluarkan dari list
    final updatedList = state.onlinePrinters.where((p) {
      final key = p.name ?? p.displayName ?? '';
      return key != event.printerKey;
    }).toList();

    // Cek apakah printer aktif yang offline
    final currentKey = state.selectedPrinterKey ?? '';
    final selectedRemoved = currentKey == event.printerKey;

    String? newKey = state.selectedPrinterKey;
    String? newName = state.selectedPrinterName;

    if (selectedRemoved) {
      final fallback = updatedList.isNotEmpty ? updatedList.first : null;
      newKey = fallback?.name ?? fallback?.displayName;
      newName = fallback?.display ?? fallback?.displayName;
      debugPrint(
        '[PrintBloc][WS] Selected printer went offline, fallback -> $newName',
      );
    }

    emit(
      state.copyWith(
        onlinePrinters: updatedList,
        selectedPrinterKey: newKey,
        selectedPrinterName: newName,
      ),
    );
  }

  /// Agent terputus — kosongkan daftar printer & reset pilihan.
  void _onAgentDisconnected(AgentDisconnected event, Emitter<PrintState> emit) {
    debugPrint('[PrintBloc][WS] Agent disconnected');
    emit(
      state.copyWith(
        onlinePrinters: [],
        selectedPrinterKey: null,
        selectedPrinterName: null,
        error: 'Agent terputus. Periksa koneksi agent di komputer ini.',
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Handler yang sudah ada (tidak diubah)
  // ─────────────────────────────────────────────────────────

  Future<void> _onLoadAgents(LoadAgents event, Emitter<PrintState> emit) async {
    emit(state.copyWith(loadingAgents: true, clearError: true));
    try {
      final response = await _printService.fetchAgents();
      final agents = response.agents;

      emit(state.copyWith(loadingAgents: false, agents: agents));

      if (agents.isNotEmpty) {
        final onlineAgents = agents.where((a) => a.online).toList();

        if (onlineAgents.isNotEmpty) {
          final selected = onlineAgents.first;
          add(
            SelectAgentEvent(
              agentId: selected.agentId,
              agentName: selected.name,
            ),
          );
        } else if (state.selectedAgentId == null) {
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

  Future<void> _onLoadPrintersByAgentGrouped(
    LoadPrintersByAgentGrouped event,
    Emitter<PrintState> emit,
  ) async {
    await _loadPrintersGrouped(emit);
  }

  Future<void> _onRefreshPrinterStatus(
    RefreshPrinterStatus event,
    Emitter<PrintState> emit,
  ) async {
    debugPrint('[PrintBloc] Refreshing printer status...');
    await _loadPrintersGrouped(emit, showLoading: false);
  }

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
      final prefs = await SharedPreferences.getInstance();
      final savedPrinterJson = prefs.getString('selected_printer');

      String? savedPrinterKey;

      if (savedPrinterJson != null && savedPrinterJson.isNotEmpty) {
        try {
          final savedPrinter =
              jsonDecode(savedPrinterJson) as Map<String, dynamic>;
          savedPrinterKey = savedPrinter['printer_key'] as String?;
          debugPrint('[PrintBloc] Found saved printer key: $savedPrinterKey');
        } catch (e) {
          debugPrint('[PrintBloc] Error parsing saved printer: $e');
        }
      }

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

      final agentInfo = await _printService.fetchAgentInfo();
      final printers = agentInfo.printers;
      final connectedPrinters = printers
          .where((p) => p.connected == true)
          .toList();

      PrinterItem? selectedPrinter;

      if (savedPrinterKey != null && savedPrinterKey.isNotEmpty) {
        try {
          selectedPrinter = connectedPrinters.firstWhere(
            (p) =>
                (p.name ?? '') == savedPrinterKey ||
                (p.displayName ?? '') == savedPrinterKey,
          );
        } catch (_) {
          if (connectedPrinters.isNotEmpty)
            selectedPrinter = connectedPrinters.first;
        }
      } else if (connectedPrinters.isNotEmpty) {
        selectedPrinter = connectedPrinters.first;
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
      final prefs = await SharedPreferences.getInstance();
      final savedPrinterJson = prefs.getString('selected_printer');
      String? savedPrinterKey;

      if (savedPrinterJson != null && savedPrinterJson.isNotEmpty) {
        try {
          final savedPrinter =
              jsonDecode(savedPrinterJson) as Map<String, dynamic>;
          savedPrinterKey = savedPrinter['printer_key'] as String?;
        } catch (e) {
          debugPrint('[PrintBloc] Error parsing saved printer: $e');
        }
      }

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

      final printersResponse = await _printService.fetchMyPrinters();
      final agentId = printersResponse['agent_id'] as String? ?? 'unknown';
      final agentName =
          printersResponse['agent_name'] as String? ?? 'Unknown PC';

      List<PrinterItem> printers = [];
      if (printersResponse['printers'] != null) {
        final printersList = printersResponse['printers'] as List;
        printers = printersList
            .map(
              (p) => PrinterItem.fromJson(Map<String, dynamic>.from(p as Map)),
            )
            .toList();
      }

      final onlinePrinters = printers
          .where((p) => p.meta.workOnline == true)
          .toList();

      PrinterItem? selectedPrinter;

      if (savedPrinterKey != null && savedPrinterKey.isNotEmpty) {
        try {
          selectedPrinter = onlinePrinters.firstWhere(
            (p) => p.printerKey == savedPrinterKey,
          );
        } catch (_) {
          if (onlinePrinters.isNotEmpty) selectedPrinter = onlinePrinters.first;
        }
      } else if (onlinePrinters.isNotEmpty) {
        selectedPrinter = onlinePrinters.first;
      }

      emit(
        state.copyWith(
          loadingAgents: false,
          loadingPrinters: false,
          selectedAgentId: agentId,
          selectedAgentName: agentName,
          selectedPrinterKey: selectedPrinter?.printerKey,
          selectedPrinterName: selectedPrinter?.displayName,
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
      add(const LoadPrintersByAgentGrouped());
    } catch (e) {
      emit(state.copyWith(error: 'Gagal menyimpan agent key: $e'));
    }
  }
}
