import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/agent_printer.dart';
import 'package:funderland_indonesia/models/agents.dart';

abstract class PrinterEvent extends Equatable {
  const PrinterEvent();
  @override
  List<Object?> get props => [];
}

class PrinterBoot extends PrinterEvent {
  final int? locationId;
  const PrinterBoot({this.locationId});

  @override
  List<Object?> get props => [locationId];
}

class LoadAgents extends PrinterEvent {
  final int? locationId; // optional kalau nanti mau filter agent by lokasi
  const LoadAgents({this.locationId});

  @override
  List<Object?> get props => [locationId];
}

class LoadPrinters extends PrinterEvent {
  final String agentId; // wajib
  const LoadPrinters({required this.agentId});

  @override
  List<Object?> get props => [agentId];
}

/// Optional: kalau UI mau pilih agent dulu
class SelectAgent extends PrinterEvent {
  final AgentItem agent;
  const SelectAgent(this.agent);

  @override
  List<Object?> get props => [agent.agentId];
}

class SelectPrinter extends PrinterEvent {
  final AgentPrinter printer;
  const SelectPrinter(this.printer);

  @override
  List<Object?> get props => [printer.id, printer.name];
}

class ClearPrinterError extends PrinterEvent {
  const ClearPrinterError();
}
