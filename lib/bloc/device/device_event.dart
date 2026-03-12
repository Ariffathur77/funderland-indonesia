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

  // ✅ tambah kasirIds
  final List<int>? kasirIds;

  const AddDevice({
    required this.name,
    this.description,
    required this.apiKey,
    this.kasirIds,
  });

  @override
  List<Object?> get props => [name, description, apiKey, kasirIds];
}

class UpdateDevice extends DeviceEvent {
  final int deviceId; // Harus sama dengan ApiService
  final String name;
  final String? description;

  // ✅ tambah
  final String apiKey;

  // ✅ tambah kasirIds
  final List<int>? kasirIds;

  const UpdateDevice({
    required this.deviceId,
    required this.name,
    this.description,
    required this.apiKey,
    this.kasirIds,
  });

  @override
  List<Object?> get props => [deviceId, name, description, apiKey, kasirIds];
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
  final int? kasirId;

  const FetchDevicesWithFilters({this.locationId, this.type, this.kasirId});

  @override
  List<Object?> get props => [locationId, type, kasirId];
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

// -----------------------
// Cashier-specific Events
// -----------------------

class FetchCashiers extends DeviceEvent {}

class GetPrinterStatus extends DeviceEvent {
  final int deviceId;

  const GetPrinterStatus({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}

class TestPrint extends DeviceEvent {
  final int deviceId;

  const TestPrint({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}
