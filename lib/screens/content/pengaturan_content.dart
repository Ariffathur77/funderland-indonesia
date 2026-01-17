// lib/screens/content/pengaturan_content.dart
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/printer/printer_bloc.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:funderland_indonesia/widgets/printer_status_widget.dart';

// ✅ app_responsive (JANGAN DIUBAH)
import 'package:funderland_indonesia/widgets/app_responsive.dart';

enum PrinterType { usb, bluetooth }

class PengaturanContent extends StatefulWidget {
  const PengaturanContent({super.key});

  @override
  State<PengaturanContent> createState() => _PengaturanContentState();
}

class _PengaturanContentState extends State<PengaturanContent> {
  PrinterType _selectedPrinterType = PrinterType.usb;

  // Tetap dipertahankan (backward compatibility config lama)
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

  bool _busyScanUsb = false;
  bool _busyScanBackend = false;
  bool _busyRegister = false;
  bool _busyResolve = false;
  bool _busyTest = false;
  bool _busyStatus = false;

  // ✅ FIX: track last busy action supaya status tidak nyangkut "Scanning..."
  PrinterBusyAction? _lastBusyAction;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient();
    _printerBloc = PrinterBloc(
      repository: PrinterRepository(apiClient: _apiClient),
    );

    _loadSavedPrinterConfig().then((_) {
      _printerBloc.add(const LoadPrinterConfig());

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

  bool _isDesktopPlatform() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  bool _isMobilePlatform() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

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
      _lastBusyAction = action; // ✅ track last action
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
        case PrinterBusyAction.connectingBluetooth:
          break;
      }
    });
  }

  // ✅ FIX: jika backend linux / scan not supported -> treat as "info", bukan error merah
  bool _isNotSupportedMessage(String msg) {
    final m = msg.toLowerCase();
    return m.contains('not supported') ||
        m.contains('bukan windows') ||
        m.contains('server ini bukan windows') ||
        (m.contains('scan printer') && m.contains('tidak tersedia')) ||
        (m.contains('tidak didukung') && m.contains('platform'));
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

    final apiKey = _apiKeyController.text.trim();
    final id = _toIntOrNull(printer['device_id'] ?? printer['id']);
    if (id == null && apiKey.isNotEmpty) {
      _printerBloc.add(ResolvePrinterDeviceId(apiKey: apiKey));
    }
  }

  // ✅ Dua tombol sama-sama jalan (scan dari backend)
  void _startScanUsb() {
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
    final sizes = AppSizes.of(context);
    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final double pad = sizes.hPadding;
    final double gap = sizes.gapMd;
    final double gapLg = sizes.gapLg;

    final double maxWidth = isDesktop
        ? 1100
        : (isTablet ? 900 : double.infinity);

    return BlocProvider.value(
      value: _printerBloc,
      child: BlocListener<PrinterBloc, PrinterState>(
        listener: (context, state) {
          if (state is PrinterBusy) {
            _setBusyFromAction(state.action, true);
            return;
          }

          // ✅ FIX: HANDLE ERROR DULU SEBELUM reset busy, biar status tidak nyangkut
          if (state is PrinterError) {
            final msg = state.error.toString();

            // stop all busy flags
            _resetAllBusy();

            // kalau error not supported -> jangan merah, jadikan "help" & status normal
            if (_isNotSupportedMessage(msg)) {
              setState(() {
                if (_lastBusyAction == PrinterBusyAction.scanningUsb) {
                  _usbStatus = 'No device found';
                  _usbPrinters = [];
                }
                if (_lastBusyAction == PrinterBusyAction.scanningBackend) {
                  _backendPrinters = [];
                }
              });

              _showSnack(
                'Info',
                'Server ini bukan Windows / platform tidak mendukung scan printer dari SERVER.\n'
                    'Kalau mau bisa scan & print, jalankan backend/agent di PC Windows kasir.',
                ContentType.help,
              );
              return;
            }

            // error beneran -> merah
            setState(() {
              if (_lastBusyAction == PrinterBusyAction.scanningUsb) {
                _usbStatus = 'Disconnected';
              }
            });

            _showSnack('Error', msg, ContentType.failure);
            return;
          }

          // selain error -> aman reset busy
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
                  ? 'USB printer tidak ditemukan (atau server tidak mendukung scan).'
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
                  ? 'Printer tidak ditemukan (atau server tidak mendukung scan).'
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
            if (paper == 'OK') {
              statusMessage = 'OK (Printer siap)';
            } else if (paper == 'OFFLINE') {
              statusMessage = 'OFFLINE (Printer tidak terhubung)';
            } else if (paper == 'PAPER_OUT') {
              statusMessage = 'PAPER_OUT (Kertas habis)';
            } else if (paper == 'PAUSED') {
              statusMessage = 'PAUSED (Printer pause)';
            } else if (paper == 'ERROR') {
              statusMessage = 'ERROR (Ada masalah printer)';
            } else {
              statusMessage = 'Status: $paper';
            }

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

          if (state is BluetoothDevicesScanned) {
            setState(() {
              _bluetoothDevices = state.devices
                  .whereType<fbp.BluetoothDevice>()
                  .toList();
            });
          }
        },
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                pad,
                isMobile ? 16 : 20,
                pad,
                isMobile ? 24 : 28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengaturan',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 22 : (isTablet ? 24 : 26),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: gap),
                  Text(
                    'Pengaturan Printer',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 16 : 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: isMobile ? 10 : 12),
                  Divider(height: isMobile ? 16 : 22),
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
                  SizedBox(height: gapLg),
                  if (_selectedPrinterType == PrinterType.usb)
                    _buildUsbSettings(
                      isMobile: isMobile,
                      sizes: sizes,
                      theme: theme,
                      cs: cs,
                    )
                  else
                    _buildBluetoothSettings(isMobile: isMobile, sizes: sizes),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =========================
  // USB SETTINGS
  // =========================
  Widget _buildUsbSettings({
    required bool isMobile,
    required AppSizes sizes,
    required ThemeData theme,
    required ColorScheme cs,
  }) {
    final double gap = sizes.gapMd;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (kIsWeb)
          Container(
            padding: EdgeInsets.all(sizes.cardPadding),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(sizes.radius),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange.shade700),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Kamu sedang membuka Web. Scan di halaman ini mengambil data dari SERVER. '
                    'Kalau server bukan Windows / tidak terhubung printer, hasilnya bisa kosong.',
                    style: GoogleFonts.poppins(
                      fontSize: sizes.body,
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(height: gap),
        Container(
          padding: EdgeInsets.all(sizes.cardPadding),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(sizes.radius),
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
                    fontSize: sizes.body,
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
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
              onPressed: (_busyScanUsb || _busyScanBackend)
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
        SizedBox(height: gap),
        if (_usbPrinters.isNotEmpty) ...[
          _buildUsbPrintersList(isMobile: isMobile, sizes: sizes),
          SizedBox(height: gap),
        ],
        if (_backendPrinters.isNotEmpty) ...[
          _buildBackendPrintersList(isMobile: isMobile, sizes: sizes),
          SizedBox(height: gap),
        ],
        if (_selectedPrinter != null)
          _buildSelectedPrinterCard(isMobile: isMobile, sizes: sizes),
      ],
    );
  }

  Widget _badgeRegistered(AppSizes sizes) {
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
          fontSize: sizes.caption,
          color: Colors.green.shade700,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildUsbPrintersList({
    required bool isMobile,
    required AppSizes sizes,
  }) {
    final double maxH = isMobile ? 220 : 280;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'USB Printers (Scan Result):',
          style: GoogleFonts.poppins(
            fontSize: sizes.body,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxHeight: maxH),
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
                      if (isRegistered) _badgeRegistered(sizes),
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

  Widget _buildBackendPrintersList({
    required bool isMobile,
    required AppSizes sizes,
  }) {
    final double maxH = isMobile ? 220 : 280;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Printer (Scan Result):',
          style: GoogleFonts.poppins(
            fontSize: sizes.body,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxHeight: maxH),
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
                      if (isRegistered) _badgeRegistered(sizes),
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

  Widget _buildSelectedPrinterCard({
    required bool isMobile,
    required AppSizes sizes,
  }) {
    final p = _selectedPrinter!;
    final type = (p['type'] ?? '').toString();
    final deviceId = _toIntOrNull(p['device_id'] ?? p['id']);

    return Container(
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(sizes.radius),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Printer Terpilih: ${(p['name'] ?? '-')}',
            style: GoogleFonts.poppins(
              fontSize: sizes.body,
              fontWeight: FontWeight.w700,
              color: Colors.blue.shade800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Type: $type | Status: ${(p['status'] ?? 'Unknown')}',
            style: GoogleFonts.poppins(
              fontSize: sizes.caption,
              color: Colors.blue.shade700,
            ),
          ),
          if (deviceId != null) ...[
            const SizedBox(height: 6),
            Text(
              'Device ID: $deviceId',
              style: GoogleFonts.poppins(
                fontSize: sizes.caption,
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

  // =========================
  // BLUETOOTH SETTINGS
  // =========================
  Widget _buildBluetoothSettings({
    required bool isMobile,
    required AppSizes sizes,
  }) {
    final isMobilePlatform = _isMobilePlatform();

    if (!isMobilePlatform) {
      return Container(
        padding: EdgeInsets.all(sizes.cardPadding),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(sizes.radius),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Text(
          'Bluetooth printing hanya tersedia di Android/iOS. Untuk desktop/web, gunakan USB/Backend.',
          style: GoogleFonts.poppins(
            fontSize: sizes.body,
            color: Colors.blue.shade700,
          ),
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
            _printerBloc.add(const ScanBluetoothDevices());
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
      setState(() => _isScanning = false);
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
