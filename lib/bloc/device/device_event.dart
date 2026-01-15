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

  // ✅ tambah
  final String apiKey;

  const AddDevice({required this.name, this.description, required this.apiKey});

  @override
  List<Object?> get props => [name, description, apiKey];
}

class UpdateDevice extends DeviceEvent {
  final int deviceId; // Harus sama dengan ApiService
  final String name;
  final String? description;

  // ✅ tambah
  final String apiKey;

  const UpdateDevice({
    required this.deviceId,
    required this.name,
    this.description,
    required this.apiKey,
  });

  @override
  List<Object?> get props => [deviceId, name, description, apiKey];
}

class DeleteDevice extends DeviceEvent {
  final int deviceId;

  const DeleteDevice({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}

class FetchDevicesWithFilters extends DeviceEvent {
  final int? locationId;
  final String? type;

  const FetchDevicesWithFilters({this.locationId, this.type});

  @override
  List<Object?> get props => [locationId, type];
}

class ScanPrinters extends DeviceEvent {}

class RegisterPrinter extends DeviceEvent {
  final String name;
  final String ipAddress;
  final int port;
  final String? description;

  const RegisterPrinter({
    required this.name,
    required this.ipAddress,
    required this.port,
    this.description,
  });

  @override
  List<Object?> get props => [name, ipAddress, port, description];
}
