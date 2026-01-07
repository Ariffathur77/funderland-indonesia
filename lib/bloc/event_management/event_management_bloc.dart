import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';

part 'event_management_event.dart';
part 'event_management_state.dart';

class EventManagementBloc
    extends Bloc<EventManagementEvent, EventManagementState> {
  final EventManagementRepository _repository;

  EventManagementBloc({required EventManagementRepository repository})
    : _repository = repository,
      super(EventManagementInitial()) {
    on<LoadEvents>(_onLoadEvents);
    on<LoadEventById>(_onLoadEventById);
    on<CreateEvent>(_onCreateEvent);
    on<UpdateEvent>(_onUpdateEvent);
    on<DeleteEvent>(_onDeleteEvent);
  }

  void _onLoadEvents(
    LoadEvents event,
    Emitter<EventManagementState> emit,
  ) async {
    print(
      "EventManagementBloc: _onLoadEvents called with query: ${event.query}, locationId: ${event.locationId}, sortBy: ${event.sortBy}",
    );
    emit(EventManagementLoading());
    print("EventManagementBloc: Emitted EventManagementLoading");
    try {
      final response = await _repository.getEvents(
        query: event.query,
        locationId: event.locationId,
        sortBy: event.sortBy,
        page: event.page ?? 1,
        perPage: event.perPage ?? 20,
      );

      final events = response['events'] as List<EventManagement>;
      final pagination = response['pagination'] as Map<String, dynamic>;

      emit(EventManagementLoaded(events, pagination: pagination));
      print(
        "EventManagementBloc: Emitted EventManagementLoaded with ${events.length} events",
      );
    } catch (e) {
      emit(
        EventManagementError(message: "Terjadi kesalahan tidak dikenal: $e"),
      );
      print("EventManagementBloc: Emitted EventManagementError: $e");
    }
  }

  void _onLoadEventById(
    LoadEventById event,
    Emitter<EventManagementState> emit,
  ) async {
    emit(EventManagementLoading());
    try {
      final detail = await _repository.getEventById(event.id);
      emit(EventDetailLoaded(detail));
    } catch (e) {
      emit(
        EventManagementError(message: "Terjadi kesalahan tidak dikenal: $e"),
      );
    }
  }

  void _onCreateEvent(
    CreateEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;
    try {
      final newEvent = await _repository.createEvent(event.event);
      if (currentState is EventManagementLoaded) {
        final updatedList = List<EventManagement>.from(currentState.events)
          ..add(newEvent);
        emit(EventManagementLoaded(updatedList));
      } else {
        add(const LoadEvents()); // Fallback jika state awal bukan list
      }
    } catch (e) {
      emit(EventManagementError(message: "Gagal membuat event: $e"));
      emit(currentState);
    }
  }

  void _onUpdateEvent(
    UpdateEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;
    try {
      final updatedEvent = await _repository.updateEvent(event.id, event.event);
      if (currentState is EventManagementLoaded) {
        final updatedList = currentState.events.map((e) {
          return e.id == updatedEvent.id ? updatedEvent : e;
        }).toList();
        emit(EventManagementLoaded(updatedList));
      } else {
        add(const LoadEvents());
      }
    } catch (e) {
      emit(EventManagementError(message: "Gagal memperbarui event: $e"));
      emit(currentState);
    }
  }

  void _onDeleteEvent(
    DeleteEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;
    if (currentState is EventManagementLoaded) {
      // Langsung hapus item dari list di UI untuk respons instan
      final optimisticList = currentState.events
          .where((e) => e.id != event.id)
          .toList();
      emit(EventManagementLoaded(optimisticList));

      try {
        await _repository.deleteEvent(event.id);
        // Jika berhasil, UI sudah benar, tidak perlu emit lagi.
      } catch (e) {
        emit(EventManagementError(message: "Gagal menghapus event: $e"));
        emit(currentState);
      }
    }
  }
}
