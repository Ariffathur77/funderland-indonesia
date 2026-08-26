import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/print/print_bloc.dart';
import 'package:funderland_indonesia/bloc/print/print_event.dart';
import 'package:funderland_indonesia/bloc/print/print_state.dart';

class PrintNodeSection extends StatefulWidget {
  const PrintNodeSection({super.key});

  @override
  State<PrintNodeSection> createState() => _PrintNodeSectionState();
}

class _PrintNodeSectionState extends State<PrintNodeSection> {
  Timer? _refreshTimer;
  Map<String, dynamic>? _agentInfo;
  bool _loadingAgent = false;
  String? _agentError;
  String? _selectedPrinter;
  bool _driverInstalled = false;
  bool _printing = false;
  bool _pollRunning = false;
  DateTime? _lastPrintTime;
  bool _popupShown = false;

  // --- Config ---
  static const String _printApiBase = 'https://funderlandindonesia.com';
  static const String _localAgentBase = 'http://127.0.0.1:8080';
  // static const String _defaultApiKey =
  // 'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0';
  static const String _agentDownloadUrl =
      'https://drive.google.com/file/d/1DyKY6bh3xOqrkPLRFm7aa4qWIEm6PKJC/view?usp=sharing';

  @override
  void initState() {
    super.initState();
    _fetchAgentInfo();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  // Ambil Bearer token dari AuthBloc atau SharedPreferences
  String? _getBearerToken() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        return authState.token;
      }
    } catch (_) {}
    return null;
  }

  // =============================================================
  // Flow:
  //   Step 1 → GET 127.0.0.1:8080/api/instance → dapat instance_id
  //   Step 2 → GET /api/v1/printbridge/agents/my-device
  //             dengan header Authorization: Bearer {token}
  //                         + X-Instance-Id: {instance_id}
  // =============================================================
  Future<void> _fetchAgentInfo() async {
    setState(() {
      _loadingAgent = true;
      _agentError = null;
    });

    try {
      // Step 1: Ambil instance_id dari local agent
      String? instanceId;
      try {
        final instanceRes = await http
            .get(Uri.parse('$_localAgentBase/api/instance'))
            .timeout(const Duration(seconds: 5));

        if (instanceRes.statusCode == 200) {
          final data = jsonDecode(instanceRes.body) as Map<String, dynamic>;
          instanceId = data['instance_id'] as String?;
        }
      } catch (_) {
        // Local agent tidak running → belum install
      }

      if (instanceId == null || instanceId.isEmpty) {
        setState(() {
          _loadingAgent = false;
          _agentInfo = null;
          _driverInstalled = false;
          _agentError = null;
        });
        if (mounted && !_popupShown) {
          _popupShown = true;
          _showDownloadAgentDialog();
        }
        return;
      }

      // Step 2: Fetch agent info dengan instance_id + Bearer token
      // final apiKey = await _getApiKey();
      final token = _getBearerToken();
      final headers = <String, String>{
        'Accept': 'application/json',
        'X-Instance-Id': instanceId,
        // 'X-API-Key': apiKey,
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final agentRes = await http
          .get(
            Uri.parse('$_printApiBase/api/v1/printbridge/agents/my-device'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      if (agentRes.statusCode == 401 || agentRes.statusCode == 403) {
        // API key tidak valid - beri instruksi untuk update
        debugPrint(
          '[PRINT] API key tidak valid. Status: ${agentRes.statusCode}',
        );
        setState(() {
          _loadingAgent = false;
          _agentInfo = null;
          _driverInstalled = false;
          _agentError =
              'API key PrintBridge expired. Hubungi tim IT untuk API key baru.';
        });
        if (mounted && !_popupShown) {
          _popupShown = true;
        }
        return;
      }

      if (agentRes.statusCode == 200) {
        final body = jsonDecode(agentRes.body) as Map<String, dynamic>;
        final ok = body['ok'] as bool? ?? false;

        if (!ok) {
          final message =
              body['message'] as String? ??
              'Agent tidak terdeteksi. Pastikan PrintBridgeAgent sudah terinstall dan online.';
          setState(() {
            _loadingAgent = false;
            _agentInfo = null;
            _driverInstalled = false;
            _agentError = null;
          });
          if (mounted && !_popupShown) {
            _popupShown = true;
            _showDownloadAgentDialog(message: message);
          }
          return;
        }

        final agent = body['agent'] as Map<String, dynamic>;
        final rawPrinters = agent['printers'] as List? ?? [];

        // Filter printer thermal yang ready
        final validPrinters = rawPrinters.where((p) {
          if (p is Map) {
            return p['connected'] == true &&
                p['ready'] == true &&
                p['has_good_status'] == true &&
                p['is_thermal'] == true; // hanya thermal printer
          }
          return false;
        }).toList();

        // Semua nama printer (untuk fallback)
        final allPrinterNames = rawPrinters
            .whereType<Map>()
            .map((p) => (p['name'] ?? '').toString())
            .where((n) => n.isNotEmpty)
            .toList();

        // Nama printer thermal yang siap
        final printerNames = validPrinters
            .map((p) => (p as Map)['name']?.toString() ?? '')
            .where((n) => n.isNotEmpty)
            .toList();

        final rawDefault = agent['default_printer'] as String?;

        // Prioritas: default yg valid → thermal pertama → semua printer pertama
        final effectiveDefault = printerNames.isNotEmpty
            ? (printerNames.contains(rawDefault)
                  ? rawDefault
                  : printerNames.first)
            : (allPrinterNames.isNotEmpty ? allPrinterNames.first : null);

        final isOnline =
            agent['online'] == true ||
            (agent['status'] as String?)?.toLowerCase() == 'online';

        setState(() {
          _agentInfo = {
            'name': agent['name'] ?? 'Unknown',
            'online': isOnline,
            'platform': agent['platform'],
            'ip_address': agent['ip_address'],
            'printers': printerNames, // hanya thermal ready
            'printers_raw': rawPrinters, // semua (untuk debug)
            'all_printers': allPrinterNames, // semua nama
            'default_printer': effectiveDefault,
            'detected_by': body['detected_by'],
          };
          _loadingAgent = false;
          _driverInstalled = rawPrinters.isNotEmpty;
        });
      } else if (agentRes.statusCode == 404) {
        setState(() {
          _loadingAgent = false;
          _agentInfo = null;
          _driverInstalled = false;
        });
        if (mounted && !_popupShown) {
          _popupShown = true;
          _showDownloadAgentDialog();
        }
      } else {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Server error: ${agentRes.statusCode}';
          _driverInstalled = false;
        });
      }
    } catch (e) {
      setState(() {
        _loadingAgent = false;
        _agentError = 'Error: $e';
        _driverInstalled = false;
      });
    }
  }

  void _showDownloadAgentDialog({String? message}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.download_for_offline, color: Colors.orange, size: 28),
            SizedBox(width: 8),
            Text('Install PrintBridgeAgent'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message ?? 'Agent printer belum terdeteksi di komputer ini.',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            const Text(
              'Silakan download dan install PrintBridgeAgent terlebih dahulu.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              'Setelah install, halaman ini akan otomatis memperbarui.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final url = Uri.parse(_agentDownloadUrl);
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            icon: const Icon(Icons.open_in_new),
            label: const Text('Download'),
          ),
        ],
      ),
    );
  }

  Future<void> _testPrint() async {
    // Guard: tolak jika sudah printing atau baru saja print
    if (_printing) return;
    final now = DateTime.now();
    if (_lastPrintTime != null &&
        now.difference(_lastPrintTime!) < const Duration(seconds: 5)) {
      return;
    }
    _lastPrintTime = now;

    if (_agentInfo == null) return;
    final agentName = _agentInfo!['name'] as String?;
    if (agentName == null || agentName.isEmpty) return;

    final defaultPrinter = _agentInfo!['default_printer'] as String?;
    final printerName = _selectedPrinter ?? defaultPrinter ?? '';
    if (printerName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ Tidak ada printer yang dipilih'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _printing = true);

    try {
      final token = _getBearerToken();
      final headers = <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .post(
            Uri.parse('$_printApiBase/api/v1/printbridge/print/multi'),
            headers: headers,
            body: jsonEncode({
              'agent_name': agentName,
              'printer': printerName,
              'paper': 'qr_5x5cm_centered',
              'copies': 1,
              'event_name': 'TEST PRINT',
              'booking_date': DateTime.now().toIso8601String().substring(0, 10),
              'items': [
                {
                  'qr_code': '(TEST-QR-001)',
                  'ticket_type': 'U',
                  'ticket_number': '1/1',
                },
              ],
              'options': {
                'page_break_between_items': false,
                'continuous_print': false,
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final result = jsonDecode(response.body);
        final jobId = result['job_id'] as String?;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Job dikirim! ID: ${jobId ?? "-"}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final body = jsonDecode(response.body);
        final errorMsg = body['error'] ?? 'Status ${response.statusCode}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Gagal print: $errorMsg'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _pollJobStatus(String jobId) async {
    if (_pollRunning) return;
    _pollRunning = true;

    try {
      for (int i = 0; i < 8; i++) {
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;

        try {
          final token = _getBearerToken();
          final headers = <String, String>{'Accept': 'application/json'};
          if (token != null && token.isNotEmpty) {
            headers['Authorization'] = 'Bearer $token';
          }

          final response = await http
              .get(
                Uri.parse('$_printApiBase/api/v1/printbridge/jobs/$jobId'),
                headers: headers,
              )
              .timeout(const Duration(seconds: 10));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final status = data['status'] as String?;
            final message = data['message'] as String?;

            if (status == 'done') {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('🖨️ Print selesai!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
              return;
            } else if (status == 'failed' || status == 'error') {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('❌ Print gagal: ${message ?? "-"}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
              return;
            }
            // status 'printing' / 'pending' → lanjut polling
          }
        } catch (_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Timeout: status print tidak diketahui'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } finally {
      _pollRunning = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingAgent && _agentInfo == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              const Text(
                'Memeriksa koneksi printer...',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Pastikan PrintBridgeAgent sudah terinstall dan online',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_agentInfo != null) {
      if (!_driverInstalled) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.download_for_offline,
                  color: Colors.orange,
                  size: 48,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Driver Printer Belum Terinstall',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'Klik untuk install PrintBridgeAgent',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () async {
                    final url = Uri.parse(_agentDownloadUrl);
                    if (await canLaunchUrl(url)) {
                      await launchUrl(
                        url,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Install Driver'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _fetchAgentInfo,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        );
      }

      final defaultPrinter = _agentInfo!['default_printer'] as String?;
      final isOnline = _agentInfo!['online'] == true;
      final printers = (_agentInfo!['printers'] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      final allPrinters = (_agentInfo!['all_printers'] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      final displayPrinter =
          _selectedPrinter ?? defaultPrinter ?? 'Belum ada printer';
      final detectedBy = _agentInfo!['detected_by'] as String?;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isOnline ? Icons.computer : Icons.computer_outlined,
                        color: isOnline ? Colors.green : Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _agentInfo!['name'] ?? 'Unknown',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (_loadingAgent)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 20),
                          onPressed: _fetchAgentInfo,
                          tooltip: 'Refresh status',
                        ),
                    ],
                  ),
                  const Divider(height: 16),
                  if (_agentInfo!['platform'] != null)
                    Text(
                      '💻 Platform: ${_agentInfo!['platform']}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  if (_agentInfo!['ip_address'] != null)
                    Text(
                      '🌐 IP: ${_agentInfo!['ip_address']}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  Text(
                    '📊 Status: ${isOnline ? "Online" : "Offline"}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isOnline ? Colors.green : Colors.red,
                    ),
                  ),
                  if (detectedBy != null)
                    Text(
                      '🔍 Detected by: $detectedBy',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  const Divider(height: 16),

                  // Printer aktif
                  Row(
                    children: [
                      Icon(
                        displayPrinter != 'Belum ada printer'
                            ? Icons.print
                            : Icons.print_disabled,
                        color: displayPrinter != 'Belum ada printer'
                            ? Colors.green
                            : Colors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          displayPrinter,
                          style: TextStyle(
                            color: displayPrinter != 'Belum ada printer'
                                ? Colors.black87
                                : Colors.orange,
                            fontWeight: _selectedPrinter != null
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (_selectedPrinter != null)
                        const Chip(
                          label: Text(
                            'Dipilih',
                            style: TextStyle(fontSize: 10, color: Colors.white),
                          ),
                          backgroundColor: Colors.blue,
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        )
                      else if (defaultPrinter != null)
                        const Chip(
                          label: Text(
                            'Default',
                            style: TextStyle(fontSize: 10, color: Colors.white),
                          ),
                          backgroundColor: Colors.green,
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _printing ? null : _testPrint,
                      icon: _printing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print),
                      label: Text(_printing ? 'Mencetak...' : 'Test Print'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),

                  // Debug & Settings
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Debug Printer:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ...(_agentInfo!['printers_raw'] as List).map((p) {
                    if (p is! Map) return const SizedBox();
                    return Text(
                      '${p['name']} | thermal:${p['is_thermal']} | ready:${p['ready']} | connected:${p['connected']} | good:${p['has_good_status']}',
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return BlocBuilder<PrintBloc, PrintState>(
      builder: (context, state) => _buildOriginalUI(state),
    );
  }

  Widget _buildOriginalUI(PrintState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      state.selectedAgentName != null
                          ? Icons.computer
                          : Icons.computer_outlined,
                      color: state.selectedAgentName != null
                          ? Colors.green
                          : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.selectedAgentName ?? 'Mendeteksi PC...',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (state.loadingPrinters)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      IconButton(
                        icon: const Icon(Icons.refresh, size: 20),
                        onPressed: () => context.read<PrintBloc>().add(
                          const LoadPrintersByAgentGrouped(),
                        ),
                        tooltip: 'Refresh status',
                      ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    Icon(
                      state.selectedPrinterKey != null
                          ? Icons.print
                          : Icons.print_disabled,
                      color: state.selectedPrinterKey != null
                          ? Colors.green
                          : Colors.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.selectedPrinterName ?? 'Pilih printer di bawah',
                        style: TextStyle(
                          color: state.selectedPrinterKey != null
                              ? Colors.black87
                              : Colors.orange,
                        ),
                      ),
                    ),
                    if (state.selectedPrinterKey != null)
                      const Chip(
                        label: Text(
                          'Tersedia',
                          style: TextStyle(fontSize: 10, color: Colors.white),
                        ),
                        backgroundColor: Colors.green,
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (state.onlinePrinters.isNotEmpty)
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: Text(
                    'Pilih Printer:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...state.onlinePrinters.map(
                  (printer) => RadioListTile<String>(
                    value: printer.printerKey,
                    groupValue: state.selectedPrinterKey,
                    onChanged: (value) {
                      if (value != null) {
                        context.read<PrintBloc>().add(
                          SelectPrinterEvent(
                            printerKey: printer.printerKey,
                            printerName: printer.displayName,
                          ),
                        );
                      }
                    },
                    title: Text(printer.displayName),
                    subtitle: const Row(
                      children: [
                        Icon(Icons.check_circle, size: 14, color: Colors.green),
                        SizedBox(width: 4),
                        Text(
                          'Online',
                          style: TextStyle(color: Colors.green, fontSize: 12),
                        ),
                      ],
                    ),
                    secondary: const Icon(Icons.print, color: Colors.green),
                  ),
                ),
              ],
            ),
          )
        else if (!state.loadingPrinters && state.selectedAgentId != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Icon(Icons.warning, color: Colors.orange, size: 48),
                  const SizedBox(height: 8),
                  const Text(
                    'Tidak ada printer online',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pastikan printer terhubung dan driver terinstall',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else if (state.loadingPrinters)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        const SizedBox(height: 12),
        if (state.printing)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text('Mencetak...'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
