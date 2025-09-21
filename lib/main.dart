import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/bloc/auth_bloc.dart';
import 'package:funderland_indonesia/screens/auth/auth_wrapper.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  runApp(const AppProviders());
}

class AppProviders extends StatelessWidget {
  const AppProviders({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider(
      create: (context) => ApiService(),
      child: BlocProvider(
        create: (context) => AuthBloc(apiService: context.read<ApiService>()),
        child: const MyApp(), // Panggil MyApp di sini
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (context) => AuthBloc(apiService: context.read<ApiService>()),
        ),
        // jika ada lagi
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Funderland Indonesia',
        home: const AuthWrapper(),
      ),
    );
  }
}
