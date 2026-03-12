import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/assets/gambar.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/screens/auth/register.dart';
import 'package:funderland_indonesia/screens/auth/reset_password_simple.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;

  // overlay / anti double navigate
  bool _redirecting = false;

  DateTime? _lastPressedAt;

  @override
  void initState() {
    super.initState();

    // ✅ kalau page ini kebuka tapi state sudah AuthAuthenticated (auto-login selesai),
    // listener BlocConsumer gak akan kepanggil. Jadi kita redirect manual.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = context.read<AuthBloc>().state;
      if (s is AuthAuthenticated && !_redirecting) {
        _goToHome();
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submitLogin() {
    if (_redirecting) return;

    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(
        AuthLoginRequested(
          username: _usernameController.text.trim(),
          password: _passwordController.text,
        ),
      );
    }
  }

  bool _isTokenNoise(String error) {
    final msg = error.toLowerCase();
    return msg.contains('token tidak ditemukan') ||
        msg.contains('unauthorized') ||
        msg.contains('token expired') ||
        msg.contains('jwt') ||
        msg.contains('401');
  }

  void _showSnack({
    required String title,
    required String message,
    required ContentType type,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: title,
            message: message,
            contentType: type,
          ),
        ),
      );
  }

  void _goToHome() {
    if (!mounted) return;
    if (_redirecting) return;

    setState(() => _redirecting = true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (route) => false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 900;
    final isTablet = size.width > 600 && size.width <= 900;

    final double sidePadding = isDesktop ? 48.0 : (isTablet ? 40.0 : 24.0);

    return WillPopScope(
      onWillPop: () async {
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
      },
      child: Scaffold(
        body: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) async {
            // login gagal
            if (state is AuthFailure) {
              if (_redirecting) setState(() => _redirecting = false);
              if (_isTokenNoise(state.error)) return;

              _showSnack(
                title: 'Login Gagal!',
                message: state.error,
                type: ContentType.failure,
              );
            }

            // login sukses
            if (state is AuthAuthenticated) {
              if (_redirecting) return;

              _showSnack(
                title: 'Login Berhasil!',
                message: 'Menyiapkan dashboard...',
                type: ContentType.success,
              );

              _goToHome();
            }

            // reset overlay
            if (state is AuthUnauthenticated || state is AuthInitial) {
              if (_redirecting) setState(() => _redirecting = false);
            }
          },
          builder: (context, state) {
            final bool isLoading = state is AuthLoading;
            final bool showOverlay =
                isLoading || _redirecting || state is AuthAuthenticated;

            return Stack(
              children: [
                // =========================
                // BACKGROUND
                // =========================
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

                  // =========================
                  // ✅ SAME STRUCTURE AS REGISTER
                  // =========================
                  child: SafeArea(
                    child: Column(
                      children: [
                        // ===== Custom AppBar (PILL)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop
                                ? 48.0
                                : (isTablet ? 40.0 : 24.0),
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
                                      // ignore: deprecated_member_use
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: IconButton(
                                  icon: Icon(
                                    Icons.arrow_back_rounded,
                                    color: Colors.orange.shade600,
                                  ),
                                  onPressed: () {
                                    if (Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Sudah di halaman awal',
                                          ),
                                        ),
                                      );
                                    }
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

                        // ===== Content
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

                // =========================
                // OVERLAY LOADING
                // =========================
                if (showOverlay)
                  Positioned.fill(
                    child: AbsorbPointer(
                      absorbing: true,
                      child: Container(
                        color: Colors.black.withOpacity(0.35),
                        child: Center(
                          child: Container(
                            width: 360,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    (state is AuthAuthenticated || _redirecting)
                                        ? 'Login berhasil, membuka dashboard...'
                                        : 'Memproses login...',
                                    style: const TextStyle(
                                      fontSize: 14,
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
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // =========================
  // DESKTOP LAYOUT
  // =========================
  Widget _buildDesktopLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Row(
          children: [
            // Left side
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: Gambar.logo,
                      height: 80,
                      placeholder: (context, url) =>
                          const CircularProgressIndicator(),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.error),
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
                      'Wujudkan impian Anda bersama kami',
                      style: TextStyle(fontSize: 16, color: Colors.black),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),

            // Right side - Form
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

  // =========================
  // MOBILE LAYOUT
  // =========================
  Widget _buildMobileLayout() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 450),
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
          child: Column(
            children: [
              CachedNetworkImage(
                imageUrl: Gambar.logo,
                height: 80,
                placeholder: (context, url) =>
                    const CircularProgressIndicator(),
                errorWidget: (context, url, error) => const Icon(Icons.error),
              ),
              const SizedBox(height: 24),
              _buildLoginForm(),
            ],
          ),
        ),
      ),
    );
  }

  // =========================
  // LOGIN FORM
  // =========================
  Widget _buildLoginForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Selamat Datang!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Silakan masuk untuk melanjutkan',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 32),

          // Username
          TextFormField(
            controller: _usernameController,
            focusNode: _usernameFocus,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Username',
              hintText: 'Masukkan username Anda',
              prefixIcon: Icon(
                Icons.person_rounded,
                color: Colors.orange.shade600,
              ),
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
                borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
              ),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
            validator: (v) =>
                (v?.isEmpty ?? true) ? 'Username wajib diisi' : null,

            // ✅ ENTER -> pindah ke password
            onFieldSubmitted: (_) {
              FocusScope.of(context).requestFocus(_passwordFocus);
            },
          ),

          const SizedBox(height: 20),

          // Password
          TextFormField(
            controller: _passwordController,
            focusNode: _passwordFocus, // ✅ penting
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done, // ✅ tombol enter jadi DONE
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Masukkan password Anda',
              prefixIcon: Icon(
                Icons.lock_rounded,
                color: Colors.orange.shade600,
              ),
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
                borderSide: BorderSide(color: Colors.orange.shade600, width: 2),
              ),
              filled: true,
              fillColor: Colors.grey.shade50,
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

            // ✅ ENTER -> submit login
            onFieldSubmitted: (_) => _submitLogin(),
          ),

          const SizedBox(height: 12),

          Align(
            alignment: Alignment.topRight,
            child: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ResetPasswordSimplePage(),
                  ),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.orange.shade600,
              ),
              child: const Text('Lupa Password?'),
            ),
          ),
          const SizedBox(height: 12),

          // Login button
          Container(
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade400, Colors.orange.shade600],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.shade300.withOpacity(0.5),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _redirecting ? null : _submitLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Masuk',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
