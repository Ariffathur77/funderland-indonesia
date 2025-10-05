import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/dashboard_response.dart';

abstract class DashboardState extends Equatable {
  @override
  List<Object> get props => [];
}

class DashboardInitial extends DashboardState {}

class DashboardLoading extends DashboardState {}

class DashboardLoaded extends DashboardState {
  final DashboardSummary summary;
  DashboardLoaded({required this.summary}); // Tambahkan { required ... }

  @override
  List<Object> get props => [summary]; // Jangan lupa tambahkan ke props untuk Equatable
}

class DashboardFailure extends DashboardState {
  final String error;
  DashboardFailure({required this.error}); // Tambahkan { required ... }

  @override
  List<Object> get props => [error]; // Jangan lupa tambahkan ke props
}
