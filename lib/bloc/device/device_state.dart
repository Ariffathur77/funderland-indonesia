part of 'device_bloc.dart';

abstract class DeviceState extends Equatable {
  const DeviceState();

  @override
  List<Object?> get props => [];
}

class DeviceInitial extends DeviceState {}

class DeviceLoading extends DeviceState {}

class DeviceLoaded extends DeviceState {
  final List<Device> devices;

  const DeviceLoaded({required this.devices});

  @override
  List<Object?> get props => [devices];
}

class DeviceError extends DeviceState {
  final String error;

  const DeviceError({required this.error});

  @override
  List<Object?> get props => [error];
}

class DeviceOperationSuccess extends DeviceState {
  final String message;

  const DeviceOperationSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class DevicePrintersScanned extends DeviceState {
  final List<Map<String, dynamic>> printers;

  const DevicePrintersScanned({required this.printers});

  @override
  List<Object?> get props => [printers];
}
