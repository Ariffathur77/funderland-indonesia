import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/event_location.dart';

part 'event_location_event.dart';
part 'event_location_state.dart';

class EventLocationBloc extends Bloc<EventLocationEvent, EventLocationState> {
  final ApiService apiService;

  EventLocationBloc({required this.apiService}) : super(LocationInitial()) {
    on<FetchLocations>(_onFetchLocations);
    on<AddLocations>(_onAddLocation);
    on<UpdateLocation>(_onUpdateLocation);
    on<DeleteLocation>(_onDeleteLocation);
  }

  // Handler ini sudah benar, tidak perlu diubah.
  void _onFetchLocations(
    FetchLocations event,
    Emitter<EventLocationState> emit,
  ) async {
    emit(LocationLoading());
    try {
      final locations = await apiService.getEventLocations();
      emit(LocationLoaded(locations: locations));
    } catch (e) {
      emit(LocationError(error: e.toString()));
    }
  }

  // --- PENJELASAN PERUBAHAN DI BAWAH INI ---

  void _onAddLocation(
    AddLocations event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;
    emit(LocationLoading());
    try {
      // 1. Buat objek dari data event
      final locationToAdd = EventLocation(
        // ID tidak perlu diisi saat membuat, server akan memberikannya
        id: 0,
        name: event.name,
        address: event.address,
        latitude: event.latitude,
        longitude: event.longitude,
      );

      // 2. Panggil API dengan objek (sesuai ApiService yang baru)
      final newLocation = await apiService.createEventLocation(locationToAdd);

      // 3. Lakukan Optimistic Update
      if (currentState is LocationLoaded) {
        final updatedList = List<EventLocation>.from(currentState.locations)
          ..add(newLocation);
        emit(LocationLoaded(locations: updatedList));
      } else {
        add(FetchLocations()); // Fallback jika state awal bukan list
      }
    } catch (e) {
      emit(LocationError(error: e.toString()));
      emit(currentState); // Kembalikan state jika gagal
    }
  }

  void _onUpdateLocation(
    UpdateLocation event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;
    emit(LocationLoading());
    try {
      // 1. Buat objek dari data event
      final locationToUpdate = EventLocation(
        id: event.locationId,
        name: event.name,
        address: event.address,
        latitude: event.latitude,
        longitude: event.longitude,
      );

      // 2. Panggil API dengan ID dan objek
      final updatedLocation = await apiService.updateEventLocation(
        event.locationId,
        locationToUpdate,
      );

      // 3. Lakukan Optimistic Update
      if (currentState is LocationLoaded) {
        final updatedList = currentState.locations.map((location) {
          return location.id == updatedLocation.id ? updatedLocation : location;
        }).toList();
        emit(LocationLoaded(locations: updatedList));
      } else {
        add(FetchLocations());
      }
    } catch (e) {
      emit(LocationError(error: e.toString()));
      emit(currentState);
    }
  }

  void _onDeleteLocation(
    DeleteLocation event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;

    // 3. Lakukan Optimistic Update
    if (currentState is LocationLoaded) {
      // Langsung hapus item dari list di UI
      final optimisticList = currentState.locations
          .where((location) => location.id != event.locationId)
          .toList();
      emit(LocationLoaded(locations: optimisticList));

      try {
        // Panggil API di background
        await apiService.deleteEventLocation(event.locationId);
        // Jika berhasil, UI sudah benar, tidak perlu emit lagi.
      } catch (e) {
        // Jika gagal, kembalikan state semula dan tampilkan error
        emit(LocationError(error: "Gagal menghapus lokasi: ${e.toString()}"));
        emit(currentState);
      }
    }
  }
}
