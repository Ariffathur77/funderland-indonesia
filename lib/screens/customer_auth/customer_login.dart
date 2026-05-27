// lib/screens/customer_auth/customer_login.dart

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_register.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_reset_password_simple.dart';
import 'package:funderland_indonesia/screens/customer_dashboard.dart';
import 'package:funderland_indonesia/screens/landing_page.dart';
import 'package:funderland_indonesia/widgets/loading_overlay.dart';

class CustomerLoginPage extends StatefulWidget {
  final EventManagement? redirectEvent;
  final int? pendingEventId;
  final int? redirectEventId;

  const CustomerLoginPage({
    super.key,
    this.redirectEvent,
    this.pendingEventId,
    this.redirectEventId,
  });

  @override
  State<CustomerLoginPage> createState() => _CustomerLoginPageState();
}

class _CustomerLoginPageState extends State<CustomerLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  final FocusNode _identifierFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _navigated = false;
  DateTime? _lastPressedAt;

  Color get _primary => Colors.blue.shade600;
  Color get _primaryDark => Colors.blue.shade700;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CustomerAuthBloc>().add(CustomerAuthAppStarted());
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _identifierFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Satu-satunya method navigasi setelah login berhasil.
  /// Prioritas: redirectEventId → BookingPage, selainnya → CustomerDashboard.
  void _onLoginSuccess() {
    if (!mounted || _navigated) return;
    _navigated = true;

    // ✅ Selalu ke CustomerDashboard, bawa pendingEventId kalau ada
    // PenjualanTiketContent akan auto-fetch & buka dialog booking
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerDashboard(
          initialTab: 0,
          initialEvent: widget.redirectEvent,
          pendingEventId: widget.redirectEventId ?? widget.pendingEventId,
        ),
      ),
    );
  }

  void _submitLogin() {
    FocusScope.of(context).unfocus();
    if (_formKey.currentState?.validate() ?? false) {
      context.read<CustomerAuthBloc>().add(
        CustomerAuthLoginRequested(
          identifier: _identifierController.text.trim(),
          password: _passwordController.text,
        ),
      );
    }
  }

  Future<bool> _handleBack() async {
    final now = DateTime.now();
    if (_lastPressedAt == null ||
        now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
      _lastPressedAt = now;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tekan sekali lagi untuk keluar'),
          duration: Duration(seconds: 2),
        ),
      );
      return false;
    }
    return true;
  }

  InputDecoration _inputDecoration({
    required String labelText,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: Icon(prefixIcon, color: _primary),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _primary, width: 2),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 900;
    final isTablet = size.width > 600 && size.width <= 900;
    final double sidePadding = isDesktop ? 48.0 : (isTablet ? 40.0 : 24.0);

    return WillPopScope(
      onWillPop: _handleBack,
      child: BlocConsumer<CustomerAuthBloc, CustomerAuthState>(
        listenWhen: (prev, curr) =>
            curr is CustomerAuthFailure || curr is CustomerAuthAuthenticated,
        listener: (context, state) {
          if (state is CustomerAuthFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                elevation: 0,
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.transparent,
                content: AwesomeSnackbarContent(
                  title: 'Login Gagal!',
                  message: state.error,
                  contentType: ContentType.failure,
                ),
              ),
            );
          }

          if (state is CustomerAuthAuthenticated) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                elevation: 0,
                behavior: SnackBarBehavior.floating,
                backgroundColor: Colors.transparent,
                content: AwesomeSnackbarContent(
                  title: 'Login Berhasil!',
                  message: 'Selamat datang kembali!',
                  contentType: ContentType.success,
                ),
              ),
            );
            _onLoginSuccess(); // ✅ satu titik navigasi
          }
        },
        builder: (context, state) {
          final bool overlayLoading = state is CustomerAuthChecking;
          final String overlayMessage = state is CustomerAuthChecking
              ? state.message
              : 'Memuat...';

          return LoadingOverlay(
            isLoading: overlayLoading,
            message: overlayMessage,
            child: Scaffold(
              body: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.blue.shade50,
                      Colors.white,
                      Colors.blue.shade50,
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      // AppBar pill
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: sidePadding,
                          vertical: 16.0,
                        ),
                        child: Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                icon: Icon(
                                  Icons.arrow_back_rounded,
                                  color: _primary,
                                ),
                                onPressed: () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const LandingPage(),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            const Text(
                              'Kembali',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),

                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: sidePadding,
                                vertical: 24.0,
                              ),
                              child: isDesktop
                                  ? _buildDesktopLayout()
                                  : _buildMobileLayout(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: Card(
        color: Colors.blue.shade50.withOpacity(0.85),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: Colors.blue.shade100.withOpacity(0.9),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: Gambar.logo,
                      height: 80,
                      placeholder: (_, __) => const CircularProgressIndicator(),
                      errorWidget: (_, __, ___) => const Icon(Icons.error),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Funderland Indonesia',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Portal Customer - Wujudkan impian Anda bersama kami',
                      style: TextStyle(fontSize: 16, color: Colors.black),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(48),
                child: _buildLoginForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 450),
      child: Card(
        color: Colors.blue.shade50.withOpacity(0.90),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: Colors.blue.shade100.withOpacity(0.9),
            width: 1,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(
            children: [
              CachedNetworkImage(
                imageUrl: Gambar.logo,
                height: 80,
                placeholder: (_, __) => const CircularProgressIndicator(),
                errorWidget: (_, __, ___) => const Icon(Icons.error),
              ),
              const SizedBox(height: 24),
              _buildLoginForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return BlocBuilder<CustomerAuthBloc, CustomerAuthState>(
      builder: (context, state) {
        final isLoading = state is CustomerAuthLoading;

        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: isLoading ? Colors.blue.shade600 : Colors.black87,
                ),
                child: Text(
                  isLoading ? 'Sedang masuk...' : 'Selamat Datang!',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: TextStyle(
                  fontSize: 15,
                  color: isLoading
                      ? Colors.blue.shade400
                      : Colors.grey.shade600,
                ),
                child: Text(
                  isLoading
                      ? 'Mohon tunggu sebentar...'
                      : 'Silakan masuk untuk melanjutkan',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 32),

              AnimatedScale(
                scale: isLoading ? 0.98 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: TextFormField(
                  controller: _identifierController,
                  focusNode: _identifierFocus,
                  textInputAction: TextInputAction.next,
                  enabled: !isLoading,
                  decoration: _inputDecoration(
                    labelText: 'Email / Nomor Telepon',
                    hintText: 'Masukkan email atau nomor telepon',
                    prefixIcon: Icons.person_rounded,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Email atau nomor telepon wajib diisi';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) =>
                      FocusScope.of(context).requestFocus(_passwordFocus),
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
              const SizedBox(height: 20),

              AnimatedScale(
                scale: isLoading ? 0.98 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: TextFormField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  enabled: !isLoading,
                  decoration: _inputDecoration(
                    labelText: 'Password',
                    hintText: 'Masukkan password Anda',
                    prefixIcon: Icons.lock_rounded,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        color: Colors.grey.shade600,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) =>
                      (v?.isEmpty ?? true) ? 'Password wajib diisi' : null,
                  onFieldSubmitted: (_) => _submitLogin(),
                ),
              ),

              const SizedBox(height: 12),

              Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: isLoading
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const CustomerResetPasswordSimplePage(),
                          ),
                        ),
                  style: TextButton.styleFrom(foregroundColor: _primary),
                  child: const Text('Lupa Password?'),
                ),
              ),
              const SizedBox(height: 12),

              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isLoading
                        ? [Colors.grey.shade400, Colors.grey.shade500]
                        : [Colors.blue.shade400, Colors.blue.shade600],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: isLoading
                          ? Colors.grey.shade300.withOpacity(0.45)
                          : Colors.blue.shade300.withOpacity(0.45),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: isLoading ? null : _submitLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Text(
                          'Masuk',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 24),

              AnimatedOpacity(
                opacity: isLoading ? 0.5 : 1.0,
                duration: const Duration(milliseconds: 300),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'atau',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              AnimatedOpacity(
                opacity: isLoading ? 0.5 : 1.0,
                duration: const Duration(milliseconds: 300),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    Text(
                      'Belum punya akun? ',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    TextButton(
                      onPressed: isLoading
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CustomerRegisterPage(
                                  // ✅ teruskan redirectEventId ke register juga
                                  redirectEventId: widget.redirectEventId,
                                ),
                              ),
                            ),
                      style: TextButton.styleFrom(
                        foregroundColor: _primaryDark,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 0),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Daftar sekarang',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
