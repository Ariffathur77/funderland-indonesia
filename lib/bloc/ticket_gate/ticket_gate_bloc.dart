import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/ticket_response.dart';
import 'package:funderland_indonesia/repositories/ticket_repository.dart';
import 'package:bloc/bloc.dart';

part 'ticket_gate_event.dart';
part 'ticket_gate_state.dart';

/// Bloc for handling ticket gate/scanning operations
class TicketGateBloc extends Bloc<TicketGateEvent, TicketGateState> {
  final TicketRepository _ticketRepository;
  final ApiClient _apiClient;

  TicketGateBloc({
    required ApiClient apiClient,
  })  : _apiClient = apiClient,
        _ticketRepository = TicketRepository(apiClient: apiClient),
        super(TicketGateInitial()) {
    on<ScanTicket>(_onScanTicket);
    on<CheckTicketStatus>(_onCheckTicketStatus);
    on<NotifyExpiredTickets>(_onNotifyExpiredTickets);
    on<ResetTicketGate>(_onResetTicketGate);
  }

  // ===========================
  // Event Handlers
  // ===========================

  Future<void> _onScanTicket(
    ScanTicket event,
    Emitter<TicketGateState> emit,
  ) async {
    emit(TicketGateLoading(ticketData: state.ticketData));

    try {
      final ticketData = await _ticketRepository.useTicket(
        key: event.key,
        code: event.code,
        gate: event.gate,
      );

      // Emit appropriate state based on ticket status
      switch (ticketData.status.toLowerCase()) {
        case 'used':
          emit(TicketGateSuccess(ticketData: ticketData));
          break;
        case 'already_used':
        case 'already used':
          emit(TicketGateAlreadyUsed(ticketData: ticketData));
          break;
        case 'expired':
          emit(TicketGateExpired(ticketData: ticketData));
          break;
        case 'available':
          // This shouldn't happen for a successful scan, but handle it
          emit(TicketGateSuccess(ticketData: ticketData));
          break;
        default:
          emit(TicketGateSuccess(ticketData: ticketData));
      }
    } catch (e) {
      // Handle API exceptions
      final errorMessage = e.toString();
      if (errorMessage.contains('404') || errorMessage.contains('not found')) {
        emit(TicketGateNotFound());
      } else if (errorMessage.contains('401') || errorMessage.contains('invalid')) {
        emit(TicketGateInvalidKey());
      } else if (errorMessage.contains('403') || errorMessage.contains('gate')) {
        emit(TicketGateGateNotAllowed());
      } else if (errorMessage.contains('409') || errorMessage.contains('already')) {
        emit(TicketGateAlreadyUsed(ticketData: state.ticketData));
      } else {
        emit(TicketGateError(errorMessage: errorMessage));
      }
    }
  }

  Future<void> _onCheckTicketStatus(
    CheckTicketStatus event,
    Emitter<TicketGateState> emit,
  ) async {
    emit(TicketGateLoading(ticketData: state.ticketData));

    try {
      final ticketData = await _ticketRepository.checkTicketStatus(
        key: event.key,
        code: event.code,
        gate: event.gate,
      );

      // Emit appropriate state based on ticket status
      switch (ticketData.status.toLowerCase()) {
        case 'available':
          emit(TicketGateSuccess(ticketData: ticketData));
          break;
        case 'used':
          emit(TicketGateAlreadyUsed(ticketData: ticketData));
          break;
        case 'expired':
          emit(TicketGateExpired(ticketData: ticketData));
          break;
        default:
          emit(TicketGateSuccess(ticketData: ticketData));
      }
    } catch (e) {
      final errorMessage = e.toString();
      if (errorMessage.contains('404') || errorMessage.contains('not found')) {
        emit(TicketGateNotFound());
      } else if (errorMessage.contains('401') || errorMessage.contains('invalid')) {
        emit(TicketGateInvalidKey());
      } else {
        emit(TicketGateError(errorMessage: errorMessage));
      }
    }
  }

  Future<void> _onNotifyExpiredTickets(
    NotifyExpiredTickets event,
    Emitter<TicketGateState> emit,
  ) async {
    emit(TicketGateLoading());

    try {
      final response = await _ticketRepository.notifyExpiredTickets(
        eventId: event.eventId,
      );

      emit(TicketGateNotificationSent(
        sentCount: response.sent,
        failedCount: response.failed,
      ));
    } catch (e) {
      emit(TicketGateError(errorMessage: e.toString()));
    }
  }

  void _onResetTicketGate(
    ResetTicketGate event,
    Emitter<TicketGateState> emit,
  ) {
    emit(TicketGateInitial());
  }

  // ===========================
  // Public Methods
  // ===========================

  /// Quick scan method for UI
  Future<void> scan({
    required String key,
    required String code,
    String gate = 'masuk',
  }) async {
    add(ScanTicket(key: key, code: code, gate: gate));
  }

  /// Quick check status method for UI
  Future<void> checkStatus({
    required String key,
    required String code,
    String gate = '',
  }) async {
    add(CheckTicketStatus(key: key, code: code, gate: gate));
  }

  /// Quick notify expired method for UI
  Future<void> notifyExpired({int? eventId}) async {
    add(NotifyExpiredTickets(eventId: eventId));
  }

  /// Reset the bloc state
  void reset() {
    add(ResetTicketGate());
  }
}
