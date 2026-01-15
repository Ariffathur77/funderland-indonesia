// lib/screens/content/pengaturan_content.dart
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:responsive_builder/responsive_builder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/printer/printer_bloc.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:funderland_indonesia/widgets/printer_status_widget.dart';

enum PrinterType { usb, bluetooth }

class PengaturanContent extends StatefulWidget {
  const PengaturanContent({super.key});

  @override
  State<PengaturanContent> createState() => _PengaturanContentState();
}

class _PengaturanContentState extends State<PengaturanContent> {
  PrinterType _selectedPrinterType = PrinterType.usb;

  // ✅ Controllers tetap ada (biar logic & saved config lama tidak rusak),
  // tapi UI input yang kamu kotakin merah sudah DIHAPUS.
  final _vendorIdController = TextEditingController();
  final _productIdController = TextEditingController();
  final _apiKeyController = TextEditingController();

  List<fbp.BluetoothDevice> _bluetoothDevices = [];
  bool _isScanning = false;

  String _usbStatus = 'Disconnected';

  List<Map<String, dynamic>> _backendPrinters = [];
  List<Map<String, dynamic>> _usbPrinters = [];

  Map<String, dynamic>? _selectedPrinter;

  String? _selectedLocationId;
  String? _selectedLocationName;

  late final PrinterBloc _printerBloc;
  late final ApiClient _apiClient;

  // UI busy flag
  bool _busyScanUsb = false;
  bool _busyScanBackend = false;
  bool _busyRegister = false;
  bool _busyResolve = false;
  bool _busyTest = false;
  bool _busyStatus = false;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient();
    _printerBloc = PrinterBloc(
      repository: PrinterRepository(apiClient: _apiClient),
    );

    _loadSavedPrinterConfig().then((_) {
      _printerBloc.add(LoadPrinterConfig());

      // kalau sudah ada apiKey tapi selectedPrinter belum punya id -> resolve
      final apiKey = _apiKeyController.text.trim();
      final id = _toIntOrNull(
        _selectedPrinter?['device_id'] ?? _selectedPrinter?['id'],
      );
      if (id == null && apiKey.isNotEmpty) {
        _printerBloc.add(ResolvePrinterDeviceId(apiKey: apiKey));
      }
    });

