import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/api/api_client.dart';

class WhatsAppLoginSuperAdminScreen extends StatefulWidget {
  const WhatsAppLoginSuperAdminScreen({super.key});

  @override
  State<WhatsAppLoginSuperAdminScreen> createState() => _State();
}

class _State extends State<WhatsAppLoginSuperAdminScreen> {
  Timer? _timer;

  bool _connected = false;
  Uint8List? _qr;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_busy) return; // jangan overlap request, silent atau tidak

    try {
      if (!silent) setState(() => _busy = true);

      final api = context.read<ApiClient>();
      final st = await api.waAdminStatus();

      if (!mounted) return;

      final connected = (st['connected'] == true);

      setState(() {
        _connected = connected;
        _error = null;
        if (connected) _qr = null;
      });

      if (!connected) {
        final q = await api.waAdminQr();
        if (!mounted) return;

        // backend ngirim dataUrl: "data:image/png;base64,...."
        final dataUrl = (q['dataUrl'] ?? '').toString().trim();
        (q['mime'] ?? '').toString().trim();

        // kalau backend balikin error json
        if (q['status'] != true || dataUrl.isEmpty) {
          setState(() {
            _qr = null;
            _error = (q['message'] ?? q['error'] ?? 'QR belum tersedia')
                .toString();
          });
          return;
        }

        // ambil base64 setelah koma
        final b64 = dataUrl.contains(',') ? dataUrl.split(',').last : dataUrl;

        setState(() {
          _error = null;
          _qr = base64Decode(b64);
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    try {
      setState(() => _busy = true);
      final api = context.read<ApiClient>();
      await api.waAdminLogout();
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("WhatsApp Gateway (Super Admin)")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: ListTile(
                leading: Icon(
                  _connected ? Icons.check_circle : Icons.link_off,
                  color: _connected ? Colors.green : Colors.orange,
                ),
                title: Text(
                  _connected ? "CONNECTED" : "DISCONNECTED",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  _connected
                      ? "WhatsApp sudah terhubung (Linked Devices)"
                      : "Silakan scan QR untuk login",
                ),
                trailing: _connected
                    ? ElevatedButton.icon(
                        onPressed: _busy ? null : _logout,
                        icon: const Icon(Icons.logout),
                        label: const Text("Logout"),
                      )
                    : OutlinedButton.icon(
                        onPressed: _busy ? null : () => _load(),
                        icon: const Icon(Icons.refresh),
                        label: const Text("Refresh"),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            if (!_connected)
              Expanded(
                child: Center(
                  child: _qr == null
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.memory(_qr!, width: 280, height: 280),
                            const SizedBox(height: 10),
                            const Text(
                              "Scan QR via WhatsApp → Linked Devices",
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
