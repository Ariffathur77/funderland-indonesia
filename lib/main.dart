import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/bloc/event_management/event_management_bloc.dart';
import 'package:funderland_indonesia/screens/auth/auth_wrapper.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  // --- PERBAIKAN: Semua provider disatukan di sini ---
  runApp(
    // Menyediakan satu instance ApiService untuk seluruh aplikasi
    RepositoryProvider(
      create: (context) => ApiService(),
      // Menyediakan semua BLoC yang dibutuhkan
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) =>
                AuthBloc(apiService: context.read<ApiService>())..add(
                  CheckAuthStatus(),
                ), // <-- Langsung cek status login saat app mulai
          ),
          BlocProvider(
            create: (context) =>
                CategoryBloc(apiService: context.read<ApiService>()),
          ),
          BlocProvider(
            create: (context) =>
                EventLocationBloc(apiService: context.read<ApiService>()),
          ),
          BlocProvider(
            create: (context) =>
                DeviceBloc(apiService: context.read<ApiService>()),
          ),
          BlocProvider(
            create: (context) =>
                EventManagementBloc(apiService: context.read<ApiService>()),
          ),
        ],
        child: const MyApp(), // Panggil MyApp sebagai child terakhir
      ),
    ),
  );
}

// --- PERBAIKAN: MyApp sekarang menjadi widget UI murni ---
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Funderland Indonesia',
      theme: ThemeData(
        primarySwatch: Colors.orange,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const AuthWrapper(),
    );
  }
}
