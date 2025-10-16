part of 'printer_bloc.dart';

abstract class PrinterEvent extends Equatable {
  const PrinterEvent();

  @override
  List<Object?> get props => [];
}

class LoadPrinterConfig extends PrinterEvent {}

class SavePrinterConfig extends PrinterEvent {
  final Map<String, dynamic> config;

  const SavePrinterConfig({required this.config});

  @override
  List<Object?> get props => [config];
}

class ScanUSBPrinters extends PrinterEvent {}

class ScanBackendPrinters extends PrinterEvent {
  final String? locationId;

  const ScanBackendPrinters({this.locationId});

  @override
  List<Object?> get props => [locationId];
}

class SelectPrinter extends PrinterEvent {
  final Map<String, dynamic> printer;

  const SelectPrinter({required this.printer});

  @override
  List<Object?> get props => [printer];
}

class RegisterPrinter extends PrinterEvent {
  final Map<String, dynamic> printerData;

  const RegisterPrinter({required this.printerData});

  @override
  List<Object?> get props => [printerData];
}

class TestPrinter extends PrinterEvent {
  final Map<String, dynamic> printer;

  const TestPrinter({required this.printer});

  @override
  List<Object?> get props => [printer];
}

class ScanBluetoothDevices extends PrinterEvent {}

class ConnectBluetoothDevice extends PrinterEvent {
  final dynamic device; // fbp.BluetoothDevice

  const ConnectBluetoothDevice({required this.device});

  @override
  List<Object?> get props => [device];
}

class DisconnectBluetoothDevice extends PrinterEvent {}

class SelectLocation extends PrinterEvent {
  final String locationId;
  final String locationName;

  const SelectLocation({required this.locationId, required this.locationName});

  @override
  List<Object?> get props => [locationId, locationName];
}
