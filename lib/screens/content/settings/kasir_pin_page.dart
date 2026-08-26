import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

class KasirPinPage extends StatefulWidget {
  const KasirPinPage({super.key});

  @override
  State<KasirPinPage> createState() => _KasirPinPageState();
}

class _KasirPinPageState extends State<KasirPinPage> {
  bool _loading = true;
  bool _regenerating = false;
  String? _error;

  String? _pin;
  DateTime? _expiresAt;
  int _secondsRemaining = 0;

  Timer? _ticker;

  bool _isAdminOrSuperAdmin() {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'admin' ||
        roleLower == 'administrator' ||
        roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin' ||
        roleLower == 'finance';
  }

  @override
  void initState() {
    super.initState();
    if (_isAdminOrSuperAdmin()) {
      _loadCurrentPin();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_secondsRemaining > 0) {
          setState(() => _secondsRemaining--);
        } else {
          // Waktu habis, refresh otomatis (backend akan generate PIN baru)
          _loadCurrentPin(silent: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadCurrentPin({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<ApiClient>();
      final res = await api.get(
        '/finance-pin/current',
        useCustomerToken: false,
      );

      dynamic payload = res;
      if (res is Map && res['data'] != null) payload = res['data'];

      if (payload is Map) {
        final pin = payload['pin']?.toString();
        final expiresAtStr = payload['expires_at']?.toString();
        final secondsRemaining = payload['seconds_remaining'];

        setState(() {
          _pin = pin;
          _expiresAt = expiresAtStr != null
              ? DateTime.tryParse(expiresAtStr)
              : null;
          _secondsRemaining = secondsRemaining is int
              ? secondsRemaining
              : int.tryParse(secondsRemaining?.toString() ?? '') ?? 0;
          _loading = false;
        });
      } else {
        setState(() {
          _loading = false;
          _error = 'Format respons tidak sesuai';
        });
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Gagal memuat PIN: $e';
      });
    }
  }

  Future<void> _regenerate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.refresh_rounded, color: Colors.orange.shade700),
            const SizedBox(width: 10),
            Text(
              'Buat PIN Baru?',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Text(
          'PIN lama akan langsung tidak berlaku dan diganti PIN baru. '
          'Pastikan kamu langsung memberi tahu PIN baru ke tim kasir.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Buat Baru'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _regenerating = true);
    try {
      final api = context.read<ApiClient>();
      final res = await api.post(
        '/finance-pin/regenerate',
        body: const {},
        useCustomerToken: false,
      );

      dynamic payload = res;
      if (res is Map && res['data'] != null) payload = res['data'];

      if (payload is Map) {
        final pin = payload['pin']?.toString();
        final expiresAtStr = payload['expires_at']?.toString();
        final secondsRemaining = payload['seconds_remaining'];

        setState(() {
          _pin = pin;
          _expiresAt = expiresAtStr != null
              ? DateTime.tryParse(expiresAtStr)
              : null;
          _secondsRemaining = secondsRemaining is int
              ? secondsRemaining
              : int.tryParse(secondsRemaining?.toString() ?? '') ?? 0;
          _regenerating = false;
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PIN baru berhasil dibuat'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() => _regenerating = false);
      }
    } catch (e) {
      setState(() => _regenerating = false);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal membuat PIN baru: $e')));
    }
  }

  void _copyPin() {
    if (_pin == null) return;
    Clipboard.setData(ClipboardData(text: _pin!));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('PIN disalin ke clipboard')));
  }

  String _formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    return '${h}j ${m}m ${s}d';
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdminOrSuperAdmin()) {
      return Scaffold(
        appBar: AppBar(title: const Text('PIN Otorisasi Kasir')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Hanya Admin, SuperAdmin dan Finance yang bisa mengakses halaman ini.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'PIN Otorisasi Kasir',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : () => _loadCurrentPin(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Colors.red.shade400,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => _loadCurrentPin(),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade50, Colors.white],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'PIN Aktif Saat Ini',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: _copyPin,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                (_pin ?? '------').split('').join(' '),
                                style: GoogleFonts.robotoMono(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                Icons.copy_rounded,
                                size: 20,
                                color: Colors.blue.shade400,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ketuk untuk salin',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 16,
                                color: Colors.orange.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Berlaku lagi: ${_formatDuration(_secondsRemaining)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'PIN ini otomatis diperbarui setiap 24 jam. Berikan PIN ini ke tim '
                            'Kasir secara langsung/chat agar mereka bisa mengunduh laporan. '
                            'Kalau PIN bocor atau ingin diganti sebelum waktunya, gunakan tombol di bawah.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _regenerating ? null : _regenerate,
                    icon: _regenerating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _regenerating
                          ? 'Membuat PIN baru...'
                          : 'Buat PIN Baru Sekarang',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
