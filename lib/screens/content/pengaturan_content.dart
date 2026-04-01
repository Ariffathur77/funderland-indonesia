// lib/screens/content/pengaturan_content.dart

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:funderland_indonesia/bloc/print/print_bloc.dart' as print_node;
import 'package:funderland_indonesia/bloc/print/print_event.dart' as print_node;
import 'package:funderland_indonesia/bloc/print/print_state.dart' as print_node;
import 'package:funderland_indonesia/widgets/print_node_section.dart';

const String _printApiBase = 'https://print.funderlandindonesia.com';
const String _printWsUrl = 'wss://print.funderlandindonesia.com/ws';
const String _agentDownloadUrl =
    'https://print.funderlandindonesia.com/download';

class PengaturanContent extends StatefulWidget {
  final int? locationId;
  const PengaturanContent({super.key, this.locationId});

  @override
  State<PengaturanContent> createState() => _PengaturanContentState();
}

class _PengaturanContentState extends State<PengaturanContent> {
  final TextEditingController _agentKeyController = TextEditingController();

  // ── WebSocket ──────────────────────────────────────────────
  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSub;

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
    _initWebSocket();
  }

  // ── WebSocket: connect & listen ────────────────────────────
  Future<void> _initWebSocket() async {
    final prefs = await SharedPreferences.getInstance();
    final agentKey = prefs.getString('printnode_agent_key') ?? '';

    if (agentKey.isEmpty) {
      // No key yet — fall back to one-shot HTTP fetch to check agent status
      _fetchAgentInfoFromApi();
      return;
    }

    _connectWebSocket(agentKey);
  }

  void _connectWebSocket(String agentKey) {
    // Close any existing connection first
    _closeWebSocket();

    try {
      final uri = Uri.parse('$_printWsUrl?key=$agentKey');
      _wsChannel = WebSocketChannel.connect(uri);

// optimistic: wait for server hello

      _wsSub = _wsChannel!.stream.listen(
        _onWsMessage,
        onError: _onWsError,
        onDone: _onWsDone,
        cancelOnError: false,
      );

      debugPrint('[WS] Connecting to $_printWsUrl');
    } catch (e) {
      debugPrint('[WS] Connect error: $e');
      _handleConnectionFailure();
    }
  }

  void _onWsMessage(dynamic raw) {
    debugPrint('[WS] Message: $raw');

    try {
      final Map<String, dynamic> msg = jsonDecode(raw as String);
      final String type = msg['type'] ?? '';

      switch (type) {
        // ── Server confirms connection ──────────────────────
        case 'connected':
        case 'hello':
          // Ask server for current printer list right away
          _wsSend({'type': 'get_printers'});
          break;

        // ── Full printer/agent list update ──────────────────
        case 'printers':
        case 'printer_list':
          final printers = msg['data'] ?? msg['printers'];
          if (mounted && printers != null) {
            context.read<print_node.PrintBloc>().add(
              print_node.PrintersUpdatedFromWs(printers: printers),
            );
          }
          break;

        // ── A single printer changed status ─────────────────
        case 'printer_status':
          if (mounted) {
            context.read<print_node.PrintBloc>().add(
              print_node.PrinterStatusChanged(
                printerKey: msg['printer_key'] as String,
                status: msg['status'] as String,
              ),
            );
          }
          break;

        // ── Agent came online / went offline ────────────────
        case 'agent_online':
          _wsSend({'type': 'get_printers'});
          break;

        case 'agent_offline':
          if (mounted) {
            context.read<print_node.PrintBloc>().add(
              const print_node.AgentDisconnected(),
            );
          }
          break;

        default:
          debugPrint('[WS] Unknown message type: $type');
      }
    } catch (e) {
      debugPrint('[WS] Parse error: $e');
    }
  }

  void _onWsError(Object error) {
    debugPrint('[WS] Error: $error');
    _handleConnectionFailure();
  }

  void _onWsDone() {
    debugPrint('[WS] Connection closed');
    // Optionally reconnect after a short delay
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) _initWebSocket();
    });
  }

  void _wsSend(Map<String, dynamic> payload) {
    try {
      _wsChannel?.sink.add(jsonEncode(payload));
    } catch (e) {
      debugPrint('[WS] Send error: $e');
    }
  }

  void _closeWebSocket() {
    _wsSub?.cancel();
    _wsSub = null;
    _wsChannel?.sink.close();
    _wsChannel = null;
  }

  void _handleConnectionFailure() {
    if (mounted) _showInstallAgentDialog();
  }

  // ── One-shot HTTP fetch (fallback / no key) ────────────────
  Future<void> _fetchAgentInfoFromApi() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final agentKey = prefs.getString('printnode_agent_key') ?? '';
      if (agentKey.isEmpty) return;

      final response = await http
          .get(
            Uri.parse('$_printApiBase/api/agent/me'),
            headers: {'X-Agent-Key': agentKey, 'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('[API] Agent info: ${response.body}');
        // Now that we confirmed the agent is reachable, open WS
        _connectWebSocket(agentKey);
      } else {
        _showInstallAgentDialog();
      }
    } catch (e) {
      debugPrint('[API] Error: $e');
      _showInstallAgentDialog();
    }
  }

  // ── UI helpers ─────────────────────────────────────────────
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
            Text('Agent printer belum terinstall di komputer ini.'),
            SizedBox(height: 12),
            Text(
              'Silakan download dan install agent terlebih dahulu untuk dapat menggunakan fitur printer.',
            ),
            SizedBox(height: 12),
            Text(
              'Setelah install, pastikan agent sudah running (terlihat di system tray).',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _initWebSocket(); // retry WS
            },
            child: const Text('Coba Lagi'),
          ),
          ElevatedButton.icon(
            onPressed: _openAgentDownloadUrl,
            icon: const Icon(Icons.download),
            label: const Text('Download Agent'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAgentDownloadUrl() async {
    try {
      await Clipboard.setData(const ClipboardData(text: _agentDownloadUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Link download agent disalin ke clipboard'),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      debugPrint('[Agent] Error copying URL: $e');
    }
  }

  Future<void> _loadSavedPrinter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('selected_printer');
      if (saved == null || saved.isEmpty) return;

      final data = jsonDecode(saved) as Map<String, dynamic>;
      final printerKey = data['printer_key'] as String?;
      final printerName = data['printer_name'] as String?;

      if (printerKey != null && printerName != null && mounted) {
        context.read<print_node.PrintBloc>().add(
          print_node.SelectPrinterEvent(
            printerKey: printerKey,
            printerName: printerName,
          ),
        );
      }
    } catch (e) {
      debugPrint('[LOAD] Error loading saved printer: $e');
    }
  }

  @override
  void dispose() {
    _closeWebSocket();
    _agentKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<print_node.PrintBloc, print_node.PrintState>(
      builder: (context, printState) {
        return Scaffold(
          appBar: AppBar(title: const Text('Printer')),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                children: [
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
