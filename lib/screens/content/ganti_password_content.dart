// lib/screens/content/pengaturan/ganti_password_content.dart

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

class GantiPasswordContent extends StatefulWidget {
  const GantiPasswordContent({super.key});

  @override
  State<GantiPasswordContent> createState() => _GantiPasswordContentState();
}

class _GantiPasswordContentState extends State<GantiPasswordContent> {
  final _formKey = GlobalKey<FormState>();

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isCurrentPasswordVisible = false;
  bool _isNewPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // --- FUNGSI GANTI PASSWORD YANG SUDAH DIPERBAIKI ---
  void _changePassword() {
    // Cukup panggil validasi dari Form.
    // Jika semua validator di TextFormField mengembalikan null (valid),
    // maka form ini akan bernilai true.
    if (_formKey.currentState!.validate()) {
      // Jika form valid, kirim event ke BLoC.
      context.read<AuthBloc>().add(
        AuthChangePasswordRequested(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        ),
      );
    }
  }

  // Helper untuk menampilkan SnackBar agar tidak duplikasi kode
  void _showStatusSnackbar({
    required String title,
    required String message,
    required ContentType contentType,
  }) {
    if (!mounted) return;
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: contentType,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        print("PASSWORD CHANGE LISTENER: Received state: $state");
        if (state is AuthPasswordChangeSuccess) {
          print("PASSWORD CHANGE SUCCESS: Clearing form fields");
          // Tetap di halaman ini dan bersihkan semua form field
          // Password saat ini juga di-clear karena sekarang sudah berubah
          setState(() {
            _currentPasswordController.clear();
            _newPasswordController.clear();
            _confirmPasswordController.clear();
          });

          // Reset form validation setelah success
          _formKey.currentState?.reset();

          print("PASSWORD CHANGE SUCCESS: Form cleared, showing snackbar");
          _showStatusSnackbar(
            title: 'Berhasil!',
            message: 'Password Anda telah berhasil diubah.',
            contentType: ContentType.success,
          );
        } else if (state is AuthPasswordChangeFailure) {
          // Tampilkan pesan error apa pun yang dikirim dari BLoC
          _showStatusSnackbar(
            title: 'Gagal!',
            message: state.error, // Lebih simpel dan robust
            contentType: ContentType.failure,
          );
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final formContent = _buildForm();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: constraints.maxWidth > 600
                    ? Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: formContent,
                        ),
                      )
                    : formContent,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ganti Password',
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          // Field Password Saat Ini
          _buildPasswordField(
            controller: _currentPasswordController,
            label: 'Password Saat Ini',
            isPasswordVisible: _isCurrentPasswordVisible,
            onToggleVisibility: () {
              setState(
                () => _isCurrentPasswordVisible = !_isCurrentPasswordVisible,
              );
            },
            // Validator sederhana, hanya cek kosong
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password saat ini tidak boleh kosong';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Field Password Baru
          _buildPasswordField(
            controller: _newPasswordController,
            label: 'Password Baru',
            isPasswordVisible: _isNewPasswordVisible,
            onToggleVisibility: () {
              setState(() => _isNewPasswordVisible = !_isNewPasswordVisible);
            },
            // Validator untuk cek kosong dan panjang minimal
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password baru tidak boleh kosong';
              }
              if (value.length < 6) {
                return 'Password minimal 6 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Field Konfirmasi Password Baru
          _buildPasswordField(
            controller: _confirmPasswordController,
            label: 'Konfirmasi Password Baru',
            isPasswordVisible: _isConfirmPasswordVisible,
            onToggleVisibility: () {
              setState(
                () => _isConfirmPasswordVisible = !_isConfirmPasswordVisible,
              );
            },
            // Validator untuk cek kosong dan mencocokkan dengan password baru
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Konfirmasi password tidak boleh kosong';
              }
              if (value != _newPasswordController.text) {
                return 'Konfirmasi password tidak cocok';
              }
              return null;
            },
          ),
          const SizedBox(height: 32),

          // Tombol Aksi
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _changePassword,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                backgroundColor: Colors.orange.shade700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Ganti Password'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool isPasswordVisible,
    required VoidCallback onToggleVisibility,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !isPasswordVisible,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          icon: Icon(
            isPasswordVisible ? Icons.visibility_off : Icons.visibility,
          ),
          onPressed: onToggleVisibility,
        ),
      ),
      validator: validator,
      // Validasi saat user selesai mengetik untuk feedback lebih cepat
      autovalidateMode: AutovalidateMode.onUserInteraction,
    );
  }
}
