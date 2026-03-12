import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AgentGuard {
  AgentGuard({
    required this.context,
    required this.agentBaseUrlProvider,
    this.timeout = const Duration(seconds: 2),
  });

  final BuildContext context;
  final String Function() agentBaseUrlProvider;
  final Duration timeout;

  bool get _canUseLocalAgent =>
      !kIsWeb; // web gak bisa hit 127.0.0.1 user (mixed content/CORS)
  String get _base => agentBaseUrlProvider().trim();

  Future<bool> ensureAgentRunning({
    required String featureName,
    bool showDialogs = true,
  }) async {
    if (!_canUseLocalAgent) {
      if (showDialogs) {
        await _showInfoDialog(
          title: 'Tidak Didukung di Web',
          message:
              'Fitur $featureName butuh Agent lokal.\n'
              'Kamu sedang membuka via Web, jadi tidak bisa akses Agent 127.0.0.1.\n\n'
              'Solusi: pakai aplikasi desktop/windows atau jalankan agent + akses via app.',
        );
      }
      return false;
    }

    _showLoading('Mengecek Agent...');

    final ok = await _pingAgent();

    _closeDialogIfAny();

    if (ok) return true;

    if (showDialogs) {
      await _showAgentRequiredDialog(featureName: featureName);
    }
    return false;
  }

  Future<bool> _pingAgent() async {
    try {
      final uri = Uri.parse('$_base/health');
      final res = await http.get(uri).timeout(timeout);

      if (res.statusCode == 200) {
        // optional parse
        try {
          final data = jsonDecode(res.body);
          if (data is Map && data['ok'] == true) return true;
        } catch (_) {}
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void _showLoading(String text) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ],
          ),
        ),
      ),
    );
  }

  void _closeDialogIfAny() {
    if (Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _showInfoDialog({
    required String title,
    required String message,
  }) async {
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAgentRequiredDialog({required String featureName}) async {
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Agent Belum Aktif'),
        content: Text(
          'Untuk menggunakan $featureName,\n'
          'silakan jalankan Agent terlebih dahulu.\n\n'
          'Jika sudah jalan, coba masuk lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          // kalau kamu punya tombol download agent, taruh di sini:
          // ElevatedButton(onPressed: _openDownloadLink, child: Text('Download Agent')),
        ],
      ),
    );
  }
}
