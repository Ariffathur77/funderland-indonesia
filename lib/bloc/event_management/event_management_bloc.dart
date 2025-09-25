import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/event_management.dart';

part 'event_management_event.dart';
part 'event_management_state.dart';

class EventManagementBloc
    extends Bloc<EventManagementEvent, EventManagementState> {
  final ApiService apiService;

  EventManagementBloc({required this.apiService})
    : super(EventManagementInitial()) {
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
    // Hanya emit loading jika state saat ini bukan `Loaded` (untuk load awal)
    if (state is! EventManagementLoaded) {
      emit(EventManagementLoading());
    }
    try {
      final allEvents = await apiService.getEvents(query: event.query);

      List<EventManagement> filteredEvents = List.from(allEvents);

      if (event.locationId != null) {
        filteredEvents = filteredEvents
            .where((e) => e.location.id == event.locationId)
            .toList();
      }

      if (event.sortBy != null) {
        if (event.sortBy == 'price_desc') {
          filteredEvents.sort(
            (a, b) => b.ticketPrice.compareTo(a.ticketPrice),
          ); // Tinggi ke rendah
        } else if (event.sortBy == 'price_asc') {
          filteredEvents.sort(
            (a, b) => a.ticketPrice.compareTo(b.ticketPrice),
          ); // Rendah ke tinggi
        }
      }

      emit(EventManagementLoaded(filteredEvents));
    } on ApiException catch (e) {
      emit(EventManagementError(message: e.message));
    } catch (e) {
      emit(
        EventManagementError(message: "Terjadi kesalahan tidak dikenal: $e"),
      );
    }
  }

  void _onLoadEventById(
    LoadEventById event,
    Emitter<EventManagementState> emit,
  ) async {
    emit(EventManagementLoading());
    try {
      final detail = await apiService.getEventById(event.id);
      emit(EventDetailLoaded(detail));
    } on ApiException catch (e) {
      emit(EventManagementError(message: e.message));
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
      final newEvent = await apiService.createEvent(event.event);
      if (currentState is EventManagementLoaded) {
        final updatedList = List<EventManagement>.from(currentState.events)
          ..add(newEvent);
        emit(EventManagementLoaded(updatedList));
      } else {
        add(const LoadEvents()); // Fallback jika state awal bukan list
      }
    } on ApiException catch (e) {
      emit(EventManagementError(message: e.message));
      emit(currentState); // Kembalikan state jika gagal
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
      final updatedEvent = await apiService.updateEvent(event.id, event.event);
      if (currentState is EventManagementLoaded) {
        final updatedList = currentState.events.map((e) {
          return e.id == updatedEvent.id ? updatedEvent : e;
        }).toList();
        emit(EventManagementLoaded(updatedList));
      } else {
        add(const LoadEvents());
      }
    } on ApiException catch (e) {
      emit(EventManagementError(message: e.message));
      emit(currentState);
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
        await apiService.deleteEvent(event.id);
        // Jika berhasil, UI sudah benar, tidak perlu emit lagi.
      } on ApiException catch (e) {
        emit(EventManagementError(message: e.message));
        emit(currentState); // Kembalikan state semula jika gagal
      } catch (e) {
        emit(EventManagementError(message: "Gagal menghapus event: $e"));
        emit(currentState);
      }
    }
  }
}