    _checkBluetoothState();
  }

  @override
  void dispose() {
    _vendorIdController.dispose();
    _productIdController.dispose();
    _apiKeyController.dispose();
    _printerBloc.close();
    super.dispose();
  }

  // =========================
  // Helpers
  // =========================
  int? _toIntOrNull(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  bool _isDesktop() =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  void _showSnack(String title, String message, ContentType type) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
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

  // AUTO SELECT PRINTER:
  // 1) kalau ada registered -> pilih yang cocok nama dari apiKey, kalau tidak ada -> pilih registered pertama
  // 2) fallback: match name dari apiKey
  void _autoSelectByApiKey(List<Map<String, dynamic>> printers) {
    if (printers.isEmpty) return;

    final registered = printers.where((p) => p['registered'] == true).toList();
    if (registered.isNotEmpty) {
      final apiKey = _apiKeyController.text.trim().toUpperCase();
      String expectedName = apiKey;
      if (apiKey.contains('-')) expectedName = apiKey.split('-').first.trim();

      final exact = registered.where((p) {
        final name = (p['name'] ?? '').toString().trim().toUpperCase();
        return expectedName.isNotEmpty && name == expectedName;
      }).toList();

      _selectAndFillPrinter(exact.isNotEmpty ? exact.first : registered.first);
      return;
    }

    final apiKey = _apiKeyController.text.trim().toUpperCase();
    if (apiKey.isEmpty) return;

    final expectedName = apiKey.contains('-')
        ? apiKey.split('-').first.trim()
        : apiKey;

    final match = printers.where((p) {
      final name = (p['name'] ?? '').toString().trim().toUpperCase();
      return name == expectedName;
    }).toList();

    if (match.isNotEmpty) _selectAndFillPrinter(match.first);
  }

  void _setBusyFromAction(PrinterBusyAction action, bool v) {
    setState(() {
      switch (action) {
        case PrinterBusyAction.scanningUsb:
          _busyScanUsb = v;
          if (v) _usbStatus = 'Scanning...';
          break;

        case PrinterBusyAction.scanningBackend:
          _busyScanBackend = v;
          break;

        case PrinterBusyAction.scanningBluetooth:
          _isScanning = v;
          break;

        case PrinterBusyAction.registering:
          _busyRegister = v;
          break;

        case PrinterBusyAction.resolvingDevice:
          _busyResolve = v;
          break;

        case PrinterBusyAction.testing:
          _busyTest = v;
          break;

        case PrinterBusyAction.fetchingStatus:
          _busyStatus = v;
          break;

        case PrinterBusyAction.loadingConfig:
          break;

        case PrinterBusyAction.connectingBluetooth:
          break;
      }
    });
  }

  void _resetAllBusy() {
    setState(() {
      _busyScanUsb = false;
      _busyScanBackend = false;
      _busyRegister = false;
      _busyResolve = false;
      _busyTest = false;
      _busyStatus = false;

      _isScanning = false;
    });
  }

  // =========================
  // Config
  // =========================
  Future<void> _loadSavedPrinterConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('saved_printer_config');
      if (configJson == null) return;

      final config = json.decode(configJson) as Map<String, dynamic>;
      setState(() {
        _selectedPrinter = (config['selected_printer'] as Map?)
            ?.cast<String, dynamic>();
        _selectedLocationId = config['selected_location_id']?.toString();
        _selectedLocationName = config['selected_location_name']?.toString();

        final pt = (config['printer_type'] ?? 'usb').toString();
        _selectedPrinterType = pt == 'bluetooth'
            ? PrinterType.bluetooth
            : PrinterType.usb;

        _vendorIdController.text = (config['vendor_id'] ?? '').toString();
        _productIdController.text = (config['product_id'] ?? '').toString();
        _apiKeyController.text = (config['api_key'] ?? '').toString();
      });
    } catch (_) {}
  }

  Future<void> _savePrinterConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final config = <String, dynamic>{
        'selected_printer': _selectedPrinter,
        'selected_location_id': _selectedLocationId,
        'selected_location_name': _selectedLocationName,
        'printer_type': _selectedPrinterType == PrinterType.usb
            ? 'usb'
            : 'bluetooth',
        'vendor_id': _vendorIdController.text.trim(),
        'product_id': _productIdController.text.trim(),
        'api_key': _apiKeyController.text.trim().toUpperCase(),
        'timestamp': DateTime.now().toIso8601String(),
      };
      await prefs.setString('saved_printer_config', json.encode(config));
    } catch (_) {}
  }

  // =========================
  // Bluetooth
  // =========================
  Future<void> _checkBluetoothState() async {
    try {
      if (await fbp.FlutterBluePlus.isSupported == false) {
        setState(() => _bluetoothDevices = []);
      }
    } catch (_) {
      setState(() => _bluetoothDevices = []);
    }
  }

  // =========================
  // UI actions
  // =========================
  void _selectAndFillPrinter(Map<String, dynamic> printer) {
    setState(() => _selectedPrinter = printer);

    // kalau scan item sudah di-annotate, isi api_key otomatis kalau manual kosong
    final reg = printer['registered'] == true;
    final apiKeyFromScan = (printer['api_key'] ?? '').toString().trim();
    if (reg &&
        _apiKeyController.text.trim().isEmpty &&
        apiKeyFromScan.isNotEmpty) {
      _apiKeyController.text = apiKeyFromScan.toUpperCase();
    }

    _savePrinterConfig();

    if ((printer['type'] ?? '').toString() == 'usb') {
      _vendorIdController.text = (printer['vendor_id'] ?? '')
          .toString()
          .replaceFirst('0x', '');
      _productIdController.text = (printer['product_id'] ?? '')
          .toString()
          .replaceFirst('0x', '');
      _savePrinterConfig();
    }

    // kalau belum ada device id tapi apiKey ada -> resolve
    final apiKey = _apiKeyController.text.trim();
    final id = _toIntOrNull(printer['device_id'] ?? printer['id']);
    if (id == null && apiKey.isNotEmpty) {
      _printerBloc.add(ResolvePrinterDeviceId(apiKey: apiKey));
    }
  }

  void _startScanUsb() {
    if (!_isDesktop()) {
      _showSnack(
        'Info',
        'Scan USB hanya tersedia di desktop',
        ContentType.help,
      );
      return;
    }

    setState(() {
      _usbPrinters = [];
      _usbStatus = 'Scanning...';
    });

    _printerBloc.add(ScanUSBPrinters(locationId: _selectedLocationId));
  }

  void _startScanBackend() {
    setState(() => _backendPrinters = []);
    _printerBloc.add(ScanBackendPrinters(locationId: _selectedLocationId));
  }

  // =========================
  // Build
  // =========================
  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _printerBloc,
      child: BlocListener<PrinterBloc, PrinterState>(
        listener: (context, state) {
          if (state is PrinterBusy) {
            _setBusyFromAction(state.action, true);
            return;
          }

          _resetAllBusy();

          if (state is PrinterConfigLoaded) {
            setState(() {
              _selectedPrinter = (state.config['selected_printer'] as Map?)
                  ?.cast<String, dynamic>();
              _selectedLocationId = state.config['selected_location_id']
                  ?.toString();
              _selectedLocationName = state.config['selected_location_name']
                  ?.toString();

              final pt = (state.config['printer_type'] ?? 'usb').toString();
              _selectedPrinterType = pt == 'bluetooth'
                  ? PrinterType.bluetooth
                  : PrinterType.usb;

              _vendorIdController.text = (state.config['vendor_id'] ?? '')
                  .toString();
              _productIdController.text = (state.config['product_id'] ?? '')
                  .toString();
              _apiKeyController.text = (state.config['api_key'] ?? '')
                  .toString();
            });
          }

          if (state is USBPrintersScanned) {
            setState(() {
              _usbPrinters = state.printers;
              _usbStatus = _usbPrinters.isEmpty
                  ? 'No device found'
                  : 'Device found';
            });

            _autoSelectByApiKey(_usbPrinters);

            _showSnack(
              'USB Printers',
              _usbPrinters.isEmpty
                  ? 'USB printer tidak ditemukan'
                  : 'Ditemukan ${_usbPrinters.length} printer USB',
              _usbPrinters.isEmpty ? ContentType.help : ContentType.success,
            );
          }

          if (state is BackendPrintersScanned) {
            setState(() => _backendPrinters = state.printers);

            _autoSelectByApiKey(_backendPrinters);

            _showSnack(
              'Backend Printers',
              _backendPrinters.isEmpty
                  ? 'Printer backend tidak ditemukan'
                  : 'Ditemukan ${_backendPrinters.length} printer',
              _backendPrinters.isEmpty ? ContentType.help : ContentType.success,
            );
          }

          if (state is PrinterRegistered) {
            final dev = state.device;
            setState(() {
              _selectedPrinter = {
                ...(_selectedPrinter ?? {}),
                ...dev,
                'device_id': dev['id'],
              };
            });
            _savePrinterConfig();
            _showSnack(
              'Printer Terdaftar',
              'Berhasil didaftarkan (ID: ${dev['id']})',
              ContentType.success,
            );
          }

          if (state is PrinterDeviceResolved) {
            final dev = state.device;
            setState(() {
              _selectedPrinter = {
                ...(_selectedPrinter ?? {}),
                ...dev,
                'device_id': dev['id'],
              };
            });
            _savePrinterConfig();
            _showSnack(
              'Sync Device',
              'Device ditemukan (ID: ${dev['id']})',
              ContentType.success,
            );
          }

          if (state is PrinterStatusLoaded) {
            final s = state.status;
            final paper = (s['paper'] ?? 'UNKNOWN').toString().toUpperCase();
            final hint = (s['hint'] ?? '').toString();

            String statusMessage;
            if (paper == 'OK')
              statusMessage = 'OK (Printer siap)';
            else if (paper == 'OFFLINE')
              statusMessage = 'OFFLINE (Printer tidak terhubung)';
            else if (paper == 'PAPER_OUT')
              statusMessage = 'PAPER_OUT (Kertas habis)';
            else if (paper == 'PAUSED')
              statusMessage = 'PAUSED (Printer pause)';
            else if (paper == 'ERROR')
              statusMessage = 'ERROR (Ada masalah printer)';
            else
              statusMessage = 'Status: $paper';

            _showSnack(
              'Status Printer',
              '$statusMessage${hint.isNotEmpty ? "\n$hint" : ""}',
              ContentType.help,
            );
          }

          if (state is PrinterTested) {
            _showSnack(
              'Test Berhasil',
              (state.result['message'] ?? 'OK').toString(),
              ContentType.success,
            );
          }

          if (state is PrinterError) {
            setState(() {
              _isScanning = false;
              if (_busyScanUsb) _usbStatus = 'Error';
            });
            _showSnack('Error', state.error, ContentType.failure);
          }
        },
        child: ScreenTypeLayout.builder(
          mobile: (context) => _buildSettingsContent(context, isMobile: true),
          tablet: (context) => _buildSettingsContent(context, isTablet: true),
          desktop: (context) => _buildSettingsContent(context, isDesktop: true),
        ),
      ),
    );
  }

  Widget _buildSettingsContent(
    BuildContext context, {
    bool isMobile = false,
    bool isTablet = false,
    bool isDesktop = false,
  }) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : (isTablet ? 20.0 : 24.0)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pengaturan',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 24 : (isTablet ? 26 : 28),
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: isMobile ? 16 : 24),
          Text(
            'Pengaturan Printer',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 18 : 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          Divider(height: isMobile ? 16 : 24),
          SegmentedButton<PrinterType>(
            segments: const [
              ButtonSegment(
                value: PrinterType.usb,
                label: Text('Printer USB'),
                icon: Icon(Icons.usb),
              ),
              ButtonSegment(
                value: PrinterType.bluetooth,
                label: Text('Printer Bluetooth'),
                icon: Icon(Icons.bluetooth),
              ),
            ],
            selected: {_selectedPrinterType},
            onSelectionChanged: (s) {
              setState(() => _selectedPrinterType = s.first);
              _savePrinterConfig();
            },
          ),
          SizedBox(height: isMobile ? 16 : 24),
          if (_selectedPrinterType == PrinterType.usb)
            _buildUsbSettings(isMobile: isMobile)
          else
            _buildBluetoothSettings(isMobile: isMobile),
        ],
      ),
    );
  }

  Widget _buildUsbSettings({required bool isMobile}) {
    final isDesktop = _isDesktop();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ✅ HAPUS BLOK INPUT MERAH:
        // - USB Vendor ID
        // - USB Product ID
        // - API Key (Manual)
        // (inputnya sudah dihilangkan sesuai permintaan)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue.shade700),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Status USB: $_usbStatus',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              icon: _busyScanUsb
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.usb),
              label: Text(_busyScanUsb ? 'Scanning...' : 'Scan USB Printers'),
              onPressed: (!isDesktop || _busyScanUsb || _busyScanBackend)
                  ? null
                  : _startScanUsb,
            ),
            ElevatedButton.icon(
              icon: _busyScanBackend
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
              label: Text(
                _busyScanBackend ? 'Scanning...' : 'Scan Backend Printers',
              ),
              onPressed: (_busyScanBackend || _busyScanUsb)
                  ? null
                  : _startScanBackend,
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_usbPrinters.isNotEmpty) ...[
          _buildUsbPrintersList(isMobile: isMobile),
          const SizedBox(height: 14),
        ],
        if (_backendPrinters.isNotEmpty) ...[
          _buildBackendPrintersList(isMobile: isMobile),
          const SizedBox(height: 14),
        ],
        if (_selectedPrinter != null)
          _buildSelectedPrinterCard(isMobile: isMobile),
      ],
    );
  }

  Widget _badgeRegistered() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Text(
        'Sudah masuk',
        style: GoogleFonts.poppins(
          fontSize: 11,
          color: Colors.green.shade700,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildUsbPrintersList({required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'USB Printers (Scan Result):',
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxHeight: isMobile ? 220 : 280),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _usbPrinters.length,
            itemBuilder: (_, i) {
              final printer = _usbPrinters[i];
              final isSelected = _selectedPrinter?['name'] == printer['name'];

              final isRegistered = printer['registered'] == true;
              final apiKey = (printer['api_key'] ?? '').toString().trim();
              final deviceId = _toIntOrNull(
                printer['device_id'] ??
                    (printer['device'] is Map
                        ? (printer['device']['id'])
                        : null),
              );

              return Card(
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text((printer['name'] ?? '-').toString()),
                      ),
                      if (isRegistered) _badgeRegistered(),
                    ],
                  ),
                  subtitle: Text(
                    isRegistered
                        ? 'Registered • ${apiKey.isNotEmpty ? apiKey : '-'}${deviceId != null ? ' • ID: $deviceId' : ''}'
                        : 'Type: ${(printer['type'] ?? '-')} | VID: ${(printer['vendor_id'] ?? '-')} | PID: ${(printer['product_id'] ?? '-')}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: () => _selectAndFillPrinter(printer),
                        child: Text(isRegistered ? 'Pakai' : 'Select'),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.check_circle, color: Colors.green),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBackendPrintersList({required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Printer (Scan Result):',
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxHeight: isMobile ? 220 : 280),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _backendPrinters.length,
            itemBuilder: (_, i) {
              final printer = _backendPrinters[i];
              final isSelected = _selectedPrinter?['name'] == printer['name'];

              final isRegistered = printer['registered'] == true;
              final apiKey = (printer['api_key'] ?? '').toString().trim();
              final deviceId = _toIntOrNull(
                printer['device_id'] ??
                    (printer['device'] is Map
                        ? (printer['device']['id'])
                        : null),
              );

              return Card(
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text((printer['name'] ?? '-').toString()),
                      ),
                      if (isRegistered) _badgeRegistered(),
                    ],
                  ),
                  subtitle: Text(
                    isRegistered
                        ? 'Registered • ${apiKey.isNotEmpty ? apiKey : '-'}${deviceId != null ? ' • ID: $deviceId' : ''}'
                        : 'Type: ${(printer['type'] ?? '-')} | Status: ${(printer['status'] ?? '-')}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: () => _selectAndFillPrinter(printer),
                        child: Text(isRegistered ? 'Pakai' : 'Select'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed:
                            (isRegistered || _busyRegister || _busyResolve)
                            ? null
                            : () {
                                // ✅ Karena field manual dihapus, api key diambil dari:
                                // 1) scan result (printer['api_key'])
                                // 2) saved config (_apiKeyController) kalau sebelumnya sudah tersimpan
                                final apiKeyFromScan =
                                    (printer['api_key'] ?? '')
                                        .toString()
                                        .trim();
                                final apiKeySaved = _apiKeyController.text
                                    .trim();

                                final apiKeyUse = apiKeyFromScan.isNotEmpty
                                    ? apiKeyFromScan
                                    : apiKeySaved;

                                if (apiKeyUse.isEmpty) {
                                  _showSnack(
                                    'API Key tidak tersedia',
                                    'API Key tidak ditemukan. Pastikan device sudah dibuat/diisi API Key dari menu Device Management.',
                                    ContentType.failure,
                                  );
                                  return;
                                }

                                // simpan supaya resolve & flow lain tetap jalan
                                _apiKeyController.text = apiKeyUse
                                    .toUpperCase();
                                _savePrinterConfig();

                                final data = <String, dynamic>{
                                  ...printer,
                                  'api_key': apiKeyUse.toUpperCase(),
                                  if (_selectedLocationId != null)
                                    'location_id': _selectedLocationId,
                                };

                                _printerBloc.add(
                                  RegisterPrinter(
                                    printerData: data,
                                    locationId: _selectedLocationId,
                                  ),
                                );
                              },
                        child: Text(
                          _busyRegister
                              ? '...'
                              : (isRegistered ? 'Sudah' : 'Register'),
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.check_circle, color: Colors.green),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedPrinterCard({required bool isMobile}) {
    final p = _selectedPrinter!;
    final type = (p['type'] ?? '').toString();
    final deviceId = _toIntOrNull(p['device_id'] ?? p['id']);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Printer Terpilih: ${(p['name'] ?? '-')}',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.blue.shade800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Type: $type | Status: ${(p['status'] ?? 'Unknown')}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.blue.shade700,
            ),
          ),
          if (deviceId != null) ...[
            const SizedBox(height: 6),
            Text(
              'Device ID: $deviceId',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.blue.shade700,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (deviceId != null) ...[
            PrinterStatusWidget(deviceId: deviceId),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                icon: _busyTest
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print),
                label: Text(_busyTest ? 'Testing...' : 'Test Printer'),
                onPressed: _busyTest
                    ? null
                    : () => _printerBloc.add(TestPrinter(printer: p)),
              ),
              OutlinedButton.icon(
                icon: _busyStatus
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.receipt_long),
                label: Text(_busyStatus ? 'Loading...' : 'Cek Status Printer'),
                onPressed: _busyStatus
                    ? null
                    : () {
                        final id = _toIntOrNull(p['device_id'] ?? p['id']);
                        if (id == null) {
                          final apiKey = _apiKeyController.text.trim();
                          if (apiKey.isNotEmpty) {
                            _printerBloc.add(
                              ResolvePrinterDeviceId(apiKey: apiKey),
                            );
                            _showSnack(
                              'Sync Device',
                              'Mencari device dari api_key...',
                              ContentType.help,
                            );
                            return;
                          }
                          _showSnack(
                            'Belum Terdaftar',
                            'Register dulu agar bisa cek status',
                            ContentType.warning,
                          );
                          return;
                        }
                        _printerBloc.add(FetchPrinterStatus(deviceId: id));
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBluetoothSettings({required bool isMobile}) {
    final isMobilePlatform = Platform.isAndroid || Platform.isIOS;

    if (!isMobilePlatform) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Text(
          'Bluetooth printing hanya tersedia di Android/iOS. Untuk desktop, gunakan USB.',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.blue.shade700),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ElevatedButton.icon(
          icon: _isScanning
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.bluetooth_searching),
          label: Text(_isScanning ? 'Scanning...' : 'Scan Perangkat Bluetooth'),
          onPressed: () {
            setState(() => _isScanning = true);
            _printerBloc.add(ScanBluetoothDevices());
          },
        ),
        const SizedBox(height: 12),
        if (_bluetoothDevices.isNotEmpty)
          ..._bluetoothDevices.map(
            (d) => ListTile(
              title: Text(
                d.platformName.isNotEmpty ? d.platformName : 'Unknown Device',
              ),
              subtitle: Text(d.remoteId.toString()),
              onTap: () => _connectToDevice(d),
            ),
          ),
      ],
    );
  }

  Future<void> _connectToDevice(fbp.BluetoothDevice device) async {
    try {
      await device.connect(timeout: const Duration(seconds: 10));
      setState(() {
        _isScanning = false;
      });
      _showSnack(
        'Terhubung',
        'Connected to ${device.platformName}',
        ContentType.success,
      );
    } catch (e) {
      setState(() => _isScanning = false);
      _showSnack('Gagal Terhubung', e.toString(), ContentType.failure);
    }
  }
}
