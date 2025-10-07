import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/assets/images/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/dashboard_repository.dart';
import 'package:funderland_indonesia/repositories/device_repository.dart';
import 'package:funderland_indonesia/repositories/event_category_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/repositories/role_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure Google Fonts for web compatibility
  if (kIsWeb) {
    GoogleFonts.config.allowRuntimeFetching = false;
  }

  await initializeDateFormatting('id_ID', null);

  runApp(
    // 1. Sediakan ApiClient di level paling atas
    RepositoryProvider(
      create: (context) => ApiClient(),
      child: MultiRepositoryProvider(
        providers: [
          // 2. Buat repository yang bergantung pada ApiClient
          RepositoryProvider(
            create: (context) =>
                AuthRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                RoleRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                EventCategoryRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                EventLocationRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                EventManagementRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                DashboardRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) => BookingRepository(
              apiClient: context.read<ApiClient>(),
              authRepository: context.read<AuthRepository>(),
            ),
          ),
          RepositoryProvider(
            create: (context) =>
                DeviceRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                UserRepository(apiClient: context.read<ApiClient>()),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            // 3. Buat BLoC yang bergantung pada repository
            BlocProvider(
              create: (context) =>
                  AuthBloc(authRepository: context.read<AuthRepository>())
                    ..add(AuthAppStarted()), // Panggil event auto-login
            ),
            BlocProvider(
              create: (context) => RoleManagementBloc(
                roleRepository: context.read<RoleRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => DashboardBloc(
                dashboardRepository: context.read<DashboardRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => BookingBloc(
                bookingRepository: context.read<BookingRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) =>
                  DeviceBloc(repository: context.read<DeviceRepository>()),
            ),
            BlocProvider(
              create: (context) => CategoryBloc(
                repository: context.read<EventCategoryRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => EventLocationBloc(
                repository: context.read<EventLocationRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => EventManagementBloc(
                repository: context.read<EventManagementRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => RoleManagementBloc(
                roleRepository: context.read<RoleRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => UserManagementBloc(
                userRepository: context.read<UserRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => SalesHistoryBloc(
                bookingRepository: context.read<BookingRepository>(),
              ),
            ),

            // Tambahkan BlocProvider lain di sini
          ],
          child: const MyApp(),
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Funderland Indonesia',
      theme: ThemeData(/* ... Tema Anda sudah bagus ... */),
      home: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          if (state is AuthAuthenticated) {
            return const HomePage();
          }
          if (state is AuthUnauthenticated || state is AuthFailure) {
            return const LoginPage();
          }
          // Saat AuthInitial (startup) atau AuthLoading, tampilkan splash screen
          return const SplashScreen();
        },
      ),
    );
  }
}

/// Widget splash screen dengan branding
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            Image.network(
              Gambar.background,
              height: 100,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 100,
                width: 250,
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'FUNDERLAND',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),
            // Loading indicator
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
              ),
            ),
            const SizedBox(height: 24),
            // Loading text
            const Text(
              "Memeriksa sesi...",
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Mohon tunggu sebentar",
              style: TextStyle(fontSize: 14, color: Colors.grey[400]),
            ),
          ],
        ),
      ),
    );
  }
}
