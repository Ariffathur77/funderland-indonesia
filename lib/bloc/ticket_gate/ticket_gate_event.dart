part of 'ticket_gate_bloc.dart';

/// Events for ticket gate/scanning operations
abstract class TicketGateEvent {}

/// Scan a ticket using QR code
class ScanTicket extends TicketGateEvent {
  final String key; // device_api_key
  final String code; // QR_CODE_VALUE
  final String gate; // 'masuk' or 'keluar'

  ScanTicket({required this.key, required this.code, this.gate = 'masuk'});
}

/// Check ticket status without using it
class CheckTicketStatus extends TicketGateEvent {
  final String key;
  final String code;
  final String gate;

  CheckTicketStatus({required this.key, required this.code, this.gate = ''});
}

/// Notify all expired tickets
class NotifyExpiredTickets extends TicketGateEvent {
  final int? eventId;

  NotifyExpiredTickets({this.eventId});
}

/// Reset ticket gate state
class ResetTicketGate extends TicketGateEvent {}
