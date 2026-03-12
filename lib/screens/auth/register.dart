// import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/assets/gambar.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
// import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

// class RegisterPage extends StatefulWidget {
//   const RegisterPage({super.key});

//   @override
//   State<RegisterPage> createState() => _RegisterPageState();
// }

// class _RegisterPageState extends State<RegisterPage> {
//   final _formKey = GlobalKey<FormState>();
//   final _nameController = TextEditingController();
//   final _usernameController = TextEditingController();
//   final _emailController = TextEditingController();
//   final _phoneController = TextEditingController();
//   final _passwordController = TextEditingController();
//   final _confirmPasswordController = TextEditingController();
//   bool _obscurePassword = true;
//   bool _obscureConfirmPassword = true;
//   bool _agreeToTerms = false;

//   @override
//   void dispose() {
//     _nameController.dispose();
//     _usernameController.dispose();
//     _emailController.dispose();
//     _phoneController.dispose();
//     _passwordController.dispose();
//     _confirmPasswordController.dispose();
//     super.dispose();
//   }

//   void _register() {
//     if (!_agreeToTerms) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           elevation: 0,
//           behavior: SnackBarBehavior.floating,
//           backgroundColor: Colors.transparent,
//           content: AwesomeSnackbarContent(
//             title: 'Perhatian!',
//             message: 'Anda harus menyetujui syarat dan ketentuan',
//             contentType: ContentType.warning,
//           ),
//         ),
//       );
//       return;
//     }

//     if (_formKey.currentState!.validate()) {
//       context.read<AuthBloc>().add(
//         AuthRegisterRequested(
//           name: _nameController.text.trim(),
//           username: _usernameController.text.trim(),
//           email: _emailController.text.trim(),
//           phone: _phoneController.text.trim(),
//           password: _passwordController.text,
//         ),
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final size = MediaQuery.of(context).size;
//     final isDesktop = size.width > 900;
//     final isTablet = size.width > 600 && size.width <= 900;

//     return Scaffold(
//       body: BlocListener<AuthBloc, AuthState>(
//         listener: (context, state) {
//           if (state is AuthFailure) {
//             ScaffoldMessenger.of(context).showSnackBar(
//               SnackBar(
//                 elevation: 0,
//                 behavior: SnackBarBehavior.floating,
//                 backgroundColor: Colors.transparent,
//                 content: AwesomeSnackbarContent(
//                   title: 'Registrasi Gagal!',
//                   message: state.error,
//                   contentType: ContentType.failure,
//                 ),
//               ),
//             );
//           }

//           if (state is AuthAuthenticated) {
//             ScaffoldMessenger.of(context).showSnackBar(
//               SnackBar(
//                 elevation: 0,
//                 behavior: SnackBarBehavior.floating,
//                 backgroundColor: Colors.transparent,
//                 content: AwesomeSnackbarContent(
//                   title: 'Registrasi Berhasil!',
//                   message: 'Selamat datang di Funderland Indonesia!',
//                   contentType: ContentType.success,
//                 ),
//               ),
//             );
//           }
//         },
//         child: Container(
//           decoration: BoxDecoration(
//             gradient: LinearGradient(
//               begin: Alignment.topLeft,
//               end: Alignment.bottomRight,
//               colors: [
//                 Colors.orange.shade50,
//                 Colors.white,
//                 Colors.orange.shade50,
//               ],
//             ),
//           ),
//           child: SafeArea(
//             child: Column(
//               children: [
//                 // Custom AppBar
//                 Padding(
//                   padding: EdgeInsets.symmetric(
//                     horizontal: isDesktop ? 48.0 : (isTablet ? 40.0 : 24.0),
//                     vertical: 16.0,
//                   ),
//                   child: Row(
//                     children: [
//                       Container(
//                         decoration: BoxDecoration(
//                           color: Colors.white,
//                           borderRadius: BorderRadius.circular(20),
//                           boxShadow: [
//                             BoxShadow(
//                               // ignore: deprecated_member_use
//                               color: Colors.black.withOpacity(0.05),
//                               blurRadius: 8,
//                               offset: const Offset(0, 2),
//                             ),
//                           ],
//                         ),
//                         child: IconButton(
//                           icon: Icon(
//                             Icons.arrow_back_rounded,
//                             color: Colors.orange.shade600,
//                           ),
//                           onPressed: () => Navigator.pop(context),
//                         ),
//                       ),
//                       const SizedBox(width: 16),
//                       const Text(
//                         'Kembali',
//                         style: TextStyle(
//                           fontSize: 16,
//                           fontWeight: FontWeight.w600,
//                           color: Colors.black87,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),

