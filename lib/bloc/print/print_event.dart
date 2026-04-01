import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/print_request.dart';

abstract class PrintEvent extends Equatable {
  const PrintEvent();

  @override
  List<Object?> get props => [];
}

/// Load all agents from PrintNode Mini
class LoadAgents extends PrintEvent {
  const LoadAgents();
}

/// Load printers for a specific agent
class LoadPrintersByAgent extends PrintEvent {
  final String agentId;

  const LoadPrintersByAgent(this.agentId);

  @override
  List<Object?> get props => [agentId];
}

/// Load printers grouped by agent (new endpoint) - auto-detect current PC
class LoadPrintersByAgentGrouped extends PrintEvent {
  const LoadPrintersByAgentGrouped();
}

class LoadPrintersFromNewApi extends PrintEvent {
  const LoadPrintersFromNewApi();
}

/// Refresh printer status (for real-time updates)
class RefreshPrinterStatus extends PrintEvent {
  const RefreshPrinterStatus();
}

/// Select an agent
class SelectAgentEvent extends PrintEvent {
  final String agentId;
  final String agentName;

  const SelectAgentEvent({required this.agentId, required this.agentName});

  @override
  List<Object?> get props => [agentId, agentName];
}

/// Select a printer
class SelectPrinterEvent extends PrintEvent {
  final String printerKey;
  final String printerName;

  const SelectPrinterEvent({
    required this.printerKey,
    required this.printerName,
  });

  @override
  List<Object?> get props => [printerKey, printerName];
}

/// Create outlet mapping
class CreateOutletMapping extends PrintEvent {
  final String outletId;
  final String agentId;
  final String receiptPrinterKey;

  const CreateOutletMapping({
    required this.outletId,
    required this.agentId,
    required this.receiptPrinterKey,
  });

  @override
  List<Object?> get props => [outletId, agentId, receiptPrinterKey];
}

/// Load all outlet mappings
class LoadOutletMappings extends PrintEvent {
  const LoadOutletMappings();
}

/// Print receipt
class PrintReceipt extends PrintEvent {
  final ReceiptPrintRequest request;

  const PrintReceipt(this.request);

  @override
  List<Object?> get props => [request];
}

/// Print QR Code
class PrintQRCode extends PrintEvent {
  final QRPrintRequest request;

  const PrintQRCode(this.request);

  @override
  List<Object?> get props => [request];
}

/// Print text
class PrintText extends PrintEvent {
  final TextPrintRequest request;

  const PrintText(this.request);

  @override
  List<Object?> get props => [request];
}

/// Clear error
class ClearPrintError extends PrintEvent {
  const ClearPrintError();
}

/// Save agent key to SharedPreferences
class SaveAgentKey extends PrintEvent {
  final String agentKey;

  const SaveAgentKey(this.agentKey);

  @override
  List<Object?> get props => [agentKey];
}

// ─────────────────────────────────────────────────────────────
// WebSocket events (dipanggil dari PengaturanContent)
// ─────────────────────────────────────────────────────────────

/// Server mengirim daftar printer lengkap via WS
class PrintersUpdatedFromWs extends PrintEvent {
  /// Raw list dari WS — sama bentuknya dengan response /api/agent/me printers
  final List<dynamic> printers;

  const PrintersUpdatedFromWs({required this.printers});

  @override
  List<Object?> get props => [printers];
}

/// Server mengirim perubahan status satu printer via WS
class PrinterStatusChanged extends PrintEvent {
  final String printerKey;
  final String status; // e.g. "online", "offline"

  const PrinterStatusChanged({required this.printerKey, required this.status});

  @override
  List<Object?> get props => [printerKey, status];
}

/// Agent terputus / offline — dikirim server via WS
class AgentDisconnected extends PrintEvent {
  const AgentDisconnected();
}
