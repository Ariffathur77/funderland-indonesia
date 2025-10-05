import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
part 'event_location_event.dart';
part 'event_location_state.dart';

class EventLocationBloc extends Bloc<EventLocationEvent, EventLocationState> {
  final EventLocationRepository _repository;

  EventLocationBloc({required EventLocationRepository repository})
    : _repository = repository,
      super(LocationInitial()) {
    on<LoadLocationData>(_onLoadLocationData);
    on<FetchLocations>(_onFetchLocations);
    on<AddLocations>(_onAddLocation);
    on<UpdateLocation>(_onUpdateLocation);
    on<DeleteLocation>(_onDeleteLocation);
  }

  Future<void> _onLoadLocationData(
    LoadLocationData event,
    Emitter<EventLocationState> emit,
  ) async {
    emit(LocationLoading());
    try {
      final locations = await _repository.getEventLocations();
      emit(LocationLoaded(locations: locations));
    } catch (e) {
      emit(LocationError(error: e.toString()));
    }
  }

  Future<void> _onFetchLocations(
    FetchLocations event,
    Emitter<EventLocationState> emit,
  ) async {
    emit(LocationLoading());
    try {
      final locations = await _repository.getEventLocations();
      emit(LocationLoaded(locations: locations));
    } catch (e) {
      emit(LocationError(error: e.toString()));
    }
  }

  Future<void> _onAddLocation(
    AddLocations event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;
    emit(LocationLoading());
    try {
      final newLocation = await _repository.createEventLocation(
        name: event.name,
        address: event.address,
        latitude: event.latitude,
        longitude: event.longitude,
      );

      if (currentState is LocationLoaded) {
        final updatedList = List<EventLocation>.from(currentState.locations)
          ..add(newLocation);
        emit(LocationLoaded(locations: updatedList));
      } else {
        add(FetchLocations());
      }
    } catch (e) {
      emit(LocationError(error: e.toString()));
      emit(currentState);
    }
  }

  Future<void> _onUpdateLocation(
    UpdateLocation event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;
    emit(LocationLoading());
    try {
      final updatedLocation = await _repository.updateEventLocation(
        locationId: event.locationId,
        name: event.name,
        address: event.address,
        latitude: event.latitude,
        longitude: event.longitude,
      );

      if (currentState is LocationLoaded) {
        final updatedList = currentState.locations
            .map((loc) => loc.id == updatedLocation.id ? updatedLocation : loc)
            .toList();
        emit(LocationLoaded(locations: updatedList));
      } else {
        add(FetchLocations());
      }
    } catch (e) {
      emit(LocationError(error: e.toString()));
      emit(currentState);
    }
  }

  Future<void> _onDeleteLocation(
    DeleteLocation event,
    Emitter<EventLocationState> emit,
  ) async {
    final currentState = state;

    if (currentState is LocationLoaded) {
      final optimisticList = currentState.locations
          .where((location) => location.id != event.locationId)
          .toList();
      emit(LocationLoaded(locations: optimisticList));

      try {
        await _repository.deleteEventLocation(event.locationId);
      } catch (e) {
        emit(LocationError(error: "Gagal menghapus lokasi: ${e.toString()}"));
        emit(currentState);
      }
    }
  }
}
