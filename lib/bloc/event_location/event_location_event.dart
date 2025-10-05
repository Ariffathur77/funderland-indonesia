part of 'event_location_bloc.dart';

abstract class EventLocationEvent extends Equatable {
  const EventLocationEvent();
  @override
  List<Object> get props => [];
}

class FetchLocations extends EventLocationEvent {}

class AddLocations extends EventLocationEvent {
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const AddLocations({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object> get props => [name, address, latitude, longitude];
}

class UpdateLocation extends EventLocationEvent {
  final int locationId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const UpdateLocation({
    required this.locationId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object> get props => [locationId, name, address, latitude, longitude];
}

class DeleteLocation extends EventLocationEvent {
  final int locationId;

  const DeleteLocation({required this.locationId});

  @override
  List<Object> get props => [locationId];
}

class LoadLocationData extends EventLocationEvent {}
