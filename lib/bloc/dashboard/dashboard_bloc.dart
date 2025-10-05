import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_event.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_state.dart';
import 'package:funderland_indonesia/repositories/dashboard_repository.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final DashboardRepository _dashboardRepository;

  DashboardBloc({required DashboardRepository dashboardRepository})
    : _dashboardRepository = dashboardRepository,
      super(DashboardInitial()) {
    on<LoadDashboardData>(_onLoadDashboardData);
  }

  void _onLoadDashboardData(
    LoadDashboardData event,
    Emitter<DashboardState> emit,
  ) async {
    // 1. Keluarkan state loading
    emit(DashboardLoading());

    // 2. Gunakan try-catch untuk menangani potensi error dari repository
    try {
      // 3. Panggil repository untuk mendapatkan data
      final summary = await _dashboardRepository.getDashboardSummary();

      // 4. Jika berhasil, keluarkan state Loaded dengan membawa data
      emit(DashboardLoaded(summary: summary));
    } catch (e) {
      // 5. Jika gagal (repository melempar exception), tangkap errornya
      //    dan keluarkan state Failure dengan pesan error
      emit(DashboardFailure(error: e.toString()));
    }
  }
}
