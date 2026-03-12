import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:funderland_indonesia/bloc/print/print_bloc.dart';
import 'package:funderland_indonesia/bloc/print/print_event.dart';
import 'package:funderland_indonesia/bloc/print/print_state.dart';

/// Widget untuk Print API section (https://print.itmsmartsafety.biz.id/api/agent/me)
/// Hanya menampilkan PC saat ini dan printer yang online saja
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
  bool _driverInstalled = false; // Track if driver is installed
  bool _printing = false; // Track printing status
  bool _popupShown = false; // Track if popup has been shown

  // New Print API URL
  static const String _printApiBase = 'https://print.itmsmartsafety.biz.id';
  static const String _agentDownloadUrl =
      'https://drive.google.com/file/d/1epWcQdEmzuL2Ge7tw0-CZdumEeXAjsop/view?usp=sharing';

  @override
  void initState() {
    super.initState();
    // Fetch agent info from new API
    _fetchAgentInfo();

    // Start auto-refresh timer (every 5 seconds for real-time status)
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        _fetchAgentInfo();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  // Fetch agent info directly from new API
  Future<void> _fetchAgentInfo() async {
    setState(() {
      _loadingAgent = true;
      _agentError = null;
    });

    try {
      // Call the API directly - it detects by IP address (detected_by: "ip")
      // No authentication needed
      final response = await http
          .get(
            Uri.parse('$_printApiBase/api/agent/me'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final printers = data['printers'] as List? ?? [];
        final defaultPrinter = data['default_printer'] as String?;

        setState(() {
          _agentInfo = data;
          _loadingAgent = false;
          // Check if driver is installed: has printers OR has default printer
          _driverInstalled =
              printers.isNotEmpty ||
              (defaultPrinter != null && defaultPrinter.isNotEmpty);
        });
      } else if (response.statusCode == 404) {
        // Agent not found - show download popup only once
        setState(() {
          _loadingAgent = false;
          _agentError = null;
          _driverInstalled = false;
        });
        if (mounted && !_popupShown) {
          _popupShown = true;
          _showDownloadAgentDialog();
        }
      } else {
        setState(() {
          _loadingAgent = false;
          _agentError = 'Failed: ${response.statusCode}';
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

  // Show dialog to download PrintBridgeAgent
  void _showDownloadAgentDialog() {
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
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Agent printer belum terdeteksi di komputer ini.',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 12),
            Text(
              'Silakan download dan install PrintBridgeAgent terlebih dahulu.',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 8),
            Text(
              'Setelah install, halaman ini akan otomatis memperbarui.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              // Open download URL
              final url = Uri.parse(_agentDownloadUrl);
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            icon: const Icon(Icons.open_in_new),
            label: const Text('Download'),
          ),
        ],
      ),
    );
  }

  // Save selected printer
  Future<void> _saveSelectedPrinter(String printerName) async {
    if (_agentInfo == null) return;

    final agentId = _agentInfo!['id'] ?? '';

    // Update state to reflect selection
    setState(() {
      _selectedPrinter = printerName;
    });

    // Save to bloc
    if (mounted) {
      context.read<PrintBloc>().add(
        SelectPrinterEvent(printerKey: printerName, printerName: printerName),
      );
    }

    // Save to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'selected_printer',
      jsonEncode({
        'agent_id': agentId,
        'printer_key': printerName,
        'printer_name': printerName,
        'saved_at': DateTime.now().toIso8601String(),
      }),
    );

    // Show success message
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Printer "$printerName" dipilih'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // Test print function
  Future<void> _testPrint() async {
    if (_agentInfo == null) return;

    final agentName = _agentInfo!['name'] ?? '';
    if (agentName.isEmpty) return;

    setState(() {
      _printing = true;
    });

    try {
      final response = await http
          .post(
            Uri.parse('$_printApiBase/api/v1/print/qr'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'X-API-Key':
                  'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0',
            },
            body: jsonEncode({
              'agent': agentName,
              'text': 'https://example.com/invoice/12345',
              'size': '5x5cm',
              'copies': 1,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (mounted) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Test print berhasil dikirim!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Gagal print: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _printing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading animation when driver not installed/connected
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
                'Pastikan driver printer sudah terinstall',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_agentError != null && _agentInfo == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 8),
              Text(
                '❌ $_agentError',
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _fetchAgentInfo,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    // Show agent info from API - only if driver is installed and printer is connected
    if (_agentInfo != null) {
      if (!_driverInstalled) {
        // Driver not installed - show install prompt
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

      // Driver installed - show printer info
      final printers = _agentInfo!['printers'] as List? ?? [];
      final defaultPrinter = _agentInfo!['default_printer'] as String?;
      final isOnline = _agentInfo!['online'] == true;

      // Show selected printer if available, otherwise show default printer
      final displayPrinter =
          _selectedPrinter ?? defaultPrinter ?? 'Belum ada printer';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ===== Agent Info Card =====
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Agent name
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
                  // Agent details
                  Text(
                    '🌐 IP: ${_agentInfo!['ip_address'] ?? '-'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    '💻 Platform: ${_agentInfo!['platform'] ?? '-'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Text(
                    '📊 Status: ${isOnline ? "Online" : "Offline"}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isOnline ? Colors.green : Colors.red,
                    ),
                  ),
                  const Divider(height: 16),
                  // Selected printer info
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
                  // Test Print Button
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
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Fallback to original bloc-based UI
    return BlocBuilder<PrintBloc, PrintState>(
      builder: (context, state) {
        return _buildOriginalUI(state);
      },
    );
  }

  // Original UI fallback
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
