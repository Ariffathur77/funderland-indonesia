import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/auth_service.dart';
import 'package:funderland_indonesia/bloc/auth_bloc.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => AuthBloc(AuthService())),
        // jika ada lagi
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Funderland Indonesia',
        home: const LoginPage(),
      ),
    );
  }
}
