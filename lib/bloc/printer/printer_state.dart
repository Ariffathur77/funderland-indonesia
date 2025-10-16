part of 'printer_bloc.dart';

abstract class PrinterState extends Equatable {
  const PrinterState();

  @override
  List<Object?> get props => [];
}

class PrinterInitial extends PrinterState {}

class PrinterLoading extends PrinterState {}

class PrinterConfigLoaded extends PrinterState {
  final Map<String, dynamic> config;

  const PrinterConfigLoaded({required this.config});

  @override
  List<Object?> get props => [config];
}

class PrinterConfigSaved extends PrinterState {}

class USBPrintersScanned extends PrinterState {
  final List<Map<String, dynamic>> printers;

  const USBPrintersScanned({required this.printers});

  @override
  List<Object?> get props => [printers];
}

class BackendPrintersScanned extends PrinterState {
  final List<Map<String, dynamic>> printers;

  const BackendPrintersScanned({required this.printers});

  @override
  List<Object?> get props => [printers];
}

class PrinterSelected extends PrinterState {
  final Map<String, dynamic> printer;

  const PrinterSelected({required this.printer});

  @override
  List<Object?> get props => [printer];
}

class PrinterRegistered extends PrinterState {
  final Map<String, dynamic> device;

  const PrinterRegistered({required this.device});

  @override
  List<Object?> get props => [device];
}

class PrinterTested extends PrinterState {
  final Map<String, dynamic> result;

  const PrinterTested({required this.result});

  @override
  List<Object?> get props => [result];
}

class BluetoothDevicesScanned extends PrinterState {
  final List<dynamic> devices; // List<fbp.BluetoothDevice>

  const BluetoothDevicesScanned({required this.devices});

  @override
  List<Object?> get props => [devices];
}

class BluetoothDeviceConnected extends PrinterState {
  final dynamic device; // fbp.BluetoothDevice

  const BluetoothDeviceConnected({required this.device});

  @override
  List<Object?> get props => [device];
}

class BluetoothDeviceDisconnected extends PrinterState {}

class LocationSelected extends PrinterState {
  final String locationId;
  final String locationName;

  const LocationSelected({
    required this.locationId,
    required this.locationName,
  });

  @override
  List<Object?> get props => [locationId, locationName];
}

class PrinterError extends PrinterState {
  final String error;

  const PrinterError({required this.error});

  @override
  List<Object?> get props => [error];
}
