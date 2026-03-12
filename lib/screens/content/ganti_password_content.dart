// lib/screens/content/pengaturan/ganti_password_content.dart
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';
import 'package:google_fonts/google_fonts.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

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

  // ✅ Focus nodes untuk enter navigation
  final _currentFocus = FocusNode();
  final _newFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _isCurrentPasswordVisible = false;
  bool _isNewPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  bool _redirecting = false;

  @override
  void initState() {
    super.initState();
    _newPasswordController.addListener(() {
      if (mounted) setState(() {}); // refresh strength indicator
    });
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();

    // ✅ dispose focus nodes
    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();

    super.dispose();
  }

  void _changePassword() {
    if (_redirecting) return;

    // close keyboard biar enak di web/mobile
    FocusManager.instance.primaryFocus?.unfocus();

    if (_formKey.currentState?.validate() == true) {
      context.read<AuthBloc>().add(
        AuthChangePasswordRequested(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        ),
      );
    }
  }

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

  int _passwordScore(String value) {
    // score: 0..4
    if (value.isEmpty) return 0;
    int score = 0;
    if (value.length >= 6) score++;
    if (value.length >= 10) score++;
    if (RegExp(r'[A-Z]').hasMatch(value)) score++;
    if (RegExp(r'[0-9]').hasMatch(value) ||
        RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      score++;
    }
    return score.clamp(0, 4);
  }

  String _passwordLabel(int score) {
    switch (score) {
      case 0:
      case 1:
        return 'Lemah';
      case 2:
        return 'Cukup';
      case 3:
        return 'Bagus';
      case 4:
        return 'Kuat';
      default:
        return '—';
    }
  }

  Color _passwordColor(int score) {
    switch (score) {
      case 0:
      case 1:
        return Colors.red.shade400;
      case 2:
        return Colors.orange.shade600;
      case 3:
        return Colors.blue.shade600;
      case 4:
        return Colors.green.shade600;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile =
        ResponsiveHelper.isMobile(context) ||
        ResponsiveHelper.isMobileSmall(context);
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    final useSplitLayout = isTablet || isDesktop;

    // padding page: pakai token sizes
    final padding = EdgeInsets.symmetric(
      horizontal: sizes.hPadding,
      vertical: isMobileSmall ? 14 : (isMobile ? 16 : 22),
    );

    final maxWidth = isDesktop ? 1100.0 : (isTablet ? 900.0 : 720.0);

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) async {
        if (state is AuthPasswordChangeFailure) {
          if (_redirecting) setState(() => _redirecting = false);

          _showStatusSnackbar(
            title: 'Gagal!',
            message: state.error,
            contentType: ContentType.failure,
          );
        }

        if (state is AuthPasswordChangeSuccess) {
          _currentPasswordController.clear();
          _newPasswordController.clear();
          _confirmPasswordController.clear();
          _formKey.currentState?.reset();

          _showStatusSnackbar(
            title: 'Berhasil!',
            message: 'Password berhasil diubah. Silakan login ulang.',
            contentType: ContentType.success,
          );

          if (!_redirecting) setState(() => _redirecting = true);

          await Future.delayed(const Duration(milliseconds: 500));
          if (!mounted) return;

          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginPage()),
            (route) => false,
          );
        }
      },
      child: Stack(
        children: [
          // background
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.orange.shade50,
                  Colors.white,
                  Colors.orange.shade50,
                ],
              ),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: padding,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: useSplitLayout
                        ? _buildSplitShell(sizes: sizes, isDesktop: isDesktop)
                        : _buildCardShell(sizes: sizes),
                  ),
                ),
              ),
            ),
          ),

          // overlay loading
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final showOverlay = state is AuthLoading || _redirecting;
              if (!showOverlay) return const SizedBox.shrink();

              return Positioned.fill(
                child: AbsorbPointer(
                  absorbing: true,
                  child: Container(
                    color: Colors.black.withOpacity(0.30),
                    child: Center(
                      child: Container(
                        width: isMobileSmall ? 320 : 380,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                _redirecting
                                    ? 'Password berhasil diubah, mengalihkan ke login...'
                                    : 'Memproses perubahan password...',
                                style: GoogleFonts.poppins(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // =========================
  // SHELLS
  // =========================

  Widget _buildSplitShell({required AppSizes sizes, required bool isDesktop}) {
    final pad = isDesktop ? 34.0 : 28.0;
    final br = BorderRadius.circular(22);

    return Container(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left branding
              Expanded(
                flex: 5,
                child: Container(
                  padding: EdgeInsets.all(pad),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.orange.shade500,
                        Colors.deepOrange.shade600,
                      ],
                    ),
                  ),
                  child: _buildBrandPanel(isDesktop: isDesktop),
                ),
              ),

              // Right form
              Expanded(
                flex: 6,
                child: Container(
                  color: Colors.white,
                  padding: EdgeInsets.all(pad),
                  child: _buildFormContent(isDesktop: isDesktop),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardShell({required AppSizes sizes}) {
    final br = BorderRadius.circular(20);

    return Container(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: Container(
          color: Colors.white,
          padding: EdgeInsets.all(
            ResponsiveHelper.isMobileSmall(context) ? 16 : 20,
          ),
          child: Column(
            children: [
              _buildMiniHeader(),
              SizedBox(height: sizes.gapMd),
              _buildFormContent(isDesktop: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandPanel({required bool isDesktop}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.18),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.18)),
          ),
          child: const Icon(
            Icons.lock_reset_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Keamanan Akun',
          style: GoogleFonts.poppins(
            fontSize: isDesktop ? 30 : 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Ganti password secara berkala untuk menjaga akun tetap aman.\n'
          'Gunakan kombinasi huruf besar, angka, dan simbol.',
          style: GoogleFonts.poppins(
            fontSize: 14,
            height: 1.5,
            color: Colors.white.withOpacity(0.92),
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.18)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Setelah berhasil, kamu akan diminta login ulang.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.white.withOpacity(0.95),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMiniHeader() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade500, Colors.deepOrange.shade600],
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.lock_reset_rounded, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ganti Password',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Perbarui password untuk keamanan akun.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================
  // FORM
  // =========================

  Widget _buildFormContent({required bool isDesktop}) {
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);

    final newPwd = _newPasswordController.text;
    final score = _passwordScore(newPwd);
    final scoreColor = _passwordColor(score);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ganti Password',
            style: GoogleFonts.poppins(
              fontSize: isDesktop ? 24 : 18,
              fontWeight: FontWeight.w800,
              color: Colors.grey.shade900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Masukkan password lama, lalu password baru yang lebih kuat.',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),

          _PasswordField(
            controller: _currentPasswordController,
            focusNode: _currentFocus,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _newFocus.requestFocus(),
            label: 'Password Saat Ini',
            hint: 'Masukkan password lama',
            icon: Icons.lock_outline_rounded,
            visible: _isCurrentPasswordVisible,
            onToggle: () => setState(() {
              _isCurrentPasswordVisible = !_isCurrentPasswordVisible;
            }),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Password saat ini tidak boleh kosong';
              }
              return null;
            },
          ),
          SizedBox(height: sizes.gapMd),

          _PasswordField(
            controller: _newPasswordController,
            focusNode: _newFocus,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _confirmFocus.requestFocus(),
            label: 'Password Baru',
            hint: 'Minimal 6 karakter',
            icon: Icons.lock_reset_rounded,
            visible: _isNewPasswordVisible,
            onToggle: () => setState(() {
              _isNewPasswordVisible = !_isNewPasswordVisible;
            }),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Password baru tidak boleh kosong';
              }
              if (v.length < 6) return 'Password minimal 6 karakter';
              return null;
            },
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: scoreColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scoreColor.withOpacity(0.25)),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_rounded, size: 18, color: scoreColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kekuatan Password: ${_passwordLabel(score)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: scoreColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (score / 4.0).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: sizes.gapMd),

          _PasswordField(
            controller: _confirmPasswordController,
            focusNode: _confirmFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) =>
                _changePassword(), // ✅ Enter di field terakhir submit
            label: 'Konfirmasi Password Baru',
            hint: 'Ulangi password baru',
            icon: Icons.verified_rounded,
            visible: _isConfirmPasswordVisible,
            onToggle: () => setState(() {
              _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
            }),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Konfirmasi password tidak boleh kosong';
              }
              if (v != _newPasswordController.text) {
                return 'Konfirmasi password tidak cocok';
              }
              return null;
            },
          ),

          SizedBox(height: sizes.gapLg),

          Container(
            padding: EdgeInsets.all(isMobileSmall ? 10 : 12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.shade100),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_rounded,
                  size: 18,
                  color: Colors.orange.shade700,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Setelah password berhasil diubah, kamu akan diarahkan kembali ke halaman login.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.4,
                      color: Colors.orange.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: sizes.gapMd),

          SizedBox(
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade500, Colors.deepOrange.shade600],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withOpacity(0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _changePassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isMobileSmall) ...[
                      const Icon(Icons.check_circle_rounded, size: 18),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        isMobileSmall ? 'Simpan' : 'Simpan Password Baru',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          fontSize: isMobileSmall ? 14 : 14.5,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;

  final String label;
  final String hint;
  final IconData icon;
  final bool visible;
  final VoidCallback onToggle;
  final String? Function(String?)? validator;

  // ✅ Enter behavior
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _PasswordField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.visible,
    required this.onToggle,
    this.validator,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(14);

    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: !visible,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade700,
        ),
        hintStyle: GoogleFonts.poppins(
          fontWeight: FontWeight.w500,
          color: Colors.grey.shade500,
        ),
        prefixIcon: Container(
          margin: const EdgeInsets.only(left: 12, right: 8),
          child: Icon(icon, color: Colors.orange.shade700),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
        suffixIcon: IconButton(
          tooltip: visible ? 'Sembunyikan' : 'Tampilkan',
          onPressed: onToggle,
          icon: Icon(
            visible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            color: Colors.grey.shade700,
          ),
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(borderRadius: borderRadius),
        enabledBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Colors.grey.shade200, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Colors.orange.shade700, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Colors.red.shade300, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Colors.red.shade400, width: 1.8),
        ),
      ),
    );
  }
}
