// lib/bloc/printer/printer_event.dart
part of 'printer_bloc.dart';

abstract class PrinterEvent {
  const PrinterEvent();
}

class LoadPrinterConfig extends PrinterEvent {
  const LoadPrinterConfig();
}

class SavePrinterConfig extends PrinterEvent {
  final Map<String, dynamic> config;
  const SavePrinterConfig({required this.config});
}

class ScanUSBPrinters extends PrinterEvent {
  final String? locationId;
  const ScanUSBPrinters({this.locationId});
}

class ScanBackendPrinters extends PrinterEvent {
  final String? locationId;
  const ScanBackendPrinters({this.locationId});
}

class SelectPrinter extends PrinterEvent {
  final Map<String, dynamic> printer;
  const SelectPrinter({required this.printer});
}

class RegisterPrinter extends PrinterEvent {
  final Map<String, dynamic> printerData;
  final String? locationId;

  const RegisterPrinter({required this.printerData, this.locationId});
}

class FetchPrinterStatus extends PrinterEvent {
  final int deviceId;
  const FetchPrinterStatus({required this.deviceId});
}

class TestPrinter extends PrinterEvent {
  final Map<String, dynamic> printer;
  const TestPrinter({required this.printer});
}

class ResolvePrinterDeviceId extends PrinterEvent {
  final String apiKey;
  const ResolvePrinterDeviceId({required this.apiKey});
}

class ScanBluetoothDevices extends PrinterEvent {
  const ScanBluetoothDevices();
}

class ConnectBluetoothDevice extends PrinterEvent {
  final dynamic device;
  const ConnectBluetoothDevice({required this.device});
}

class DisconnectBluetoothDevice extends PrinterEvent {
  const DisconnectBluetoothDevice();
}

class SelectLocation extends PrinterEvent {
  final String? locationId;
  final String? locationName;
  const SelectLocation({this.locationId, this.locationName});
}

class CheckPrinterConnection extends PrinterEvent {
  final int deviceId;
  const CheckPrinterConnection({required this.deviceId});
}
