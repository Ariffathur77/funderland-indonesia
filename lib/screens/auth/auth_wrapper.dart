import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/user.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    _checkToken();
  }

  void _checkToken() async {
    final apiService = context.read<ApiService>();

    // Tunggu sesaat agar tidak terlalu cepat pindah halaman
    await Future.delayed(const Duration(seconds: 1));

    try {
      // 1. Coba ambil data profil. Ini sekaligus memvalidasi token.
      final user = await apiService.getUserProfile();

      // 2. Jika berhasil, berarti token valid
      if (mounted) {
        // Buat dan tampilkan SnackBar dengan benar
        final snackBar = SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Login Berhasil',
            // Gunakan nama dari data user yang didapat!
            message: 'Selamat datang kembali, ${user.name}!',
            contentType: ContentType.success,
          ),
        );

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(snackBar);

        // 3. Arahkan ke HomePage
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
      }
    } catch (e) {
      // 4. Jika gagal (token expired atau tidak valid), arahkan ke LoginPage
      if (mounted) {
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tampilkan loading screen sederhana saat pengecekan
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
