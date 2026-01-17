// lib/bloc/printer/printer_bloc.dart
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:funderland_indonesia/repositories/printer_repository.dart';

part 'printer_event.dart';
part 'printer_state.dart';

class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  final PrinterRepository _repository;

  PrinterBloc({required PrinterRepository repository})
    : _repository = repository,
      super(const PrinterInitial()) {
    on<LoadPrinterConfig>(_onLoadPrinterConfig);
    on<SavePrinterConfig>(_onSavePrinterConfig);

    on<ScanUSBPrinters>(_onScanUSBPrinters);
    on<ScanBackendPrinters>(_onScanBackendPrinters);

    on<SelectPrinter>(_onSelectPrinter);
    on<RegisterPrinter>(_onRegisterPrinter);

    on<FetchPrinterStatus>(_onFetchPrinterStatus);
    on<TestPrinter>(_onTestPrinter);

    on<ResolvePrinterDeviceId>(_onResolvePrinterDeviceId);

    on<ScanBluetoothDevices>(_onScanBluetoothDevices);
    on<ConnectBluetoothDevice>(_onConnectBluetoothDevice);
    on<DisconnectBluetoothDevice>(_onDisconnectBluetoothDevice);

    on<SelectLocation>(_onSelectLocation);
    on<CheckPrinterConnection>(_onCheckPrinterConnection);
  }

  String _prettyError(Object e) =>
      e.toString().replaceFirst('Exception: ', '').trim();

  bool _isMobile() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> _onLoadPrinterConfig(
    LoadPrinterConfig event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.loadingConfig));
    try {
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('saved_printer_config');

      if (configJson == null || configJson.trim().isEmpty) {
        emit(const PrinterConfigLoaded(config: {}));
        return;
      }

      final decoded = json.decode(configJson);
      if (decoded is Map<String, dynamic>) {
        emit(PrinterConfigLoaded(config: decoded));
      } else {
        emit(const PrinterConfigLoaded(config: {}));
      }
    } catch (e) {
      emit(PrinterError(error: 'Gagal load config: ${_prettyError(e)}'));
    }
  }

  Future<void> _onSavePrinterConfig(
    SavePrinterConfig event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_printer_config', json.encode(event.config));
      emit(const PrinterConfigSaved());
    } catch (e) {
      emit(PrinterError(error: 'Gagal simpan config: ${_prettyError(e)}'));
    }
  }

  // ✅ USB scan di app ini = scan backend + filter usb (jadi tetap aman di Web)
  Future<void> _onScanUSBPrinters(
    ScanUSBPrinters event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.scanningUsb));
    try {
      final printers = await _repository.scanUSBPrinters(
        locationId: event.locationId,
      );
      emit(USBPrintersScanned(printers: printers));
    } catch (e) {
      emit(PrinterError(error: 'Scan USB gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onScanBackendPrinters(
    ScanBackendPrinters event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.scanningBackend));
    try {
      final printers = await _repository.scanBackendPrinters(
        locationId: event.locationId,
      );
      emit(BackendPrintersScanned(printers: printers));
    } catch (e) {
      emit(PrinterError(error: 'Scan backend gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onSelectPrinter(
    SelectPrinter event,
    Emitter<PrinterState> emit,
  ) async {
    emit(PrinterSelected(printer: event.printer));
  }

  Future<void> _onRegisterPrinter(
    RegisterPrinter event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.registering));
    try {
      final device = await _repository.registerPrinter(
        printerData: event.printerData,
        locationId: event.locationId,
      );

      emit(PrinterRegistered(device: device));
    } catch (e) {
      emit(PrinterError(error: 'Register gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onFetchPrinterStatus(
    FetchPrinterStatus event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.fetchingStatus));
    try {
      final status = await _repository.getPrinterStatus(event.deviceId);
      emit(PrinterStatusLoaded(status: status));
    } catch (e) {
      emit(PrinterError(error: 'Ambil status gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onTestPrinter(
    TestPrinter event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.testing));
    try {
      final result = await _repository.testPrinter(event.printer);
      emit(PrinterTested(result: result));
    } catch (e) {
      emit(PrinterError(error: 'Test gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onResolvePrinterDeviceId(
    ResolvePrinterDeviceId event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.resolvingDevice));
    try {
      final device = await _repository.resolveDeviceByApiKey(event.apiKey);
      emit(PrinterDeviceResolved(device: device));
    } catch (e) {
      emit(PrinterError(error: 'Resolve device gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onScanBluetoothDevices(
    ScanBluetoothDevices event,
    Emitter<PrinterState> emit,
  ) async {
    if (!_isMobile()) {
      emit(
        const PrinterError(
          error: 'Bluetooth scanning hanya tersedia di Android/iOS.',
        ),
      );
      return;
    }

    emit(const PrinterBusy(action: PrinterBusyAction.scanningBluetooth));
    try {
      final devices = await _repository.scanBluetoothDevices();
      emit(BluetoothDevicesScanned(devices: devices));
    } catch (e) {
      emit(PrinterError(error: 'Scan bluetooth gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onConnectBluetoothDevice(
    ConnectBluetoothDevice event,
    Emitter<PrinterState> emit,
  ) async {
    emit(const PrinterBusy(action: PrinterBusyAction.connectingBluetooth));
    try {
      await _repository.connectBluetoothDevice(event.device);
      emit(BluetoothDeviceConnected(device: event.device));
    } catch (e) {
      emit(PrinterError(error: 'Connect bluetooth gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onDisconnectBluetoothDevice(
    DisconnectBluetoothDevice event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      await _repository.disconnectBluetoothDevice();
      emit(const BluetoothDeviceDisconnected());
    } catch (e) {
      emit(PrinterError(error: 'Disconnect gagal: ${_prettyError(e)}'));
    }
  }

  Future<void> _onSelectLocation(
    SelectLocation event,
    Emitter<PrinterState> emit,
  ) async {
    emit(
      LocationSelected(
        locationId: event.locationId,
        locationName: event.locationName,
      ),
    );
  }

  Future<void> _onCheckPrinterConnection(
    CheckPrinterConnection event,
    Emitter<PrinterState> emit,
  ) async {
    try {
      final isConnected = await _repository.checkPrinterConnection(
        event.deviceId,
      );
      emit(PrinterConnectionChecked(isConnected: isConnected));
    } catch (e) {
      emit(PrinterError(error: 'Check connection gagal: ${_prettyError(e)}'));
    }
  }
}
