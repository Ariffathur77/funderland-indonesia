part of 'event_management_bloc.dart';

abstract class EventManagementEvent extends Equatable {
  const EventManagementEvent();
  @override
  List<Object?> get props => [];
}

class LoadEvents extends EventManagementEvent {
  final String? query;
  final int? locationId;
  final String? sortBy;

  final int? page;
  final int? perPage;

  const LoadEvents({
    this.query,
    this.locationId,
    this.sortBy,
    this.page,
    this.perPage,
  });

  @override
  List<Object?> get props => [query, locationId, sortBy, page, perPage];
}

class LoadEventById extends EventManagementEvent {
  final int id;
  const LoadEventById({required this.id});

  @override
  List<Object> get props => [id];
}

class CreateEvent extends EventManagementEvent {
  final EventManagement event;
  const CreateEvent({required this.event});

  @override
  List<Object> get props => [event];
}

class UpdateEvent extends EventManagementEvent {
  final int id;
  final EventManagement event;
  const UpdateEvent({required this.id, required this.event});

  @override
  List<Object> get props => [id, event];
}

class DeleteEvent extends EventManagementEvent {
  final int id;
  const DeleteEvent({required this.id});

  @override
  List<Object> get props => [id];
}
