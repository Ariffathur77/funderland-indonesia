part of 'event_location_bloc.dart';

abstract class EventLocationState extends Equatable {
  const EventLocationState();
  @override
  List<Object> get props => [];
}

class LocationInitial extends EventLocationState {}

class LocationLoading extends EventLocationState {}

class LocationLoaded extends EventLocationState {
  final List<EventLocation> locations;
  const LocationLoaded({required this.locations});
  @override
  List<Object> get props => [locations];
}

class LocationOperationSuccess extends EventLocationState {
  final String message;
  const LocationOperationSuccess({required this.message});
  @override
  List<Object> get props => [message];
}

class LocationError extends EventLocationState {
  final String error;
  const LocationError({required this.error});
  @override
  List<Object> get props => [error];
}