//                 // Content
//                 Expanded(
//                   child: Center(
//                     child: SingleChildScrollView(
//                       child: Padding(
//                         padding: EdgeInsets.symmetric(
//                           horizontal: isDesktop
//                               ? 48.0
//                               : (isTablet ? 40.0 : 24.0),
//                           vertical: 24.0,
//                         ),
//                         child: isDesktop
//                             ? _buildDesktopLayout()
//                             : _buildMobileLayout(),
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildDesktopLayout() {
//     return Container(
//       constraints: const BoxConstraints(maxWidth: 1000),
//       child: Card(
//         elevation: 8,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
//         child: Row(
//           children: [
//             // Left side - Branding
//             Expanded(
//               child: Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Image.network(Gambar.logo, height: 80),
//                   const SizedBox(height: 32),
//                   const Text(
//                     'Bergabunglah\nBersama Kami',
//                     style: TextStyle(
//                       fontSize: 32,
//                       fontWeight: FontWeight.bold,
//                       color: Colors.black,
//                       height: 1.3,
//                     ),
//                     textAlign: TextAlign.center,
//                   ),
//                   const SizedBox(height: 16),
//                   Text(
//                     'Daftar sekarang dan mulai\nperjalanan finansial Anda',
//                     style: TextStyle(
//                       fontSize: 16,
//                       color: Colors.black,
//                       height: 1.5,
//                     ),
//                     textAlign: TextAlign.center,
//                   ),
//                 ],
//               ),
//             ),
//             // Right side - Register Form
//             Expanded(
//               child: Container(
//                 padding: const EdgeInsets.all(48),
//                 child: _buildRegisterForm(),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildMobileLayout() {
//     return Container(
//       constraints: const BoxConstraints(maxWidth: 500),
//       child: Card(
//         elevation: 8,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
//         child: Container(
//           padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
//           child: Column(
//             children: [
//               // Logo/Icon
//               Image.network(Gambar.logo, height: 80),
//               const SizedBox(height: 24),
//               _buildRegisterForm(),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildRegisterForm() {
//     return Form(
//       key: _formKey,
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.stretch,
//         children: [
//           const Text(
//             'Buat Akun Baru',
//             textAlign: TextAlign.center,
//             style: TextStyle(
//               fontSize: 28,
//               fontWeight: FontWeight.bold,
//               color: Colors.black87,
//             ),
//           ),
//           const SizedBox(height: 8),
//           Text(
//             'Isi data diri Anda dengan lengkap',
//             textAlign: TextAlign.center,
//             style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
//           ),
//           const SizedBox(height: 32),

//           // Name Input
//           TextFormField(
//             controller: _nameController,
//             decoration: InputDecoration(
//               labelText: 'Nama Lengkap',
//               hintText: 'Masukkan nama lengkap Anda',
//               prefixIcon: Icon(
//                 Icons.person_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//             ),
//             validator: (v) =>
//                 (v?.isEmpty ?? true) ? 'Nama lengkap wajib diisi' : null,
//           ),
//           const SizedBox(height: 16),

//           // Username Input
//           TextFormField(
//             controller: _usernameController,
//             decoration: InputDecoration(
//               labelText: 'Username',
//               hintText: 'Pilih username unik Anda',
//               prefixIcon: Icon(
//                 Icons.alternate_email_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//             ),
//             validator: (v) =>
//                 (v?.isEmpty ?? true) ? 'Username wajib diisi' : null,
//           ),
//           const SizedBox(height: 16),

//           // Email Input
//           TextFormField(
//             controller: _emailController,
//             decoration: InputDecoration(
//               labelText: 'Email',
//               hintText: 'nama@email.com',
//               prefixIcon: Icon(
//                 Icons.email_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//             ),
//             keyboardType: TextInputType.emailAddress,
//             validator: (v) {
//               if (v?.isEmpty ?? true) return 'Email wajib diisi';
//               if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v!)) {
//                 return 'Format email tidak valid';
//               }
//               return null;
//             },
//           ),
//           const SizedBox(height: 16),

//           // Phone Input
//           TextFormField(
//             controller: _phoneController,
//             decoration: InputDecoration(
//               labelText: 'Nomor Telepon',
//               hintText: '08xxxxxxxxxx',
//               prefixIcon: Icon(
//                 Icons.phone_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//             ),
//             keyboardType: TextInputType.phone,
//             validator: (v) =>
//                 (v?.isEmpty ?? true) ? 'Nomor telepon wajib diisi' : null,
//           ),
//           const SizedBox(height: 16),

//           // Password Input
//           TextFormField(
//             controller: _passwordController,
//             obscureText: _obscurePassword,
//             decoration: InputDecoration(
//               labelText: 'Password',
//               hintText: 'Minimal 6 karakter',
//               prefixIcon: Icon(
//                 Icons.lock_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//               suffixIcon: IconButton(
//                 icon: Icon(
//                   _obscurePassword
//                       ? Icons.visibility_off_rounded
//                       : Icons.visibility_rounded,
//                   color: Colors.grey.shade600,
//                 ),
//                 onPressed: () =>
//                     setState(() => _obscurePassword = !_obscurePassword),
//               ),
//             ),
//             validator: (v) {
//               if (v?.isEmpty ?? true) return 'Password wajib diisi';
//               if (v!.length < 6) return 'Password minimal 6 karakter';
//               return null;
//             },
//           ),
//           const SizedBox(height: 16),

//           // Confirm Password Input
//           TextFormField(
//             controller: _confirmPasswordController,
//             obscureText: _obscureConfirmPassword,
//             decoration: InputDecoration(
//               labelText: 'Konfirmasi Password',
//               hintText: 'Masukkan password yang sama',
//               prefixIcon: Icon(
//                 Icons.lock_outline_rounded,
//                 color: Colors.orange.shade600,
//               ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               enabledBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.grey.shade300),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(12),
//                 borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
//               ),
//               filled: true,
//               fillColor: Colors.grey.shade50,
//               suffixIcon: IconButton(
//                 icon: Icon(
//                   _obscureConfirmPassword
//                       ? Icons.visibility_off_rounded
//                       : Icons.visibility_rounded,
//                   color: Colors.grey.shade600,
//                 ),
//                 onPressed: () => setState(
//                   () => _obscureConfirmPassword = !_obscureConfirmPassword,
//                 ),
//               ),
//             ),
//             validator: (v) {
//               if (v?.isEmpty ?? true) return 'Konfirmasi password wajib diisi';
//               if (v != _passwordController.text) {
//                 return 'Password tidak cocok';
//               }
//               return null;
//             },
//           ),
//           const SizedBox(height: 20),

//           // Terms and Conditions Checkbox
//           Container(
//             decoration: BoxDecoration(
//               // ignore: deprecated_member_use
//               color: Colors.orange.shade50.withOpacity(0.5),
//               borderRadius: BorderRadius.circular(12),
//               border: Border.all(color: Colors.orange.shade200),
//             ),
//             padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//             child: Row(
//               children: [
//                 Checkbox(
//                   value: _agreeToTerms,
//                   onChanged: (v) => setState(() => _agreeToTerms = v ?? false),
//                   activeColor: Colors.orange.shade600,
//                   shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(4),
//                   ),
//                 ),
//                 Expanded(
//                   child: GestureDetector(
//                     onTap: () => setState(() => _agreeToTerms = !_agreeToTerms),
//                     child: Text.rich(
//                       TextSpan(
//                         text: 'Saya setuju dengan ',
//                         style: TextStyle(
//                           color: Colors.grey.shade700,
//                           fontSize: 14,
//                         ),
//                         children: [
//                           TextSpan(
//                             text: 'Syarat dan Ketentuan',
//                             style: TextStyle(
//                               color: Colors.orange.shade600,
//                               fontWeight: FontWeight.bold,
//                             ),
//                           ),
//                           const TextSpan(text: ' yang berlaku'),
//                         ],
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(height: 24),

//           // Register Button
//           BlocBuilder<AuthBloc, AuthState>(
//             builder: (context, state) {
//               final isLoading = state is AuthLoading;
//               return Container(
//                 height: 56,
//                 decoration: BoxDecoration(
//                   gradient: LinearGradient(
//                     colors: [Colors.orange.shade400, Colors.orange.shade600],
//                   ),
//                   borderRadius: BorderRadius.circular(12),
//                   boxShadow: [
//                     BoxShadow(
//                       // ignore: deprecated_member_use
//                       color: Colors.orange.shade300.withOpacity(0.5),
//                       blurRadius: 8,
//                       offset: const Offset(0, 4),
//                     ),
//                   ],
//                 ),
//                 child: ElevatedButton(
//                   onPressed: isLoading ? null : _register,
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: Colors.transparent,
//                     foregroundColor: Colors.white,
//                     shadowColor: Colors.transparent,
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                   ),
//                   child: isLoading
//                       ? const SizedBox(
//                           height: 24,
//                           width: 24,
//                           child: CircularProgressIndicator(
//                             color: Colors.white,
//                             strokeWidth: 2.5,
//                           ),
//                         )
//                       : const Text(
//                           'Daftar Sekarang',
//                           style: TextStyle(
//                             fontSize: 16,
//                             fontWeight: FontWeight.bold,
//                             letterSpacing: 0.5,
//                           ),
//                         ),
//                 ),
//               );
//             },
//           ),
//           const SizedBox(height: 24),

//           // Login Link
//           Wrap(
//             alignment: WrapAlignment.center,
//             children: [
//               Text(
//                 'Sudah punya akun? ',
//                 style: TextStyle(color: Colors.grey.shade700),
//               ),
//               TextButton(
//                 onPressed: () => Navigator.pop(context),
//                 style: TextButton.styleFrom(
//                   foregroundColor: Colors.orange.shade600,
//                   padding: EdgeInsets.zero,
//                   minimumSize: const Size(0, 0),
//                   tapTargetSize: MaterialTapTargetSize.shrinkWrap,
//                 ),
//                 child: const Text(
//                   'Login di sini',
//                   style: TextStyle(fontWeight: FontWeight.bold),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }
