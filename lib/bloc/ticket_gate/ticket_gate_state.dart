part of 'ticket_gate_bloc.dart';

/// States for ticket gate/scanning operations
abstract class TicketGateState {
  final TicketData? ticketData;
  final String? errorMessage;
  final int? sentCount;
  final int? failedCount;

  TicketGateState({
    this.ticketData,
    this.errorMessage,
    this.sentCount,
    this.failedCount,
  });
}

/// Initial state - no ticket scanned yet
class TicketGateInitial extends TicketGateState {
  TicketGateInitial() : super();
}

/// Loading state - scanning/checking ticket
class TicketGateLoading extends TicketGateState {
  TicketGateLoading({super.ticketData});
}

/// Success state - ticket scanned successfully
class TicketGateSuccess extends TicketGateState {
  TicketGateSuccess({required super.ticketData});
}

/// Already used state - ticket already used
class TicketGateAlreadyUsed extends TicketGateState {
  TicketGateAlreadyUsed({required super.ticketData});
}

/// Expired state - ticket is expired
class TicketGateExpired extends TicketGateState {
  TicketGateExpired({required super.ticketData});
}

/// Error state - scanning failed
class TicketGateError extends TicketGateState {
  TicketGateError({required super.errorMessage});
}

/// Notification sent state - expired tickets notified
class TicketGateNotificationSent extends TicketGateState {
  TicketGateNotificationSent({
    required super.sentCount,
    required super.failedCount,
  });
}

/// Not found state - ticket not found
class TicketGateNotFound extends TicketGateState {
  TicketGateNotFound() : super(errorMessage: 'Tiket tidak ditemukan');
}

/// Invalid key state - device key is invalid
class TicketGateInvalidKey extends TicketGateState {
  TicketGateInvalidKey() : super(errorMessage: 'Device key tidak valid');
}

/// Gate not allowed state - gate not allowed for this device
class TicketGateGateNotAllowed extends TicketGateState {
  TicketGateGateNotAllowed()
    : super(errorMessage: 'Gate tidak diizinkan untuk device ini');
}
