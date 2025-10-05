part of 'event_management_bloc.dart';

abstract class EventManagementEvent extends Equatable {
  const EventManagementEvent();
  @override
  List<Object?> get props => [];
}

/// Event untuk memuat daftar event, bisa dengan atau tanpa query pencarian.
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

/// Event untuk mengambil detail satu event berdasarkan ID.
class LoadEventById extends EventManagementEvent {
  final int id;
  const LoadEventById({required this.id});

  @override
  List<Object> get props => [id];
}

/// Event untuk membuat event baru.
class CreateEvent extends EventManagementEvent {
  final EventManagement event;
  const CreateEvent({required this.event});

  @override
  List<Object> get props => [event];
}

/// Event untuk memperbarui event yang sudah ada.
class UpdateEvent extends EventManagementEvent {
  final int id;
  final EventManagement event;
  const UpdateEvent({required this.id, required this.event});

  @override
  List<Object> get props => [id, event];
}

/// Event untuk menghapus event.
class DeleteEvent extends EventManagementEvent {
  final int id;
  const DeleteEvent({required this.id});

  @override
  List<Object> get props => [id];
}
