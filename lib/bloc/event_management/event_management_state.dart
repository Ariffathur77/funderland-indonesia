part of 'event_management_bloc.dart';

abstract class EventManagementState extends Equatable {
  const EventManagementState();
  @override
  List<Object> get props => [];
}

class EventManagementInitial extends EventManagementState {}

class EventManagementLoading extends EventManagementState {}

/// State ketika daftar event berhasil dimuat.
class EventManagementLoaded extends EventManagementState {
  final List<EventManagement> events;
  final Map<String, dynamic>? pagination;

  const EventManagementLoaded(this.events, {this.pagination});

  @override
  List<Object> get props => [events, pagination ?? {}];
}

/// State ketika detail satu event berhasil dimuat.
class EventDetailLoaded extends EventManagementState {
  final EventManagement event;
  const EventDetailLoaded(this.event);

  @override
  List<Object> get props => [event];
}

/// State ketika terjadi error.
class EventManagementError extends EventManagementState {
  final String message;
  const EventManagementError({required this.message});

  @override
  List<Object> get props => [message];
}
