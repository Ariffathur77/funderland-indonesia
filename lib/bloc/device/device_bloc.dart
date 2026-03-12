import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/device.dart';
import 'package:funderland_indonesia/models/cashier_option.dart';
import 'package:funderland_indonesia/repositories/device_repository.dart';
part 'device_event.dart';
part 'device_state.dart';

class DeviceBloc extends Bloc<DeviceEvent, DeviceState> {
  final DeviceRepository _repository;

  DeviceBloc({required DeviceRepository repository})
    : _repository = repository,
      super(DeviceInitial()) {
    on<FetchDevices>(_onFetchDevices);
    on<FetchDevicesWithFilters>(_onFetchDevicesWithFilters);
    on<AddDevice>(_onAddDevice);
    on<UpdateDevice>(_onUpdateDevice);
    on<DeleteDevice>(_onDeleteDevice);
    on<ScanPrinters>(_onScanPrinters);
    on<RegisterPrinter>(_onRegisterPrinter);
    on<FetchCashiers>(_onFetchCashiers);
    on<GetPrinterStatus>(_onGetPrinterStatus);
    on<TestPrint>(_onTestPrint);
  }

  void _onFetchDevices(FetchDevices event, Emitter<DeviceState> emit) async {
    emit(DeviceLoading());
    try {
      final devices = await _repository.getDevices();
      emit(DeviceLoaded(devices: devices));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  void _onFetchDevicesWithFilters(
    FetchDevicesWithFilters event,
    Emitter<DeviceState> emit,
  ) async {
    emit(DeviceLoading());
    try {
      final devices = await _repository.getDevices(
        locationId: event.locationId,
        type: event.type,
        kasirId: event.kasirId,
      );
      emit(DeviceLoaded(devices: devices));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  void _onAddDevice(AddDevice event, Emitter<DeviceState> emit) async {
    final currentState = state;
    emit(DeviceLoading());
    try {
      final newDevice = await _repository.createDevice(
        name: event.name,
        description: event.description,
        apiKey: event.apiKey, // ✅ tambah
        kasirIds: event.kasirIds, // ✅ tambah kasirIds
      );

      if (currentState is DeviceLoaded) {
        final updatedList = List<Device>.from(currentState.devices)
          ..add(newDevice);
        emit(DeviceLoaded(devices: updatedList));
      } else {
        add(FetchDevices());
      }
    } catch (e) {
      emit(DeviceError(error: e.toString()));
      emit(currentState);
    }
  }

  void _onUpdateDevice(UpdateDevice event, Emitter<DeviceState> emit) async {
    final currentState = state;
    emit(DeviceLoading());
    try {
      final updatedDevice = await _repository.updateDevice(
        deviceId: event.deviceId,
        name: event.name,
        description: event.description,
        apiKey: event.apiKey, // ✅ tambah
        kasirIds: event.kasirIds, // ✅ tambah kasirIds
      );

      if (currentState is DeviceLoaded) {
        final updatedList = currentState.devices.map((device) {
          return device.id == updatedDevice.id ? updatedDevice : device;
        }).toList();
        emit(DeviceLoaded(devices: updatedList));
      } else {
        add(FetchDevices());
      }
    } catch (e) {
      emit(DeviceError(error: e.toString()));
      emit(currentState);
    }
  }

  void _onDeleteDevice(DeleteDevice event, Emitter<DeviceState> emit) async {
    final currentState = state;

    if (currentState is DeviceLoaded) {
      final optimisticList = currentState.devices
          .where((device) => device.id != event.deviceId)
          .toList();
      emit(DeviceLoaded(devices: optimisticList));

      try {
        await _repository.deleteDevice(event.deviceId);
      } catch (e) {
        emit(DeviceError(error: "Gagal menghapus device: ${e.toString()}"));
        emit(currentState);
      }
    }
  }

  void _onScanPrinters(ScanPrinters event, Emitter<DeviceState> emit) async {
    emit(DeviceLoading());
    try {
      final printers = await _repository.scanPrinters();
      emit(DevicePrintersScanned(printers: printers));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  void _onRegisterPrinter(
    RegisterPrinter event,
    Emitter<DeviceState> emit,
  ) async {
    final currentState = state;
    emit(DeviceLoading());
    try {
      final newDevice = await _repository.registerPrinter(
        name: event.name,
        ipAddress: event.ipAddress,
        port: event.port,
        description: event.description,
      );

      if (currentState is DeviceLoaded) {
        final updatedList = List<Device>.from(currentState.devices)
          ..add(newDevice);
        emit(DeviceLoaded(devices: updatedList));
      } else {
        add(FetchDevices());
      }
    } catch (e) {
      emit(DeviceError(error: e.toString()));
      emit(currentState);
    }
  }

  void _onFetchCashiers(FetchCashiers event, Emitter<DeviceState> emit) async {
    emit(DeviceLoading());
    try {
      final cashiers = await _repository.getCashiers();
      emit(CashiersLoaded(cashiers: cashiers));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  void _onGetPrinterStatus(
    GetPrinterStatus event,
    Emitter<DeviceState> emit,
  ) async {
    emit(DeviceLoading());
    try {
      final printerStatus = await _repository.getPrinterStatus(event.deviceId);
      emit(PrinterStatusLoaded(printerStatus: printerStatus));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  void _onTestPrint(TestPrint event, Emitter<DeviceState> emit) async {
    emit(DeviceLoading());
    try {
      final result = await _repository.testPrint(event.deviceId);
      emit(PrintTestResult(result: result));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }
}
