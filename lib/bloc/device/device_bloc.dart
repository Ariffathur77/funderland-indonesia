import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../api/api_service.dart';
import '../../models/device.dart';

part 'device_event.dart';
part 'device_state.dart';

class DeviceBloc extends Bloc<DeviceEvent, DeviceState> {
  final ApiService apiService;

  DeviceBloc({required this.apiService}) : super(DeviceInitial()) {
    on<FetchDevices>(_onFetchDevices);
    on<AddDevice>(_onAddDevice);
    on<UpdateDevice>(_onUpdateDevice);
    on<DeleteDevice>(_onDeleteDevice);
  }

  // PENJELASAN: Handler ini sudah benar, tidak perlu diubah.
  void _onFetchDevices(FetchDevices event, Emitter<DeviceState> emit) async {
    emit(DeviceLoading());
    try {
      final devices = await apiService.getDevices();
      emit(DeviceLoaded(devices: devices));
    } catch (e) {
      emit(DeviceError(error: e.toString()));
    }
  }

  // --- PENJELASAN PERUBAHAN DI BAWAH INI ---

  void _onAddDevice(AddDevice event, Emitter<DeviceState> emit) async {
    final currentState = state;
    emit(DeviceLoading());
    try {
      // 1. Panggil API, yang akan mengembalikan device baru beserta ID-nya
      final newDevice = await apiService.createDevice(
        name: event.name,
        description: event.description,
      );

      // 2. Lakukan Optimistic Update
      if (currentState is DeviceLoaded) {
        final updatedList = List<Device>.from(currentState.devices)
          ..add(newDevice);
        emit(DeviceLoaded(devices: updatedList));
      } else {
        add(FetchDevices()); // Fallback jika state awal bukan list
      }
    } catch (e) {
      emit(DeviceError(error: e.toString()));
      emit(currentState); // Kembalikan state jika gagal
    }
  }

  void _onUpdateDevice(UpdateDevice event, Emitter<DeviceState> emit) async {
    final currentState = state;
    emit(DeviceLoading());
    try {
      // 1. Panggil API, yang akan mengembalikan device yang sudah diperbarui
      final updatedDevice = await apiService.updateDevice(
        deviceId: event.deviceId,
        name: event.name,
        description: event.description,
      );

      // 2. Lakukan Optimistic Update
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

    // 2. Lakukan Optimistic Update
    if (currentState is DeviceLoaded) {
      // Langsung hapus item dari list di UI
      final optimisticList = currentState.devices
          .where((device) => device.id != event.deviceId)
          .toList();
      emit(DeviceLoaded(devices: optimisticList));

      try {
        // Panggil API di background
        await apiService.deleteDevice(event.deviceId);
        // Jika berhasil, UI sudah benar, tidak perlu emit lagi.
      } catch (e) {
        // Jika gagal, kembalikan state semula dan tampilkan error
        emit(DeviceError(error: "Gagal menghapus device: ${e.toString()}"));
        emit(currentState);
      }
    }
  }
}
