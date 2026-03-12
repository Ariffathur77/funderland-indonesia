// lib/screens/content/pengaturan_content.dart

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/print/print_bloc.dart' as print_node;
import 'package:funderland_indonesia/bloc/print/print_event.dart' as print_node;
import 'package:funderland_indonesia/bloc/print/print_state.dart' as print_node;
import 'package:funderland_indonesia/models/print_request.dart';
import 'package:funderland_indonesia/services/print_node_service.dart'
    hide debugPrint;
import 'package:funderland_indonesia/widgets/print_node_section.dart';

// New Print API URL
const String _printApiBase = 'https://print.itmsmartsafety.biz.id';

// Agent download URL
const String _agentDownloadUrl = 'https://print.itmsmartsafety.biz.id/download';

class PengaturanContent extends StatefulWidget {
  final int? locationId; // optional
  const PengaturanContent({super.key, this.locationId});

  @override
  State<PengaturanContent> createState() => _PengaturanContentState();
}

class _PengaturanContentState extends State<PengaturanContent> {
  static const String _adminUserKey = 'user_data';
  static const String _adminTokenKey = 'auth_token';

  // Text editing controller for agent key
  final TextEditingController _agentKeyController = TextEditingController();

  // Direct agent info from API
  Map<String, dynamic>? _agentInfo;
  bool _loadingAgent = false;
  String? _agentError;
  bool _agentNotInstalled = false; // Flag to track if agent is not installed

  // cache printer setting per location
  String _printerCacheKey(int locationId) => 'printer_selected_$locationId';

  @override
  void initState() {
    super.initState();
    // Initialize PrintBloc for new Print API (https://print.itmsmartsafety.biz.id/api/agent/me)
    // Auto-detect current PC and filter connected printers only
    context.read<print_node.PrintBloc>().add(
      const print_node.LoadPrintersFromNewApi(),
    );

    // Load saved printer from SharedPreferences
    _loadSavedPrinter();

    // Fetch agent info directly from new API
    _fetchAgentInfoFromApi();
  }

  // Fetch agent info directly from new API
  Future<void> _fetchAgentInfoFromApi() async {
    setState(() {
      _loadingAgent = true;
      _agentError = null;
      _agentNotInstalled = false;
    });

    try {
      // Get agent key from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final agentKey = prefs.getString('printnode_agent_key') ?? '';

      if (agentKey.isEmpty) {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Agent key belum dikonfigurasi';
        });
        return;
      }

