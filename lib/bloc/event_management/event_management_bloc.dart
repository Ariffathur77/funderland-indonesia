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

  /// ✅ Samakan dengan logic harga yang kamu tampilkan di _EventCard:
  /// weekendPrice dipakai hanya kalau event aktif hari ini dan hari ini weekend.
  int _getEffectivePrice(EventManagement e, DateTime now) {
    final start = DateTime(
      e.startDate.year,
      e.startDate.month,
      e.startDate.day,
    );
    final end = DateTime(
      e.endDate.year,
      e.endDate.month,
      e.endDate.day,
      23,
      59,
      59,
    );

    final isActiveToday =
        now.isAfter(start.subtract(const Duration(seconds: 1))) &&
        now.isBefore(end);

    final isWeekendToday =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;

    final ticketPrice = e.ticketPrice ?? 0;
    final weekendPrice = e.weekendPrice ?? ticketPrice;

    return (isActiveToday && isWeekendToday) ? weekendPrice : ticketPrice;
  }

  /// ✅ sorter aman + deterministic (kalau harga sama, urut nama)
  List<EventManagement> _sortClientSide(
    List<EventManagement> input,
    String sortBy,
  ) {
    final now = DateTime.now();
    final list = List<EventManagement>.from(input);

    int compareName(EventManagement a, EventManagement b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());

    list.sort((a, b) {
      final priceA = _getEffectivePrice(a, now);
      final priceB = _getEffectivePrice(b, now);

      if (priceA == priceB) {
        return compareName(a, b);
      }

      if (sortBy == 'price_asc') {
        return priceA.compareTo(priceB);
      }
      if (sortBy == 'price_desc') {
        return priceB.compareTo(priceA);
      }

      // unknown sort → jangan ubah urutan
      return 0;
    });

    return list;
  }

  Future<void> _onLoadEvents(
    LoadEvents event,
    Emitter<EventManagementState> emit,
  ) async {
    // ignore: avoid_print
    print(
      "[EventManagementBloc] LoadEvents query=${event.query} locationId=${event.locationId} sortBy=${event.sortBy} page=${event.page} perPage=${event.perPage}",
    );

    emit(EventManagementLoading());

    try {
      final response = await _repository.getEvents(
        query: event.query,
        locationId: event.locationId,
        sortBy: event.sortBy, // backend boleh tetap terima (opsional)
        page: event.page ?? 1,
        perPage: event.perPage ?? 20,
      );

      final rawEvents = (response['events'] as List<EventManagement>);
      final pagination = (response['pagination'] as Map<String, dynamic>);

      final sort = event.sortBy?.trim();
      final events = (sort == 'price_asc' || sort == 'price_desc')
          ? _sortClientSide(rawEvents, sort!)
          : List<EventManagement>.from(rawEvents);

      emit(EventManagementLoaded(events, pagination: pagination));

      // ignore: avoid_print
      print("[EventManagementBloc] Loaded ${events.length} events");
    } catch (e) {
      emit(EventManagementError(message: "Terjadi kesalahan: $e"));
      // ignore: avoid_print
      print("[EventManagementBloc] Error: $e");
    }
  }

  Future<void> _onLoadEventById(
    LoadEventById event,
    Emitter<EventManagementState> emit,
  ) async {
    emit(EventManagementLoading());
    try {
      final detail = await _repository.getEventById(event.id);
      emit(EventDetailLoaded(detail));
    } catch (e) {
      emit(EventManagementError(message: "Terjadi kesalahan: $e"));
    }
  }

  Future<void> _onCreateEvent(
    CreateEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;
    try {
      final newEvent = await _repository.createEvent(event.event);

      if (currentState is EventManagementLoaded) {
        final updatedList = List<EventManagement>.from(currentState.events)
          ..add(newEvent);

        emit(
          EventManagementLoaded(
            updatedList,
            pagination: currentState.pagination,
          ),
        );
      } else {
        add(const LoadEvents());
      }
    } catch (e) {
      emit(EventManagementError(message: "Gagal membuat event: $e"));
      emit(currentState);
    }
  }

  Future<void> _onUpdateEvent(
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

        emit(
          EventManagementLoaded(
            updatedList,
            pagination: currentState.pagination,
          ),
        );
      } else {
        add(const LoadEvents());
      }
    } catch (e) {
      emit(EventManagementError(message: "Gagal memperbarui event: $e"));
      emit(currentState);
    }
  }

  Future<void> _onDeleteEvent(
    DeleteEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;

    if (currentState is EventManagementLoaded) {
      final optimisticList = currentState.events
          .where((e) => e.id != event.id)
          .toList();

      emit(
        EventManagementLoaded(
          optimisticList,
          pagination: currentState.pagination,
        ),
      );

      try {
        await _repository.deleteEvent(event.id);
      } catch (e) {
        emit(EventManagementError(message: "Gagal menghapus event: $e"));
        emit(currentState);
      }
    }
  }
}
