import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io' show Platform;

part 'printer_event.dart';
part 'printer_state.dart';

class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  final PrinterRepository _repository;

  PrinterBloc({required PrinterRepository repository})
    : _repository = repository,
      super(PrinterInitial()) {
    on<LoadPrinterConfig>(_onLoadPrinterConfig);
    on<SavePrinterConfig>(_onSavePrinterConfig);
    on<ScanUSBPrinters>(_onScanUSBPrinters);
    on<ScanBackendPrinters>(_onScanBackendPrinters);
    on<SelectPrinter>(_onSelectPrinter);
    on<RegisterPrinter>(_onRegisterPrinter);
    on<TestPrinter>(_onTestPrinter);
    on<ScanBluetoothDevices>(_onScanBluetoothDevices);
    on<ConnectBluetoothDevice>(_onConnectBluetoothDevice);
    on<DisconnectBluetoothDevice>(_onDisconnectBluetoothDevice);
    on<SelectLocation>(_onSelectLocation);
  }

  void _onLoadPrinterConfig(
    LoadPrinterConfig event,
    Emitter<PrinterState> emit,
  ) async {
    emit(PrinterLoading());
    try {
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('saved_printer_config');

      if (configJson != null) {
        final config = json.decode(configJson) as Map<String, dynamic>;
        emit(PrinterConfigLoaded(config: config));
      } else {
        emit(PrinterConfigLoaded(config: {}));
      }
    } catch (e) {
      emit(
        PrinterError(error: 'Failed to load printer config: ${e.toString()}'),
      );
    }
  }

  void _onSavePrinterConfig(
    SavePrinterConfig event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_printer_config', json.encode(event.config));
      emit(PrinterConfigSaved());
    } catch (e) {
      emit(
        PrinterError(error: 'Failed to save printer config: ${e.toString()}'),
      );
    }
  }

  void _onScanUSBPrinters(
    ScanUSBPrinters event,
    Emitter<PrinterState> emit,
  ) async {
    // Check if we're on desktop platform
    final isRunningOnDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    if (!isRunningOnDesktop) {
      emit(
        PrinterError(
          error: 'USB scanning is only available on desktop platforms',
        ),
      );
      return;
    }

    emit(PrinterLoading());
    try {
      final printers = await _repository.scanUSBPrinters();
      emit(USBPrintersScanned(printers: printers));
    } catch (e) {
      emit(PrinterError(error: 'Failed to scan USB printers: ${e.toString()}'));
    }
  }

  void _onScanBackendPrinters(
    ScanBackendPrinters event,
    Emitter<PrinterState> emit,
  ) async {
    emit(PrinterLoading());
    try {
      final printers = await _repository.scanBackendPrinters(event.locationId);
      emit(BackendPrintersScanned(printers: printers));
    } catch (e) {
      emit(
        PrinterError(error: 'Failed to scan backend printers: ${e.toString()}'),
      );
    }
  }

  void _onSelectPrinter(SelectPrinter event, Emitter<PrinterState> emit) async {
    try {
      emit(PrinterSelected(printer: event.printer));
    } catch (e) {
      emit(PrinterError(error: 'Failed to select printer: ${e.toString()}'));
    }
  }

  void _onRegisterPrinter(
    RegisterPrinter event,
    Emitter<PrinterState> emit,
  ) async {
    emit(PrinterLoading());
    try {
      final device = await _repository.registerPrinter(event.printerData);
      emit(PrinterRegistered(device: device));
    } catch (e) {
      emit(PrinterError(error: 'Failed to register printer: ${e.toString()}'));
    }
  }

  void _onTestPrinter(TestPrinter event, Emitter<PrinterState> emit) async {
    emit(PrinterLoading());
    try {
      final result = await _repository.testPrinter(event.printer);
      emit(PrinterTested(result: result));
    } catch (e) {
      emit(PrinterError(error: 'Failed to test printer: ${e.toString()}'));
    }
  }

  void _onScanBluetoothDevices(
    ScanBluetoothDevices event,
    Emitter<PrinterState> emit,
  ) async {
    // Check if we're on mobile platform
    final isRunningOnMobile = Platform.isAndroid || Platform.isIOS;

    if (!isRunningOnMobile) {
      emit(
        PrinterError(
          error: 'Bluetooth scanning is only available on mobile platforms',
        ),
      );
      return;
    }

    emit(PrinterLoading());
    try {
      final devices = await _repository.scanBluetoothDevices();
      emit(BluetoothDevicesScanned(devices: devices));
    } catch (e) {
      emit(
        PrinterError(
          error: 'Failed to scan Bluetooth devices: ${e.toString()}',
        ),
      );
    }
  }

  void _onConnectBluetoothDevice(
    ConnectBluetoothDevice event,
    Emitter<PrinterState> emit,
  ) async {
    emit(PrinterLoading());
    try {
      await _repository.connectBluetoothDevice(event.device);
      emit(BluetoothDeviceConnected(device: event.device));
    } catch (e) {
      emit(
        PrinterError(
          error: 'Failed to connect Bluetooth device: ${e.toString()}',
        ),
      );
    }
  }

  void _onDisconnectBluetoothDevice(
    DisconnectBluetoothDevice event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      await _repository.disconnectBluetoothDevice();
      emit(BluetoothDeviceDisconnected());
    } catch (e) {
      emit(
        PrinterError(
          error: 'Failed to disconnect Bluetooth device: ${e.toString()}',
        ),
      );
    }
  }

  void _onSelectLocation(
    SelectLocation event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      emit(
        LocationSelected(
          locationId: event.locationId,
          locationName: event.locationName,
        ),
      );
    } catch (e) {
      emit(PrinterError(error: 'Failed to select location: ${e.toString()}'));
    }
  }
}
