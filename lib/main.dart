import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;

// API
import 'package:funderland_indonesia/api/api_client.dart';

// Blocs
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';

import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';

import 'package:funderland_indonesia/bloc/customer_sales_history/customer_sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/booking/booking_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/bloc/roles/role_management_bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_bloc.dart';
import 'package:funderland_indonesia/bloc/printer/printer_bloc.dart';

// Repositories
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/repositories/customer_auth_repository.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/dashboard_repository.dart';
import 'package:funderland_indonesia/repositories/device_repository.dart';
import 'package:funderland_indonesia/repositories/event_category_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';
import 'package:funderland_indonesia/repositories/role_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';

// Screens
import 'package:funderland_indonesia/screens/landing_page.dart';
import 'package:timezone/timezone.dart' as tz;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 🔤 Google Fonts runtime fetch (biar gak error di web)
  GoogleFonts.config.allowRuntimeFetching = true;

  // 🌏 Lokal Indonesia
  await initializeDateFormatting('id_ID', null);

  // 🕐 Initialize timezone database
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

  runApp(const AppBootstrap());
}

/// Pisahin biar main() rapih + gampang debug
class AppBootstrap extends StatelessWidget {
  const AppBootstrap({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<ApiClient>(
      create: (_) => ApiClient(debug: true),
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>(
            create: (context) =>
                AuthRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<CustomerAuthRepository>(
            create: (context) =>
                CustomerAuthRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<RoleRepository>(
            create: (context) =>
                RoleRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<EventCategoryRepository>(
            create: (context) =>
                EventCategoryRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<EventLocationRepository>(
            create: (context) =>
                EventLocationRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<EventManagementRepository>(
            create: (context) =>
                EventManagementRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<DashboardRepository>(
            create: (context) =>
                DashboardRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider(
            create: (context) =>
                BookingRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<DeviceRepository>(
            create: (context) =>
                DeviceRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<UserRepository>(
            create: (context) =>
                UserRepository(apiClient: context.read<ApiClient>()),
          ),
          RepositoryProvider<PrinterRepository>(
            create: (context) =>
                PrinterRepository(apiClient: context.read<ApiClient>()),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            // ✅ STAFF/ADMIN AUTH
            BlocProvider<AuthBloc>(
              create: (context) =>
                  AuthBloc(authRepository: context.read<AuthRepository>())
                    ..add(AuthAppStarted()),
            ),

            // ✅ CUSTOMER AUTH (FIX: gak pakai repo undefined)
            BlocProvider<CustomerAuthBloc>(
              create: (context) => CustomerAuthBloc(
                customerAuthRepository: context.read<CustomerAuthRepository>(),
              )..add(CustomerAuthAppStarted()),
            ),

            BlocProvider<CustomerSalesHistoryBloc>(
              create: (context) => CustomerSalesHistoryBloc(
                customerAuthRepository: context.read<CustomerAuthRepository>(),
              ),
            ),

            BlocProvider<RoleManagementBloc>(
              create: (context) => RoleManagementBloc(
                roleRepository: context.read<RoleRepository>(),
              ),
            ),

            BlocProvider<DashboardBloc>(
              create: (context) => DashboardBloc(
                dashboardRepository: context.read<DashboardRepository>(),
              ),
            ),

            BlocProvider<BookingBloc>(
              create: (context) => BookingBloc(
                bookingRepository: context.read<BookingRepository>(),
              ),
            ),

            BlocProvider<DeviceBloc>(
              create: (context) =>
                  DeviceBloc(repository: context.read<DeviceRepository>()),
            ),

            BlocProvider<CategoryBloc>(
              create: (context) => CategoryBloc(
                repository: context.read<EventCategoryRepository>(),
              ),
            ),

            BlocProvider<EventLocationBloc>(
              create: (context) => EventLocationBloc(
                repository: context.read<EventLocationRepository>(),
              ),
            ),

            BlocProvider<EventManagementBloc>(
              create: (context) => EventManagementBloc(
                repository: context.read<EventManagementRepository>(),
              ),
            ),

            BlocProvider<UserManagementBloc>(
              create: (context) => UserManagementBloc(
                userRepository: context.read<UserRepository>(),
              ),
            ),

            BlocProvider<SalesHistoryBloc>(
              create: (context) => SalesHistoryBloc(
                bookingRepository: context.read<BookingRepository>(),
              ),
            ),

            BlocProvider<PrinterBloc>(
              create: (context) =>
                  PrinterBloc(repository: context.read<PrinterRepository>()),
            ),
          ],
          child: const MyApp(),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Funderland Indonesia',
      theme: ThemeData(
        primarySwatch: Colors.orange,
        fontFamily: GoogleFonts.poppins().fontFamily,
        textTheme: GoogleFonts.poppinsTextTheme(),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orangeAccent,
            foregroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
        ),
      ),
      home: const LandingPage(),
    );
  }
}