      // Call the API directly
      final response = await http
          .get(
            Uri.parse('$_printApiBase/api/agent/me'),
            headers: {'X-Agent-Key': agentKey, 'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _agentInfo = data;
          _loadingAgent = false;
          _agentNotInstalled = false;
        });
        debugPrint('[API] Agent info: $data');
      } else {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Failed to fetch agent: ${response.statusCode}';
        });
      }
    } catch (e) {
      // Check if it's a connection error (agent not installed)
      final errorStr = e.toString();
      if (errorStr.contains('SocketException') ||
          errorStr.contains('Connection refused') ||
          errorStr.contains('HandshakeException')) {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Agent belum terinstall di komputer ini';
          _agentNotInstalled = true;
        });
        // Show install dialog
        if (mounted) {
          _showInstallAgentDialog();
        }
      } else {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Error: $e';
        });
      }
      debugPrint('[API] Error fetching agent info: $e');
    }
  }

  // Show dialog to install agent
  void _showInstallAgentDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.download_for_offline, color: Colors.orange, size: 28),
            SizedBox(width: 8),
            Text('Install Agent'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Agent printer belum terinstall di komputer ini.',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 12),
            Text(
              'Silakan download dan install agent terlebih dahulu untuk dapat menggunakan fitur printer.',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 12),
            Text(
              'Setelah install, pastikan agent sudah running (terlihat di system tray).',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // Refresh to try again
              _fetchAgentInfoFromApi();
            },
            child: const Text('Coba Lagi'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              // Open download URL
              _openAgentDownloadUrl();
            },
            icon: const Icon(Icons.download),
            label: const Text('Download Agent'),
          ),
        ],
      ),
    );
  }

  // Open agent download URL
  Future<void> _openAgentDownloadUrl() async {
    try {
      await Clipboard.setData(ClipboardData(text: _agentDownloadUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Link download agent disalin ke clipboard'),
            backgroundColor: Colors.blue,
          ),
        );
      }
      // Note: Can't open URL directly in Flutter Web, copy to clipboard instead
      debugPrint('[Agent] Download URL: $_agentDownloadUrl');
    } catch (e) {
      debugPrint('[Agent] Error opening URL: $e');
    }
  }

  // Load saved printer from SharedPreferences
  Future<void> _loadSavedPrinter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('selected_printer');
      if (saved != null && saved.isNotEmpty) {
        final data = jsonDecode(saved);
        final agentId = data['agent_id'] as String?;
        final printerKey = data['printer_key'] as String?;
        final printerName = data['printer_name'] as String?;

        if (agentId != null && printerKey != null && printerName != null) {
          debugPrint('[LOAD] Saved printer: $printerName');
          // Select the saved printer in PrintBloc
          if (mounted) {
            context.read<print_node.PrintBloc>().add(
              print_node.SelectPrinterEvent(
                printerKey: printerKey,
                printerName: printerName,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[LOAD] Error loading saved printer: $e');
    }
  }

  // ============================================================
  // ✅ Helper path API: pastikan tepat 1x "/api/v1"
  // ============================================================
  String _api(String path) {
    final dio = context.read<Dio>();
    final base = (dio.options.baseUrl).trim();

    String p = path.trim();
    if (!p.startsWith('/')) p = '/$p';

    final hasV1InBase = base.contains('/api/v1');
    final hasV1InPath = p.startsWith('/api/v1/');

    if (hasV1InBase && hasV1InPath) {
      return p.substring('/api/v1'.length);
    }
    if (!hasV1InBase && !hasV1InPath) {
      return '/api/v1$p';
    }
    return p;
  }

  int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v > 0 ? v : null;
    if (v is num) return v.toInt() > 0 ? v.toInt() : null;
    final n = int.tryParse(v.toString().trim());
    return (n != null && n > 0) ? n : null;
  }

  Future<void> _ensureAuthHeader() async {
    final dio = context.read<Dio>();

    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final t = st.token.trim();
      if (t.isNotEmpty) {
        final normalized = t.toLowerCase().startsWith('bearer ')
            ? t.substring(7).trim()
            : t;
        dio.options.headers['Authorization'] = 'Bearer $normalized';
        return;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_adminTokenKey)?.trim();
    if (savedToken != null && savedToken.isNotEmpty) {
      final normalized = savedToken.toLowerCase().startsWith('bearer ')
          ? savedToken.substring(7).trim()
          : savedToken;
      dio.options.headers['Authorization'] = 'Bearer $normalized';
    }
  }

  Future<void> _saveLocationToPrefs(int locId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('selected_location_id', locId);
    await prefs.setInt('current_location_id', locId);
    await prefs.setInt('location_id', locId);
    debugPrint('[LOC] saved prefs int = $locId');
  }

  // ============================================================
  // ✅ (A) Resolver cepat: prefs int
  // ============================================================
  Future<int?> _readLocationFromPrefsInt() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = <String>[
      'selected_location_id',
      'current_location_id',
      'location_id',
    ];

    for (final k in keys) {
      final v = prefs.getInt(k);
      if (v != null && v > 0) {
        debugPrint('[LOC] from prefs int $k = $v');
        return v;
      }
    }
    return null;
  }

  // ============================================================
  // ✅ (B) Resolver: prefs user_data JSON
  // ============================================================
  Future<int?> _readLocationFromPrefsUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_adminUserKey);
    if (raw == null || raw.trim().isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final id1 = _asInt(decoded['current_location_id']);
      if (id1 != null) return id1;

      final id2 = _asInt(decoded['location_id']);
      if (id2 != null) return id2;

      final curLoc = decoded['current_location'];
      if (curLoc is Map) {
        final id3 = _asInt(curLoc['id']);
        if (id3 != null) return id3;
      }

      final acc = decoded['accessible_locations'];
      if (acc is List && acc.isNotEmpty && acc.first is Map) {
        final id4 = _asInt((acc.first as Map)['id']);
        if (id4 != null) return id4;
      }
    } catch (_) {
      // ignore
    }
    return null;
  }

  // ============================================================
  // ✅ (C) Resolver: /auth/me (kadang tidak ada lokasi)
  // ============================================================
  Future<int?> _fetchLocationIdFromMe() async {
    final dio = context.read<Dio>();
    await _ensureAuthHeader();

    try {
      final res = await dio.get(_api('/auth/me'));
      debugPrint(
        '[ME] status=${res.statusCode} dataType=${res.data.runtimeType}',
      );

      final data = res.data;
      Map<String, dynamic>? u;

      if (data is Map && data['data'] is Map) {
        u = Map<String, dynamic>.from(data['data']);
      } else if (data is Map) {
        u = Map<String, dynamic>.from(data);
      }
      if (u == null) return null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_adminUserKey, jsonEncode(u));

      // coba ambil dari response /me
      final id1 = _asInt(u['current_location_id']) ?? _asInt(u['location_id']);
      if (id1 != null) return id1;

      final curLoc = u['current_location'];
      if (curLoc is Map) {
        final id2 = _asInt(curLoc['id']);
        if (id2 != null) return id2;
      }

      final acc = u['accessible_locations'];
      if (acc is List && acc.isNotEmpty && acc.first is Map) {
        final id3 = _asInt((acc.first as Map)['id']);
        if (id3 != null) return id3;
      }

      return null;
    } on DioException catch (e) {
      debugPrint('[ME] DioException status=${e.response?.statusCode}');
      debugPrint('[ME] response=${e.response?.data}');
      return null;
    } catch (e) {
      debugPrint('[ME] error=$e');
      return null;
    }
  }

  // ============================================================
  // ✅ (D) Resolver FINAL: coba ambil dari endpoint daftar lokasi
  // Ini yang bikin "DONE" walaupun /me gak punya lokasi.
  // ============================================================
  Future<int?> _fetchLocationIdFromFallbackEndpoints() async {
    final dio = context.read<Dio>();
    await _ensureAuthHeader();

    // Tambahin endpoint lain kalau di backend kamu beda
    final candidates = <String>[
      '/locations',
      '/locations/accessible',
      '/event-locations',
      '/locations/me',
      '/locations/current',
      '/auth/locations',
    ];

    for (final ep in candidates) {
      try {
        final res = await dio.get(_api(ep));
        final data = res.data;

        // Normalisasi jadi list
        List list = [];

        if (data is List) {
          list = data;
        } else if (data is Map) {
          // pola: { success, data: [...] }
          if (data['data'] is List) list = data['data'] as List;

          // pola: { locations: [...] }
          if (list.isEmpty && data['locations'] is List) {
            list = data['locations'] as List;
          }

          // pola: { items: [...] }
          if (list.isEmpty && data['items'] is List) {
            list = data['items'] as List;
          }
        }

        if (list.isEmpty) continue;

        // ambil item pertama yang punya id
        for (final item in list) {
          if (item is Map) {
            final id = _asInt(item['id']) ?? _asInt(item['location_id']);
            if (id != null && id > 0) {
              debugPrint('[LOC] from fallback $ep -> $id');
              return id;
            }
          }
        }
      } catch (_) {
        // endpoint tidak ada / forbidden / format beda -> lanjut
        continue;
      }
    }

    return null;
  }

  // ============================================================
  // ✅ Resolver UTAMA: urutan paling kuat
  // ============================================================
  Future<int?> _resolveLocationIdHardFix() async {
    // 1) widget
    if (widget.locationId != null && widget.locationId! > 0) {
      debugPrint('[LOC] from widget.locationId = ${widget.locationId}');
      await _saveLocationToPrefs(widget.locationId!);
      return widget.locationId;
    }

    // 2) prefs int (yang harusnya tersimpan saat login)
    final pInt = await _readLocationFromPrefsInt();
    if (pInt != null) return pInt;

    // 3) prefs user_data
    final pUser = await _readLocationFromPrefsUserData();
    if (pUser != null) {
      await _saveLocationToPrefs(pUser);
      return pUser;
    }

    // 4) /auth/me
    final fromMe = await _fetchLocationIdFromMe();
    if (fromMe != null && fromMe > 0) {
      await _saveLocationToPrefs(fromMe);
      return fromMe;
    }

    // 5) fallback endpoints (INI yang bikin fix beneran)
    final fromList = await _fetchLocationIdFromFallbackEndpoints();
    if (fromList != null && fromList > 0) {
      await _saveLocationToPrefs(fromList);
      return fromList;
    }

    debugPrint('[LOC] NOT FOUND (null)');
    return null;
  }

  // ============================================================
  // UI actions - Menggunakan PrintBloc baru dengan New API
  // ============================================================
  Future<void> _refreshAgents(BuildContext context) async {
    final printState = context.read<print_node.PrintBloc>().state;
    if (printState.loadingAgents) return;
    context.read<print_node.PrintBloc>().add(
      const print_node.LoadPrintersFromNewApi(),
    );
  }

  Future<void> _refreshPrinters(BuildContext context) async {
    final printState = context.read<print_node.PrintBloc>().state;
    if (printState.loadingPrinters) return;

    final agentId = printState.selectedAgentId;
    if (agentId == null || agentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agent belum terdeteksi. Coba refresh dulu.'),
        ),
      );
      return;
    }

    // Refresh untuk dapat status terbaru dari new API
    context.read<print_node.PrintBloc>().add(
      const print_node.LoadPrintersFromNewApi(),
    );
  }

  Future<void> _saveSelectedPrinter() async {
    final printState = context.read<print_node.PrintBloc>().state;

    final agentId = printState.selectedAgentId ?? '';
    final printerKey = printState.selectedPrinterKey ?? '';
    final printerName = printState.selectedPrinterName ?? '';

    debugPrint(
      '[SAVE] agentId=$agentId printerKey=$printerKey name="$printerName"',
    );

    if (agentId.isEmpty) throw 'Agent belum terdeteksi';
    if (printerKey.isEmpty) throw 'Pilih printer dulu';

    // Simpan ke SharedPreferences saja (tidak ke backend)
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'selected_printer',
      jsonEncode({
        'agent_id': agentId,
        'printer_key': printerKey,
        'printer_name': printerName,
        'saved_at': DateTime.now().toIso8601String(),
      }),
    );

    debugPrint('[SAVE] Printer saved to SharedPreferences');
  }

  Future<void> _testPrintReceipt() async {
    final state = context.read<print_node.PrintBloc>().state;

    if (state.selectedAgentId == null || state.selectedAgentId!.isEmpty) {
      throw 'Agent belum terdeteksi';
    }
    if (state.selectedPrinterKey == null || state.selectedPrinterKey!.isEmpty) {
      throw 'Pilih printer dulu';
    }

    // Print receipt test
    final request = ReceiptPrintRequest(
      outletId: 'TEST',
      items: [ReceiptItem(name: 'Test Item', qty: 1, price: 10000)],
      paid: 10000,
      cashier: 'Admin',
    );

    context.read<print_node.PrintBloc>().add(print_node.PrintReceipt(request));
  }

  Future<void> _testPrintQR() async {
    final state = context.read<print_node.PrintBloc>().state;

    if (state.selectedAgentId == null || state.selectedAgentId!.isEmpty) {
      throw 'Agent belum terdeteksi';
    }
    if (state.selectedPrinterKey == null || state.selectedPrinterKey!.isEmpty) {
      throw 'Pilih printer dulu';
    }

    // Direct print tanpa outlet mapping
    final request = QRPrintRequest(
      outletId: 'TEST',
      qrText: 'https://example.com/ticket/123',
      title: 'Test Event',
      eventDate: '2024-01-15',
      eventTime: '19:00',
      eventLocation: 'Test Location',
      participantName: 'Test User',
      ticketCode: 'TEST-001',
    );

    context.read<print_node.PrintBloc>().add(print_node.PrintQRCode(request));
  }

  Future<void> _testPrintText() async {
    final state = context.read<print_node.PrintBloc>().state;

    if (state.selectedAgentId == null || state.selectedAgentId!.isEmpty) {
      throw 'Agent belum terdeteksi';
    }
    if (state.selectedPrinterKey == null || state.selectedPrinterKey!.isEmpty) {
      throw 'Pilih printer dulu';
    }

    // Direct print tanpa outlet mapping
    final request = TextPrintRequest(
      agentId: state.selectedAgentId,
      printerKey: state.selectedPrinterKey,
      title: 'Test Print',
      lines: ['Hello from PrintNode!', 'Test print successful'],
    );

    context.read<print_node.PrintBloc>().add(print_node.PrintText(request));
  }

  @override
  void dispose() {
    _agentKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<print_node.PrintBloc, print_node.PrintState>(
      builder: (context, printState) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Printer'),
            actions: [
              IconButton(
                tooltip: 'Refresh agents',
                onPressed: printState.loadingAgents
                    ? null
                    : () => _refreshAgents(context),
                icon: const Icon(Icons.wifi_tethering),
              ),
              IconButton(
                tooltip: 'Refresh printer',
                onPressed: printState.loadingPrinters
                    ? null
                    : () => _refreshPrinters(context),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // ===== SISTEM BARU: Print API (https://print.itmsmartsafety.biz.id) =====
                  Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Printer',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const PrintNodeSection(),
                          const SizedBox(height: 12),
                          // ===== Tombol Simpan dan Test Print =====
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.save),
                              label: const Text('Simpan Printer'),
                              onPressed: printState.selectedPrinterKey == null
                                  ? null
                                  : () async {
                                      try {
                                        await _saveSelectedPrinter();
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              '✅ Printer berhasil disimpan',
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      } catch (e) {
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text('❌ Gagal simpan: $e'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
