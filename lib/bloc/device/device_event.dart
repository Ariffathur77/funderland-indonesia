part of 'device_bloc.dart';

abstract class DeviceEvent extends Equatable {
  const DeviceEvent();

  @override
  List<Object?> get props => [];
}

class FetchDevices extends DeviceEvent {}

class AddDevice extends DeviceEvent {
  final String name;
  final String? description;

  const AddDevice({required this.name, this.description});

  @override
  List<Object?> get props => [name, description];
}

class UpdateDevice extends DeviceEvent {
  final int deviceId; // Harus sama dengan ApiService
  final String name;
  final String? description;

  const UpdateDevice({
    required this.deviceId,
    required this.name,
    this.description,
  });

  @override
  List<Object?> get props => [deviceId, name, description];
}

class DeleteDevice extends DeviceEvent {
  final int deviceId;

  const DeleteDevice({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}
