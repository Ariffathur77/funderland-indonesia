// import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
// import 'package:funderland_indonesia/screens/auth/login.dart';
// import 'package:funderland_indonesia/screens/home/home_page.dart';

// class AuthWrapper extends StatelessWidget {
//   const AuthWrapper({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return BlocConsumer<AuthBloc, AuthState>(
//       // Dengar hanya saat state berubah dari/ke Authenticated untuk notifikasi
//       listenWhen: (previous, current) =>
//           previous is! Authenticated && current is Authenticated,
//       listener: (context, state) {
//         if (state is Authenticated) {
//           final snackBar = SnackBar(
//             elevation: 0,
//             behavior: SnackBarBehavior.floating,
//             backgroundColor: Colors.transparent,
//             content: AwesomeSnackbarContent(
//               title: 'Login Berhasil',
//               message: 'Selamat datang kembali, ${state.user.name}!',
//               contentType: ContentType.success,
//             ),
//           );
//           ScaffoldMessenger.of(context)
//             ..hideCurrentSnackBar()
//             ..showSnackBar(snackBar);
//         }
//       },
//       builder: (context, state) {
//         // Jika state adalah Authenticated, langsung tampilkan HomePage
//         if (state is Authenticated) {
//           return const HomePage();
//         }
//         // Jika state lainnya, tampilkan LoginPage atau loading
//         // Unauthenticated, AuthFailure, AuthInitial, dll. akan menampilkan LoginPage
//         else {
//           return const LoginPage();
//         }
//       },
//     );
//   }
// }
