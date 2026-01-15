// lib/bloc/printer/printer_state.dart
part of 'printer_bloc.dart';

abstract class PrinterState extends Equatable {
  const PrinterState();

  @override
  List<Object?> get props => [];
}

class PrinterInitial extends PrinterState {
  const PrinterInitial();
}

// ✅ jangan pakai 1 loading generic terus (biar UI/log jelas)
enum PrinterBusyAction {
  loadingConfig,
  scanningUsb,
  scanningBackend,
  scanningBluetooth,
  connectingBluetooth,
  registering,
  fetchingStatus,
  testing,
  resolvingDevice,
}

class PrinterBusy extends PrinterState {
  final PrinterBusyAction action;
  const PrinterBusy({required this.action});

  @override
  List<Object?> get props => [action];
}

// backward-compatible (kalau UI kamu masih cek PrinterLoading)
class PrinterLoading extends PrinterState {
  const PrinterLoading();
}

class PrinterConfigLoaded extends PrinterState {
  final Map<String, dynamic> config;
  const PrinterConfigLoaded({required this.config});

  @override
  List<Object?> get props => [config];
}

class PrinterConfigSaved extends PrinterState {
  const PrinterConfigSaved();
}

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

class PrinterDeviceResolved extends PrinterState {
  final Map<String, dynamic> device;
  const PrinterDeviceResolved({required this.device});

  @override
  List<Object?> get props => [device];
}

class PrinterStatusLoaded extends PrinterState {
  final Map<String, dynamic> status;
  const PrinterStatusLoaded({required this.status});

  @override
  List<Object?> get props => [status];
}

class PrinterTested extends PrinterState {
  final Map<String, dynamic> result;
  const PrinterTested({required this.result});

  @override
  List<Object?> get props => [result];
}

class BluetoothDevicesScanned extends PrinterState {
  final List<dynamic> devices;
  const BluetoothDevicesScanned({required this.devices});

  @override
  List<Object?> get props => [devices];
}

class BluetoothDeviceConnected extends PrinterState {
  final dynamic device;
  const BluetoothDeviceConnected({required this.device});

  @override
  List<Object?> get props => [device];
}

class BluetoothDeviceDisconnected extends PrinterState {
  const BluetoothDeviceDisconnected();
}

class LocationSelected extends PrinterState {
  final String? locationId;
  final String? locationName;

  const LocationSelected({this.locationId, this.locationName});

  @override
  List<Object?> get props => [locationId, locationName];
}

class PrinterError extends PrinterState {
  final String error;
  const PrinterError({required this.error});

  @override
  List<Object?> get props => [error];
}

class PrinterConnectionChecked extends PrinterState {
  final bool isConnected;
  const PrinterConnectionChecked({required this.isConnected});

  @override
  List<Object?> get props => [isConnected];
}
