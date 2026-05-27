import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_bloc.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_event.dart';
import 'package:funderland_indonesia/bloc/customer_auth/customer_auth_state.dart';
import 'package:funderland_indonesia/screens/customer_auth/customer_login.dart';

class CustomerResetPasswordSimplePage extends StatefulWidget {
  const CustomerResetPasswordSimplePage({super.key});

  @override
  State<CustomerResetPasswordSimplePage> createState() =>
      _CustomerResetPasswordSimplePageState();
}

class _CustomerResetPasswordSimplePageState
    extends State<CustomerResetPasswordSimplePage> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _usePhone = false; // false = pakai email, true = pakai phone

  bool _redirecting = false;
  bool _otpSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmController.dispose();
    super.dispose();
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

  void _requestOTP() {
    if (_redirecting) return;

    FocusManager.instance.primaryFocus?.unfocus();

    if (_usePhone) {
      final phone = _phoneController.text.trim();
      if (phone.isEmpty) {
        _showSnack(
          title: 'Gagal!',
          message: 'Nomor telepon wajib diisi',
          type: ContentType.failure,
        );
        return;
      }
      context.read<CustomerAuthBloc>().add(
        CustomerAuthResetPasswordRequestOTP(phone: phone),
      );
    } else {
      final email = _emailController.text.trim();
      if (email.isEmpty) {
        _showSnack(
          title: 'Gagal!',
          message: 'Email wajib diisi',
          type: ContentType.failure,
        );
        return;
      }
      final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
      if (!emailRegex.hasMatch(email)) {
        _showSnack(
          title: 'Gagal!',
          message: 'Format email tidak valid',
          type: ContentType.failure,
        );
        return;
      }
      context.read<CustomerAuthBloc>().add(
        CustomerAuthResetPasswordRequestOTP(email: email),
      );
    }
  }

  void _verifyAndReset() {
    if (_redirecting) return;

    FocusManager.instance.primaryFocus?.unfocus();

    if (_formKey.currentState?.validate() != true) return;

    if (_newPasswordController.text != _confirmController.text) {
      _showSnack(
        title: 'Gagal!',
        message: 'Konfirmasi password tidak cocok',
        type: ContentType.failure,
      );
      return;
    }

    context.read<CustomerAuthBloc>().add(
      CustomerAuthResetPasswordVerifyOTP(
        email: _usePhone ? null : _emailController.text.trim(),
        phone: _usePhone ? _phoneController.text.trim() : null,
        otp: _otpController.text.trim(),
        newPassword: _newPasswordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 900;
    final sidePadding = isDesktop ? 48.0 : 24.0;

    return Scaffold(
      body: BlocConsumer<CustomerAuthBloc, CustomerAuthState>(
        listener: (context, state) async {
          if (state is CustomerAuthResetPasswordFailure) {
            if (_redirecting) setState(() => _redirecting = false);

            _showSnack(
              title: 'Gagal!',
              message: state.error,
              type: ContentType.failure,
            );
          }

          if (state is CustomerAuthResetPasswordSuccess) {
            if (!_otpSent) {
              // OTP sent successfully
              setState(() {
                _otpSent = true;
                _redirecting = false;
              });
              _showSnack(
                title: 'OTP Terkirim!',
                message: _usePhone
                    ? 'Kode OTP telah dikirim ke nomor telepon Anda.'
                    : 'Kode OTP telah dikirim ke email Anda.',
                type: ContentType.success,
              );
            } else {
              // Password reset successfully
              _showSnack(
                title: 'Berhasil!',
                message: 'Password berhasil diubah. Silakan login.',
                type: ContentType.success,
              );

              if (!_redirecting) setState(() => _redirecting = true);

              await Future.delayed(const Duration(milliseconds: 400));
              if (!mounted) return;

              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const CustomerLoginPage()),
                (route) => false,
              );
            }
          }

          if (state is CustomerAuthLoading) {
            if (!_otpSent) {
              // Show sending OTP overlay
            } else {
              // Show verifying OTP overlay
            }
          }
        },
        builder: (context, state) {
          final showOverlay = state is CustomerAuthLoading || _redirecting;
          final isVerifying = _otpSent;

          return Stack(
            children: [
              Container(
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
                  child: Center(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: sidePadding,
                          vertical: 24,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Card(
                            elevation: 8,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 30,
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(
                                                  0.05,
                                                ),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: IconButton(
                                            icon: Icon(
                                              Icons.arrow_back_rounded,
                                              color: Colors.blue.shade600,
                                            ),
                                            onPressed: () =>
                                                Navigator.of(context).pop(),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Text(
                                          isVerifying
                                              ? 'Verifikasi OTP'
                                              : 'Lupa Password',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),
                                    Text(
                                      isVerifying
                                          ? 'Masukkan kode OTP dan password baru'
                                          : 'Reset Password',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      isVerifying
                                          ? _usePhone
                                              ? 'Kode OTP telah dikirim ke nomor telepon Anda'
                                              : 'Kode OTP telah dikirim ke email Anda'
                                          : _usePhone
                                              ? 'Masukkan nomor telepon untuk mengirim kode OTP'
                                              : 'Masukkan email untuk mengirim kode OTP',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(height: 26),

                                    // Toggle between Email and Phone
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          'Gunakan:',
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        ChoiceChip(
                                          label: const Text('Email'),
                                          selected: !_usePhone,
                                          onSelected: (_) => setState(() {
                                            _usePhone = false;
                                          }),
                                          selectedColor: Colors.blue.shade100,
                                        ),
                                        const SizedBox(width: 8),
                                        ChoiceChip(
                                          label: const Text('No. Telepon'),
                                          selected: _usePhone,
                                          onSelected: (_) => setState(() {
                                            _usePhone = true;
                                          }),
                                          selectedColor: Colors.blue.shade100,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),

                                    // Email or Phone field based on selection
                                    if (!_usePhone)
                                      TextFormField(
                                        controller: _emailController,
                                        enabled: !isVerifying,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText: 'Email',
                                          hintText: 'Masukkan email',
                                          prefixIcon: Icon(
                                            Icons.email_rounded,
                                            color: Colors.blue.shade600,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: isVerifying
                                              ? Colors.grey.shade100
                                              : Colors.grey.shade50,
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Email wajib diisi';
                                          }
                                          final emailRegex = RegExp(
                                            r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                          );
                                          if (!emailRegex.hasMatch(v)) {
                                            return 'Format email tidak valid';
                                          }
                                          return null;
                                        },
                                      )
                                    else
                                      TextFormField(
                                        controller: _phoneController,
                                        enabled: !isVerifying,
                                        textInputAction: TextInputAction.next,
                                        keyboardType: TextInputType.phone,
                                        decoration: InputDecoration(
                                          labelText: 'Nomor Telepon',
                                          hintText: 'Masukkan nomor telepon',
                                          prefixIcon: Icon(
                                            Icons.phone_rounded,
                                            color: Colors.blue.shade600,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: isVerifying
                                              ? Colors.grey.shade100
                                              : Colors.grey.shade50,
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Nomor telepon wajib diisi';
                                          }
                                          return null;
                                        },
                                      ),

                                    const SizedBox(height: 16),

                                    if (isVerifying)
                                      // OTP
                                      TextFormField(
                                        controller: _otpController,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText: 'Kode OTP',
                                          hintText: 'Masukkan 6 digit kode OTP',
                                          prefixIcon: Icon(
                                            Icons.security_rounded,
                                            color: Colors.blue.shade600,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: Colors.grey.shade50,
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Kode OTP wajib diisi';
                                          }
                                          if (v.length != 6) {
                                            return 'Kode OTP harus 6 digit';
                                          }
                                          return null;
                                        },
                                      ),

                                    if (isVerifying) const SizedBox(height: 16),

                                    if (isVerifying)
                                      // New password
                                      TextFormField(
                                        controller: _newPasswordController,
                                        obscureText: _obscureNew,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText: 'Password Baru',
                                          hintText: 'Minimal 6 karakter',
                                          prefixIcon: Icon(
                                            Icons.lock_reset_rounded,
                                            color: Colors.blue.shade600,
                                          ),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscureNew
                                                  ? Icons.visibility_off_rounded
                                                  : Icons.visibility_rounded,
                                              color: Colors.grey.shade600,
                                            ),
                                            onPressed: () => setState(() {
                                              _obscureNew = !_obscureNew;
                                            }),
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: Colors.grey.shade50,
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Password baru wajib diisi';
                                          }
                                          if (v.length < 6) {
                                            return 'Password minimal 6 karakter';
                                          }
                                          return null;
                                        },
                                      ),

                                    if (isVerifying) const SizedBox(height: 16),

                                    if (isVerifying)
                                      // Confirm
                                      TextFormField(
                                        controller: _confirmController,
                                        obscureText: _obscureConfirm,
                                        textInputAction: TextInputAction.done,
                                        onFieldSubmitted: (_) =>
                                            _verifyAndReset(),
                                        decoration: InputDecoration(
                                          labelText: 'Konfirmasi Password Baru',
                                          hintText: 'Ulangi password baru',
                                          prefixIcon: Icon(
                                            Icons.verified_rounded,
                                            color: Colors.blue.shade600,
                                          ),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscureConfirm
                                                  ? Icons.visibility_off_rounded
                                                  : Icons.visibility_rounded,
                                              color: Colors.grey.shade600,
                                            ),
                                            onPressed: () => setState(() {
                                              _obscureConfirm =
                                                  !_obscureConfirm;
                                            }),
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: Colors.grey.shade50,
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Konfirmasi wajib diisi';
                                          }
                                          if (v !=
                                              _newPasswordController.text) {
                                            return 'Konfirmasi password tidak cocok';
                                          }
                                          return null;
                                        },
                                      ),

                                    const SizedBox(height: 22),

                                    // Button
                                    SizedBox(
                                      height: 54,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.blue.shade400,
                                              Colors.blue.shade600,
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.blue.shade300
                                                  .withOpacity(0.5),
                                              blurRadius: 8,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: ElevatedButton(
                                          onPressed: showOverlay
                                              ? null
                                              : (isVerifying
                                                    ? _verifyAndReset
                                                    : _requestOTP),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.transparent,
                                            shadowColor: Colors.transparent,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: Text(
                                            isVerifying
                                                ? 'Verifikasi & Reset'
                                                : 'Kirim Kode OTP',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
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
                    ),
                  ),
                ),
              ),

              // overlay
              if (showOverlay)
                Positioned.fill(
                  child: AbsorbPointer(
                    absorbing: true,
                    child: Container(
                      color: Colors.black.withOpacity(0.35),
                      child: Center(
                        child: Container(
                          width: 320,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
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
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Expanded(
                                child: Text(
                                  isVerifying
                                      ? 'Memverifikasi OTP...'
                                      : 'Mengirim kode OTP...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.center,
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
    );
  }
}
