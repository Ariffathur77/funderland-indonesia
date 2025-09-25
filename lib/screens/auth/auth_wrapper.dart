import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // Gunakan BlocConsumer untuk mendengar state (listener) dan membangun UI (builder)
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        // Tampilkan SnackBar jika login berhasil
        if (state is Authenticated) {
          final snackBar = SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Login Berhasil',
              message: 'Selamat datang kembali, ${state.user.name}!',
              contentType: ContentType.success,
            ),
          );
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(snackBar);
        }
        // Tampilkan SnackBar jika ada error
        if (state is AuthFailure) {
          final snackBar = SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Gagal',
              message: state.message,
              contentType: ContentType.failure,
            ),
          );
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(snackBar);
        }
      },
      builder: (context, state) {
        // Jika state adalah Authenticated, tampilkan HomePage
        if (state is Authenticated) {
          return const HomePage();
        }
        // Jika state adalah Unauthenticated, tampilkan LoginPage
        if (state is Unauthenticated) {
          return const LoginPage();
        }
        // Jika state lainnya (Initial, Loading), tampilkan loading screen
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
