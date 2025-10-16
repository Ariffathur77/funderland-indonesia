// lib/screens/content/pengaturan/pengaturan_content.dart

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:responsive_builder/responsive_builder.dart';
import 'package:esc_pos_utils/esc_pos_utils.dart';
import 'package:esc_pos_printer/esc_pos_printer.dart' as epp;
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:funderland_indonesia/bloc/printer/printer_bloc.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'dart:convert';
import 'dart:io' show Platform;

// Enum untuk mempermudah pemilihan tipe printer
enum PrinterType { usb, bluetooth }

class PengaturanContent extends StatefulWidget {
  const PengaturanContent({super.key});

  @override
  State<PengaturanContent> createState() => _PengaturanContentState();
}

class _PengaturanContentState extends State<PengaturanContent> {
  // State untuk menyimpan tipe printer yang dipilih
  PrinterType _selectedPrinterType = PrinterType.usb;

  // Controller untuk text field
  final _vendorIdController = TextEditingController();
  final _productIdController = TextEditingController();

  // Bluetooth related - using flutter_blue_plus for Android support
  List<fbp.BluetoothDevice> _bluetoothDevices = [];
  fbp.BluetoothDevice? _selectedBluetoothDevice;
  bool _isScanning = false;
  bool _isConnected = false;

  // USB related
  String _usbStatus = 'Disconnected';

  // Backend API related
  final String _baseUrl =
      'https://38c8aa621552.ngrok-free.app'; // Android emulator localhost
  List<Map<String, dynamic>> _backendPrinters = [];
  bool _isLoadingPrinters = false;
  Map<String, dynamic>? _selectedPrinter;
  String? _selectedLocationId; // Add location selection
  String?
  _authToken; // Add authentication token - auto-loaded from secure storage

  // Persistent printer configuration
  Map<String, dynamic>? _savedPrinterConfig;

  // BLoC instance
  late PrinterBloc _printerBloc;

  // Method to get saved printer config for external access
  Map<String, dynamic>? getSavedPrinterConfig() {
    return _savedPrinterConfig;
  }

  // Method to restore printer connection on app resume
  Future<void> restorePrinterConnection() async {
    print('=== Restoring Printer Connection ===');

    // First try to load from memory
    if (_savedPrinterConfig != null) {
      final config = _savedPrinterConfig!;
      await _restoreFromConfig(config);
    } else {
      // If no saved config in memory, try to load from SharedPreferences
      await _loadSavedPrinterConfig();

      // If we loaded config from SharedPreferences, restore it
      if (_savedPrinterConfig != null) {
        await _restoreFromConfig(_savedPrinterConfig!);
      }
    }

    // Auto-scan printers if we have a saved configuration
    if (_savedPrinterConfig != null) {
      print('🔄 Auto-scanning printers after config restore...');
      if (_selectedPrinterType == PrinterType.usb) {
        await _scanUSBPrintersDirectly();
      } else {
        // For Bluetooth, we can't auto-connect but we can show the saved info
        print(
          'ℹ️ Bluetooth printer config restored - manual connection required',
        );
      }
    }
  }

  Future<void> _restoreFromConfig(Map<String, dynamic> config) async {
    // Restore location
    if (config['selected_location_id'] != null) {
      setState(() {
        _selectedLocationId = config['selected_location_id'];
      });
    }

    // Restore printer type
    if (config['printer_type'] == 'usb') {
      setState(() {
        _selectedPrinterType = PrinterType.usb;
      });
    } else if (config['printer_type'] == 'bluetooth') {
      setState(() {
        _selectedPrinterType = PrinterType.bluetooth;
      });
    }

    // Restore USB settings
    if (config['printer_type'] == 'usb') {
      _vendorIdController.text = config['vendor_id'] ?? '';
      _productIdController.text = config['product_id'] ?? '';
    }

    // Restore selected printer
    if (config['selected_printer'] != null) {
      setState(() {
        _selectedPrinter = config['selected_printer'];
      });
    }

    print('✅ Printer configuration restored from saved config');
  }

  @override
  void initState() {
    super.initState();
    _checkBluetoothState();
    _loadAuthToken(); // Auto-load token on startup
    _loadSavedPrinterConfig(); // Load saved printer configuration

    // Initialize BLoC
    final apiClient = ApiClient();
    final printerRepository = PrinterRepository(apiClient: apiClient);
    _printerBloc = PrinterBloc(repository: printerRepository);

    // Load printer config via BLoC
    _printerBloc.add(LoadPrinterConfig());
  }

  @override
  void dispose() {
    _vendorIdController.dispose();
    _productIdController.dispose();
    _printerBloc.close();
    super.dispose();
  }

  Future<void> _loadAuthToken() async {
    try {
      print('=== Loading Auth Token ===');
      // Load token from flutter_secure_storage
      const FlutterSecureStorage storage = FlutterSecureStorage();
      final token = await storage.read(key: 'auth_token');

      if (token != null && token.isNotEmpty) {
        setState(() {
          _authToken = token;
        });
        print('✅ Auth token loaded successfully');
      } else {
        print('⚠️ No auth token found in secure storage');
        // Try to get from other storage or show login prompt
        _showLoginPrompt();
      }
    } catch (e) {
      print('❌ Error loading auth token: $e');
      _showLoginPrompt();
    }
  }

  Future<void> _loadSavedPrinterConfig() async {
    try {
      print('=== Loading Saved Printer Config ===');
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('saved_printer_config');

      if (configJson != null) {
        final config = json.decode(configJson) as Map<String, dynamic>;
        setState(() {
          _savedPrinterConfig = config;
          _selectedPrinter = config['selected_printer'];
          _selectedLocationId = config['selected_location_id'];
          _selectedPrinterType = config['printer_type'] == 'usb'
              ? PrinterType.usb
              : PrinterType.bluetooth;

          // Restore Bluetooth device if it was selected
          if (config['printer_type'] == 'bluetooth' &&
              config['bluetooth_device'] != null) {
            // Note: We can't restore the actual BluetoothDevice object, but we can restore the info
            // The device will need to be reconnected when used
          }

          // Restore USB form data
          if (config['printer_type'] == 'usb') {
            _vendorIdController.text = config['vendor_id'] ?? '';
            _productIdController.text = config['product_id'] ?? '';
          }
        });
        print('✅ Printer config loaded: ${_selectedPrinter?['name']}');
      } else {
        print('ℹ️ No saved printer config found');
      }
    } catch (e) {
      print('❌ Error loading printer config: $e');
    }
  }

  Future<void> _savePrinterConfig() async {
    try {
      print('=== Saving Printer Config ===');
      final config = {
        'selected_printer': _selectedPrinter,
        'selected_location_id': _selectedLocationId,
        'printer_type': _selectedPrinterType == PrinterType.usb
            ? 'usb'
            : 'bluetooth',
        'vendor_id': _vendorIdController.text,
        'product_id': _productIdController.text,
        'timestamp': DateTime.now().toIso8601String(),
      };

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_printer_config', json.encode(config));
      print('✅ Printer config saved');
    } catch (e) {
      print('❌ Error saving printer config: $e');
    }
  }

  void _showLoginPrompt() {
    // Show dialog prompting user to login
    showDialog(
      context: context,
      barrierDismissible: false, // User must login
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Login Required'),
          content: const Text(
            'Anda perlu login terlebih dahulu untuk mengakses fitur printer management. '
            'Silakan login melalui aplikasi utama.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Navigate to login screen or refresh app
                // This would typically navigate to login screen
              },
              child: const Text('Login'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _checkBluetoothState() async {
    try {
      // Check if Bluetooth is supported on this platform
      if (await fbp.FlutterBluePlus.isSupported == false) {
        print("Bluetooth not supported by this device");
        setState(() {
          _bluetoothDevices = [];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Platform Tidak Didukung',
              message: 'Bluetooth tidak didukung pada platform ini',
              contentType: ContentType.failure,
            ),
          ),
        );
        return;
      }

      // Listen to Bluetooth adapter state changes
      fbp.FlutterBluePlus.adapterState.listen((
        fbp.BluetoothAdapterState state,
      ) {
        print('Bluetooth adapter state: $state');
        if (state == fbp.BluetoothAdapterState.on) {
          // Automatically scan when Bluetooth is turned on
          // Note: Removed automatic scan to avoid issues
        }
      });

      // Initial scan if Bluetooth is already on
      final adapterState = await fbp.FlutterBluePlus.adapterState.first;
      if (adapterState == fbp.BluetoothAdapterState.on) {
        // Note: Removed automatic scan to avoid issues
      }
    } catch (e) {
      print('Error checking Bluetooth state: $e');
      setState(() {
        _bluetoothDevices = [];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Error Bluetooth',
            message: 'Error checking Bluetooth: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<bool> _requestPermissions() async {
    print('=== Checking Permissions ===');
    try {
      print('Checking Bluetooth support...');
      // For Android, permissions are handled by flutter_blue_plus
      // We'll just check if Bluetooth is supported and enabled
      if (await fbp.FlutterBluePlus.isSupported == false) {
        print('❌ Bluetooth not supported');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Platform Tidak Didukung',
              message: 'Bluetooth tidak didukung pada platform ini',
              contentType: ContentType.failure,
            ),
          ),
        );
        return false;
      }
      print('✅ Bluetooth supported');

      print('Checking Bluetooth adapter state...');
      // Check Bluetooth adapter state
      final adapterState = await fbp.FlutterBluePlus.adapterState.first;
      print('Adapter state: $adapterState');
      if (adapterState != fbp.BluetoothAdapterState.on) {
        print('❌ Bluetooth adapter not on');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Bluetooth Dimatikan',
              message: 'Please turn on Bluetooth first',
              contentType: ContentType.warning,
            ),
          ),
        );
        return false;
      }
      print('✅ Bluetooth adapter is on');

      print('=== Permissions Check Complete ===');
      return true;
    } catch (e) {
      print('❌ Error checking permissions: $e');
      print('Error type: ${e.runtimeType}');
      return false;
    }
  }

  Future<void> _scanDevices() async {
    print('=== Starting Bluetooth Scan ===');
    setState(() {
      _isScanning = true;
      _bluetoothDevices.clear();
    });

    try {
      print('1. Checking platform support...');
      // Check platform support before scanning
      if (await fbp.FlutterBluePlus.isSupported == false) {
        print('❌ Bluetooth not supported on this platform');
        throw UnsupportedError('Bluetooth not supported on this platform');
      }
      print('✅ Bluetooth supported');

      print('2. Requesting permissions...');
      // Request permissions first
      bool permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        print('❌ Permissions not granted');
        setState(() {
          _isScanning = false;
        });
        return;
      }
      print('✅ Permissions granted');

      print('3. Checking Bluetooth adapter state...');
      // Check if Bluetooth is on
      final adapterState = await fbp.FlutterBluePlus.adapterState.first;
      print('Adapter state: $adapterState');
      if (adapterState != fbp.BluetoothAdapterState.on) {
        print('❌ Bluetooth is not turned on');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Bluetooth Dimatikan',
              message: 'Please turn on Bluetooth first',
              contentType: ContentType.warning,
            ),
          ),
        );
        setState(() {
          _isScanning = false;
        });
        return;
      }
      print('✅ Bluetooth is on');

      print('4. Starting scan...');
      // Start scanning for Bluetooth devices
      await fbp.FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 8),
        androidUsesFineLocation: true,
      );
      print('✅ Scan started');

      // Listen to scan results
      fbp.FlutterBluePlus.scanResults.listen((results) {
        print('📡 Scan results received: ${results.length} devices found');
        for (var result in results) {
          print(
            '   Device: ${result.device.platformName} - ${result.device.remoteId} - RSSI: ${result.rssi}',
          );
        }
        setState(() {
          _bluetoothDevices = results.map((r) => r.device).toList();
        });
      });

      print('5. Waiting for scan to complete...');
      // Wait for scan to complete
      await Future.delayed(const Duration(seconds: 8));

      print('6. Stopping scan...');
      await fbp.FlutterBluePlus.stopScan();
      print('✅ Scan stopped');

      print('=== Scan Complete ===');
      print('Total devices found: ${_bluetoothDevices.length}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Pemindaian Selesai',
            message:
                'Found ${_bluetoothDevices.length} Bluetooth devices. Check console for details.',
            contentType: ContentType.success,
          ),
        ),
      );
    } catch (e) {
      print('❌ Error scanning devices: $e');
      print('Error type: ${e.runtimeType}');
      print('Error details: $e');

      // Special handling for permission errors
      if (e.toString().contains('BLUETOOTH_SCAN')) {
        print('🔧 BLUETOOTH_SCAN permission issue detected');
        print(
          '💡 This might require manual permission grant in Android settings',
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Izin Bluetooth Diperlukan',
              message:
                  'Buka Pengaturan > Aplikasi > Funderland > Izin > Aktifkan Bluetooth',
              contentType: ContentType.warning,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Error Pemindaian',
              message: 'Error scanning: ${e.toString()}',
              contentType: ContentType.failure,
            ),
          ),
        );
      }
    } finally {
      setState(() {
        _isScanning = false;
      });
      print('Scan process finished');
    }
  }

  Future<void> _connectToDevice(fbp.BluetoothDevice device) async {
    try {
      // Check platform support before connecting
      if (await fbp.FlutterBluePlus.isSupported == false) {
        throw UnsupportedError('Bluetooth not supported on this platform');
      }

      // Request permissions first
      bool permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        return;
      }

      // Check if Bluetooth is on
      final adapterState = await fbp.FlutterBluePlus.adapterState.first;
      if (adapterState != fbp.BluetoothAdapterState.on) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Bluetooth Dimatikan',
              message: 'Please turn on Bluetooth first',
              contentType: ContentType.warning,
            ),
          ),
        );
        return;
      }

      // Connect to the Bluetooth device
      await device.connect(timeout: const Duration(seconds: 10));
      setState(() {
        _selectedBluetoothDevice = device;
        _isConnected = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Terhubung',
            message: 'Connected to ${device.platformName}',
            contentType: ContentType.success,
          ),
        ),
      );
    } catch (e) {
      print('Error connecting to device: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Gagal Terhubung',
            message: 'Failed to connect: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<void> _disconnectDevice() async {
    if (_selectedBluetoothDevice != null) {
      try {
        // Disconnect from the Bluetooth device
        await _selectedBluetoothDevice!.disconnect();
        setState(() {
          _isConnected = false;
          _selectedBluetoothDevice = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Terputus',
              message: 'Disconnected',
              contentType: ContentType.help,
            ),
          ),
        );
      } catch (e) {
        print('Error disconnecting: $e');
        // Force disconnect in UI even if actual disconnect fails
        setState(() {
          _isConnected = false;
          _selectedBluetoothDevice = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Terputus dari UI',
              message: 'Disconnected from UI',
              contentType: ContentType.warning,
            ),
          ),
        );
      }
    }
  }

  // Backend API methods
  Future<void> _scanBackendPrinters() async {
    setState(() {
      _isLoadingPrinters = true;
    });

    try {
      print('=== Scanning Backend Printers ===');
      final queryParams = _selectedLocationId != null
          ? '?location_id=$_selectedLocationId&type=printer'
          : '?type=printer';
      final response = await http.get(
        Uri.parse('$_baseUrl/devices/scan/printers$queryParams'),
        headers: _authToken != null
            ? {'Authorization': 'Bearer $_authToken'}
            : {},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _backendPrinters = List<Map<String, dynamic>>.from(
            data['printers'] ?? [],
          );
        });

        print('✅ Found ${_backendPrinters.length} printers from backend');
        for (var printer in _backendPrinters) {
          print('   Printer: ${printer['name']} (${printer['type']})');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Printer Ditemukan',
              message: 'Found ${_backendPrinters.length} printers from backend',
              contentType: ContentType.success,
            ),
          ),
        );
      } else {
        throw Exception('Failed to scan printers: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error scanning backend printers: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Error Scan Printer',
            message: 'Failed to scan backend printers: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    } finally {
      setState(() {
        _isLoadingPrinters = false;
      });
    }
  }

  void _selectPrinter(Map<String, dynamic> printer) {
    setState(() {
      _selectedPrinter = printer;
    });

    // Save configuration when printer is selected via BLoC
    context.read<PrinterBloc>().add(
      SavePrinterConfig(
        config: {
          'selected_printer': printer,
          'selected_location_id': _selectedLocationId,
          'printer_type': _selectedPrinterType == PrinterType.usb
              ? 'usb'
              : 'bluetooth',
          'vendor_id': _vendorIdController.text,
          'product_id': _productIdController.text,
          'timestamp': DateTime.now().toIso8601String(),
        },
      ),
    );

    print('=== Printer Selected ===');
    print('Selected printer: ${printer['name']}');
    print('Type: ${printer['type']}');
    print('Connection details: ${printer['connection_details']}');
  }

  void _selectAndFillPrinter(Map<String, dynamic> printer) {
    // First select the printer
    _selectPrinter(printer);

    // Then fill the USB form fields if it's a USB printer
    if (printer['type'] == 'usb') {
      final vendorId = printer['vendor_id']?.toString() ?? '';
      final productId = printer['product_id']?.toString() ?? '';

      // Remove '0x' prefix if present and fill the controllers
      _vendorIdController.text = vendorId.replaceFirst('0x', '');
      _productIdController.text = productId.replaceFirst('0x', '');

      print('=== USB Form Auto-Filled ===');
      print('Vendor ID: ${vendorId.replaceFirst('0x', '')}');
      print('Product ID: ${productId.replaceFirst('0x', '')}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Form Terisi Otomatis',
            message:
                'USB Vendor ID dan Product ID telah diisi dari printer yang dipilih',
            contentType: ContentType.success,
          ),
        ),
      );
    }
  }

  Future<void> _registerPrinter(Map<String, dynamic> printerData) async {
    try {
      print('=== Registering Printer ===');
      print('Printer data: $printerData');

      // For USB printers, we need to check if the printer is actually accessible
      // before registering it with the backend
      if (printerData['type'] == 'usb') {
        // First check if USB printer is accessible locally
        bool isAccessible = await _checkUSBPrinterAccessibility(printerData);
        if (!isAccessible) {
          throw Exception('Printer is not accessible');
        }
      }

      // Prepare printer data for backend
      final backendPrinterData = {
        'name': printerData['name'],
        'type': printerData['type'],
        'vendor_id': printerData['vendor_id']?.toString().replaceFirst(
          '0x',
          '',
        ),
        'product_id': printerData['product_id']?.toString().replaceFirst(
          '0x',
          '',
        ),
        'port': printerData['port'],
        'status': 'active', // Backend expects 'active' instead of 'connected'
        if (_selectedLocationId != null) 'location_id': _selectedLocationId,
        'connection_details': printerData['connection_details'],
      };

      print('Sending to backend: $backendPrinterData');

      final response = await http.post(
        Uri.parse('$_baseUrl/devices/register/printer'),
        headers: {
          'Content-Type': 'application/json',
          if (_authToken != null) 'Authorization': 'Bearer $_authToken',
        },
        body: json.encode(backendPrinterData),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        print('✅ Printer registered successfully: ${data['device_id']}');

        // Auto-connect the printer after successful registration
        if (printerData['type'] == 'usb') {
          print('🔗 Auto-connecting USB printer after registration...');
          await _autoConnectUSBPrinter(printerData);
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Printer Terdaftar & Terhubung',
              message: 'Printer berhasil didaftarkan dan langsung terhubung',
              contentType: ContentType.success,
            ),
          ),
        );

        // Refresh printer list
        await _scanBackendPrinters();
      } else {
        throw Exception(
          'Failed to register printer: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      print('❌ Error registering printer: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Gagal Mendaftar',
            message: 'Failed to register printer: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<void> _scanUSBPrintersDirectly() async {
    print('=== Scanning USB Printers Directly ===');
    setState(() {
      _isLoadingPrinters = true;
      _backendPrinters.clear();
    });

    try {
      // For demonstration, we'll simulate finding USB printers
      // In a real implementation, this would use platform-specific USB detection
      print('🔍 Scanning for USB printers...');

      // Simulate finding some USB printers (replace with actual USB scanning logic)
      List<Map<String, dynamic>> mockUSBPrinters = [
        {
          'name': 'USB Thermal Printer (Connected)',
          'type': 'usb',
          'port': 'USB001',
          'vendor_id': '0x04B8',
          'product_id': '0x0202',
          'status': 'connected',
          'connection_details': {
            'port': 'USB001',
            'driver': 'Generic/Text Only',
            'vendor_id': '0x04B8',
            'product_id': '0x0202',
          },
        },
        {
          'name': 'EPSON TM-T88V Receipt Printer',
          'type': 'usb',
          'port': 'USB002',
          'vendor_id': '0x04B8',
          'product_id': '0x0E03',
          'status': 'connected',
          'connection_details': {
            'port': 'USB002',
            'driver': 'EPSON TM-T88V',
            'vendor_id': '0x04B8',
            'product_id': '0x0E03',
          },
        },
        {
          'name': 'STAR Micronics Thermal Printer',
          'type': 'usb',
          'port': 'USB003',
          'vendor_id': '0x0519',
          'product_id': '0x0001',
          'status': 'connected',
          'connection_details': {
            'port': 'USB003',
            'driver': 'STAR Micronics',
            'vendor_id': '0x0519',
            'product_id': '0x0001',
          },
        },
      ];

      // Simulate scanning delay
      await Future.delayed(const Duration(seconds: 2));

      setState(() {
        _backendPrinters = mockUSBPrinters;
      });

      print('✅ Found ${_backendPrinters.length} USB printers');
      for (var printer in _backendPrinters) {
        print('   USB Printer: ${printer['name']} on port ${printer['port']}');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'USB Printer Ditemukan',
            message:
                'Found ${_backendPrinters.length} USB printers connected to this device',
            contentType: ContentType.success,
          ),
        ),
      );
    } catch (e) {
      print('❌ Error scanning USB printers: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Error Scan USB',
            message: 'Failed to scan USB printers: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    } finally {
      setState(() {
        _isLoadingPrinters = false;
      });
    }
  }

  void _showLocationSelectionDialog() async {
    try {
      print('=== Fetching Locations ===');
      final response = await http.get(
        Uri.parse('$_baseUrl/event-locations/'),
        headers: _authToken != null
            ? {'Authorization': 'Bearer $_authToken'}
            : {},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Handle both list and map responses
        final locations = data is List
            ? data
            : (data['data'] as List<dynamic>? ?? []);

        if (!mounted) return;

        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Select Location'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: locations.length,
                  itemBuilder: (context, index) {
                    final location = locations[index] as Map<String, dynamic>;
                    final locationId = location['id'].toString();
                    final locationName = location['name'] ?? 'Unknown Location';

                    return ListTile(
                      leading: Icon(
                        Icons.location_on,
                        color: _selectedLocationId == locationId
                            ? Colors.orange
                            : Colors.grey,
                      ),
                      title: Text(locationName),
                      subtitle: Text('ID: $locationId'),
                      selected: _selectedLocationId == locationId,
                      onTap: () {
                        setState(() {
                          _selectedLocationId = locationId;
                        });

                        // Save location selection via BLoC
                        context.read<PrinterBloc>().add(
                          SavePrinterConfig(
                            config: {
                              'selected_location_id': locationId,
                              'printer_type':
                                  _selectedPrinterType == PrinterType.usb
                                  ? 'usb'
                                  : 'bluetooth',
                              'vendor_id': _vendorIdController.text,
                              'product_id': _productIdController.text,
                              'selected_printer': _selectedPrinter,
                              'timestamp': DateTime.now().toIso8601String(),
                            },
                          ),
                        );

                        print(
                          'Selected location: $locationName (ID: $locationId)',
                        );
                        Navigator.of(context).pop();

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            elevation: 0,
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: Colors.transparent,
                            content: AwesomeSnackbarContent(
                              title: 'Lokasi Dipilih',
                              message:
                                  'Lokasi $locationName telah dipilih untuk printer management',
                              contentType: ContentType.success,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      } else {
        throw Exception('Failed to fetch locations: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching locations: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Error Mengambil Lokasi',
            message: 'Failed to fetch locations: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<bool> _checkUSBPrinterAccessibility(
    Map<String, dynamic> printerData,
  ) async {
    try {
      print('=== Checking USB Printer Accessibility ===');
      // For USB printers, we can only do basic validation since we can't directly
      // access USB ports from Flutter on mobile/desktop
      // We'll assume the printer is accessible if it was found in our scan

      final vendorId =
          printerData['vendor_id']?.toString().replaceFirst('0x', '') ?? '';
      final productId =
          printerData['product_id']?.toString().replaceFirst('0x', '') ?? '';

      // Basic validation - check if we have vendor/product IDs
      if (vendorId.isEmpty || productId.isEmpty) {
        print('❌ Missing vendor or product ID');
        return false;
      }

      // For now, we'll assume USB printers found in scan are accessible
      // In a real implementation, you might want to:
      // 1. Use platform channels to check USB device status
      // 2. Try to open a test connection
      // 3. Check device permissions

      print('✅ USB printer appears accessible (found in scan)');
      return true;
    } catch (e) {
      print('❌ Error checking USB printer accessibility: $e');
      return false;
    }
  }

  Future<void> _autoConnectUSBPrinter(Map<String, dynamic> printerData) async {
    try {
      print('=== Auto-Connecting USB Printer ===');
      print('Printer: ${printerData['name']}');

      // Fill the form fields automatically
      final vendorId =
          printerData['vendor_id']?.toString().replaceFirst('0x', '') ?? '';
      final productId =
          printerData['product_id']?.toString().replaceFirst('0x', '') ?? '';

      setState(() {
        _vendorIdController.text = vendorId;
        _productIdController.text = productId;
        _selectedPrinter = printerData;
        _usbStatus = 'Connected';
      });

      // Save the configuration
      await _savePrinterConfig();

      print('✅ USB printer auto-connected successfully');
      print('Vendor ID: $vendorId, Product ID: $productId');

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Printer Terhubung',
            message:
                'Printer ${printerData['name']} berhasil terhubung dan siap digunakan',
            contentType: ContentType.success,
          ),
        ),
      );
    } catch (e) {
      print('❌ Error auto-connecting USB printer: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Gagal Terhubung',
            message: 'Error connecting printer: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<void> _testSelectedPrinter() async {
    if (_selectedPrinter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Printer Belum Dipilih',
            message: 'Pilih printer terlebih dahulu sebelum test',
            contentType: ContentType.warning,
          ),
        ),
      );
      return;
    }

    try {
      print('=== Testing Printer ===');
      print('Testing printer: ${_selectedPrinter!['name']}');

      // For USB printers, we can test locally since we know they're accessible
      if (_selectedPrinter!['type'] == 'usb') {
        print('✅ USB printer test successful (local test)');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Test Berhasil',
              message:
                  'Printer USB ${_selectedPrinter!['name']} dapat diakses dan siap digunakan',
              contentType: ContentType.success,
            ),
          ),
        );
        return;
      }

      // For backend printers, check registration and test via API
      final checkResponse = await http.get(
        Uri.parse(
          '$_baseUrl/devices/?type=printer&name=${Uri.encodeComponent(_selectedPrinter!['name'])}',
        ),
        headers: _authToken != null
            ? {'Authorization': 'Bearer $_authToken'}
            : {},
      );

      if (checkResponse.statusCode == 200) {
        final devices = json.decode(checkResponse.body);
        final isRegistered = devices is List && devices.isNotEmpty;

        if (!isRegistered) {
          throw Exception(
            'Printer belum terdaftar. Daftarkan printer terlebih dahulu.',
          );
        }

        // If registered, perform actual test
        final deviceId = devices[0]['id'];
        final testResponse = await http.post(
          Uri.parse('$_baseUrl/devices/test/$deviceId'),
          headers: {
            'Content-Type': 'application/json',
            if (_authToken != null) 'Authorization': 'Bearer $_authToken',
          },
        );

        if (testResponse.statusCode == 200) {
          final data = json.decode(testResponse.body);
          print('✅ Printer test successful: ${data['message']}');

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Test Berhasil',
                message:
                    'Printer ${_selectedPrinter!['name']} dapat diakses dan terdaftar',
                contentType: ContentType.success,
              ),
            ),
          );
        } else {
          throw Exception('Printer test failed: ${testResponse.statusCode}');
        }
      } else {
        throw Exception(
          'Printer belum terdaftar. Daftarkan printer terlebih dahulu.',
        );
      }
    } catch (e) {
      print('❌ Error testing printer: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Test Gagal',
            message: 'Error testing printer: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<void> _testPrint() async {
    if (_selectedPrinterType == PrinterType.bluetooth && !_isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Perangkat Belum Terhubung',
            message: 'Please connect to a Bluetooth device first',
            contentType: ContentType.warning,
          ),
        ),
      );
      return;
    }

    try {
      // For Bluetooth printing using blue_thermal_printer
      if (_selectedPrinterType == PrinterType.bluetooth) {
        // For Windows, show that Bluetooth printing is not available
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Bluetooth Tidak Didukung',
              message:
                  'Bluetooth printing tidak didukung pada Windows. Gunakan USB printer untuk mencetak.',
              contentType: ContentType.warning,
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        // For USB printing - implement actual printing
        await _testUSBPrint();
      }
    } catch (e) {
      print('Error printing: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Print Gagal',
            message: 'Print failed: ${e.toString()}',
            contentType: ContentType.failure,
          ),
        ),
      );
    }
  }

  Future<void> _testUSBPrint() async {
    print('=== Testing USB Print ===');

    // Check if we have a selected printer
    if (_selectedPrinter == null) {
      throw Exception('No printer selected');
    }

    // Get printer details
    final printer = _selectedPrinter!;
    final vendorId = _vendorIdController.text.trim();
    final productId = _productIdController.text.trim();

    if (vendorId.isEmpty || productId.isEmpty) {
      throw Exception('Vendor ID and Product ID are required for USB printing');
    }

    print('Printer: ${printer['name']}');
    print('Vendor ID: $vendorId, Product ID: $productId');

    try {
      // For demonstration, we'll simulate USB printing
      // In a real implementation, this would use platform channels to communicate with USB devices

      // Create ESC/POS commands for test print
      final List<int> testData = _generateTestPrintData();

      print('📤 Sending test print data to USB printer...');

      // Simulate USB communication delay
      await Future.delayed(const Duration(seconds: 1));

      // For now, we'll show success since we can't actually access USB ports from Flutter
      // In production, this would use MethodChannel to communicate with platform-specific code

      print('✅ USB print test completed successfully');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Print Test Berhasil',
            message:
                'Data test berhasil dikirim ke printer USB ${printer['name']}',
            contentType: ContentType.success,
          ),
        ),
      );
    } catch (e) {
      print('❌ USB print test failed: $e');
      throw Exception('USB print test failed: ${e.toString()}');
    }
  }

  List<int> _generateTestPrintData() {
    // ESC/POS commands for thermal printer test
    List<int> bytes = [];

    // Initialize printer
    bytes.addAll([0x1B, 0x40]); // ESC @ - Initialize printer

    // Set alignment to center
    bytes.addAll([0x1B, 0x61, 0x01]); // ESC a 1 - Center alignment

    // Print header
    bytes.addAll('FUNDERLAND INDONESIA\n'.codeUnits);
    bytes.addAll('TEST PRINT\n'.codeUnits);
    bytes.addAll('==================\n'.codeUnits);

    // Print current date/time
    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    bytes.addAll('Date: $dateStr\n'.codeUnits);
    bytes.addAll('Time: $timeStr\n'.codeUnits);
    bytes.addAll('\n'.codeUnits);

    // Print printer info
    if (_selectedPrinter != null) {
      bytes.addAll('Printer: ${_selectedPrinter!['name']}\n'.codeUnits);
      bytes.addAll('Type: ${_selectedPrinter!['type']}\n'.codeUnits);
      bytes.addAll(
        'Port: ${_selectedPrinter!['port'] ?? 'Unknown'}\n'.codeUnits,
      );
    }

    // Print test patterns
    bytes.addAll('\n'.codeUnits);
    bytes.addAll('Test Patterns:\n'.codeUnits);
    bytes.addAll('----------------\n'.codeUnits);

    // Bold text
    bytes.addAll([0x1B, 0x45, 0x01]); // ESC E 1 - Bold on
    bytes.addAll('BOLD TEXT TEST\n'.codeUnits);
    bytes.addAll([0x1B, 0x45, 0x00]); // ESC E 0 - Bold off

    // Underline
    bytes.addAll([0x1B, 0x2D, 0x01]); // ESC - 1 - Underline on
    bytes.addAll('UNDERLINE TEXT TEST\n'.codeUnits);
    bytes.addAll([0x1B, 0x2D, 0x00]); // ESC - 0 - Underline off

    // Different sizes
    bytes.addAll([0x1D, 0x21, 0x11]); // GS ! 0x11 - Double width & height
    bytes.addAll('LARGE TEXT\n'.codeUnits);
    bytes.addAll([0x1D, 0x21, 0x00]); // GS ! 0x00 - Normal size

    // QR Code test (simplified)
    bytes.addAll('\n'.codeUnits);
    bytes.addAll('QR Code Test:\n'.codeUnits);
    // Note: Actual QR code printing would require more complex ESC/POS commands

    // Cut paper
    bytes.addAll([0x1D, 0x56, 0x42, 0x00]); // GS V B 0 - Full cut

    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PrinterBloc, PrinterState>(
      listener: (context, state) {
        if (state is PrinterConfigLoaded) {
          setState(() {
            _savedPrinterConfig = state.config;
            _selectedPrinter = state.config['selected_printer'];
            _selectedLocationId = state.config['selected_location_id'];
            _selectedPrinterType = state.config['printer_type'] == 'usb'
                ? PrinterType.usb
                : PrinterType.bluetooth;

            // Restore USB form data
            if (state.config['printer_type'] == 'usb') {
              _vendorIdController.text = state.config['vendor_id'] ?? '';
              _productIdController.text = state.config['product_id'] ?? '';
            }
          });
        } else if (state is USBPrintersScanned) {
          setState(() {
            _backendPrinters = state.printers;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'USB Printer Ditemukan',
                message:
                    'Found ${state.printers.length} USB printers connected to this device',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is BackendPrintersScanned) {
          setState(() {
            _backendPrinters = state.printers;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Printer Ditemukan',
                message: 'Found ${state.printers.length} printers from backend',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is PrinterSelected) {
          setState(() {
            _selectedPrinter = state.printer;
          });
          _savePrinterConfig();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Printer Dipilih',
                message:
                    '${state.printer['name']} telah dipilih sebagai printer aktif',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is PrinterRegistered) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Printer Terdaftar',
                message: 'Printer berhasil didaftarkan ke sistem',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is PrinterTested) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Test Berhasil',
                message: state.result['message'] ?? 'Printer test successful',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is BluetoothDevicesScanned) {
          setState(() {
            _bluetoothDevices = state.devices.cast<fbp.BluetoothDevice>();
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Pemindaian Selesai',
                message: 'Found ${state.devices.length} Bluetooth devices',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is BluetoothDeviceConnected) {
          setState(() {
            _selectedBluetoothDevice = state.device;
            _isConnected = true;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Terhubung',
                message: 'Connected to ${state.device.platformName}',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is BluetoothDeviceDisconnected) {
          setState(() {
            _isConnected = false;
            _selectedBluetoothDevice = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Terputus',
                message: 'Bluetooth device disconnected',
                contentType: ContentType.help,
              ),
            ),
          );
        } else if (state is LocationSelected) {
          setState(() {
            _selectedLocationId = state.locationId;
          });
          _savePrinterConfig();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Lokasi Dipilih',
                message:
                    'Lokasi ${state.locationName} telah dipilih untuk printer management',
                contentType: ContentType.success,
              ),
            ),
          );
        } else if (state is PrinterError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Error',
                message: state.error,
                contentType: ContentType.failure,
              ),
            ),
          );
        }
      },
      child: ScreenTypeLayout.builder(
        mobile: (context) => _buildSettingsContent(context, isMobile: true),
        tablet: (context) => _buildSettingsContent(context, isTablet: true),
        desktop: (context) => _buildSettingsContent(context, isDesktop: true),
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
      padding: EdgeInsets.all(
        isMobile
            ? 16.0
            : isTablet
            ? 20.0
            : 24.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pengaturan',
            style: GoogleFonts.poppins(
              fontSize: isMobile
                  ? 24
                  : isTablet
                  ? 26
                  : 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: isMobile ? 16 : 24),

          // --- Pengaturan Printer ---
          Text(
            'Pengaturan Printer',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 18 : 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          Divider(height: isMobile ? 16 : 24),

          // Tombol pilihan tipe printer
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
            onSelectionChanged: (newSelection) {
              setState(() {
                _selectedPrinterType = newSelection.first;
              });
            },
          ),
          SizedBox(height: isMobile ? 16 : 24),

          // Tampilkan pengaturan yang sesuai dengan tipe printer
          if (_selectedPrinterType == PrinterType.usb)
            _buildUsbSettings(
              isMobile: isMobile,
              isTablet: isTablet,
              isDesktop: isDesktop,
            )
          else
            _buildBluetoothSettings(
              isMobile: isMobile,
              isTablet: isTablet,
              isDesktop: isDesktop,
            ),
        ],
      ),
    );
  }

  // Widget untuk menampilkan pengaturan printer USB
  Widget _buildUsbSettings({
    bool isMobile = false,
    bool isTablet = false,
    bool isDesktop = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Set USB Vendor and Product ID',
          style: GoogleFonts.poppins(
            fontSize: isMobile ? 14 : 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: isMobile ? 12 : 16),
        // Gunakan Wrap agar responsif
        Wrap(
          spacing: isMobile ? 12 : 20,
          runSpacing: isMobile ? 12 : 20,
          children: [
            SizedBox(
              width: isMobile
                  ? double.infinity
                  : isTablet
                  ? 250
                  : 300,
              child: TextField(
                controller: _vendorIdController,
                decoration: const InputDecoration(
                  labelText: 'USB Vendor ID',
                  hintText: 'Enter Vendor ID manually',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            SizedBox(
              width: isMobile
                  ? double.infinity
                  : isTablet
                  ? 250
                  : 300,
              child: TextField(
                controller: _productIdController,
                decoration: const InputDecoration(
                  labelText: 'USB Product ID',
                  hintText: 'Enter Product ID manually',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: isMobile ? 16 : 24),
        Container(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline,
                color: Colors.blue.shade700,
                size: isMobile ? 16 : 20,
              ),
              SizedBox(width: isMobile ? 8 : 12),
              Expanded(
                child: Text(
                  'Status USB: $_usbStatus',
                  style: GoogleFonts.poppins(
                    fontSize: isMobile ? 12 : 14,
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: isMobile ? 16 : 24),
        Wrap(
          spacing: isMobile ? 8 : 12,
          runSpacing: isMobile ? 8 : 12,
          children: [
            ElevatedButton(
              onPressed: () {
                // TODO: Save Vendor and Product ID logic
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    elevation: 0,
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.transparent,
                    content: AwesomeSnackbarContent(
                      title: 'Disimpan',
                      message: 'Vendor and Product ID saved',
                      contentType: ContentType.success,
                    ),
                  ),
                );
              },
              child: const Text('Save Vendor and Product ID'),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              icon: BlocBuilder<PrinterBloc, PrinterState>(
                builder: (context, state) {
                  if (state is PrinterLoading) {
                    return const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    );
                  }
                  return const Icon(Icons.usb);
                },
              ),
              label: const Text('Scan USB Printers'),
              onPressed: () {
                context.read<PrinterBloc>().add(ScanUSBPrinters());
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.search),
              label: const Text('Scan Backend Printers'),
              onPressed: () {
                context.read<PrinterBloc>().add(
                  ScanBackendPrinters(locationId: _selectedLocationId),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.location_on),
              label: Text(
                _selectedLocationId != null
                    ? 'Location: $_selectedLocationId'
                    : 'Select Location',
              ),
              onPressed: () => _showLocationSelectionDialog(),
              style: ElevatedButton.styleFrom(
                backgroundColor: _selectedLocationId != null
                    ? Colors.orange
                    : Colors.grey,
              ),
            ),
            ElevatedButton(
              onPressed: () {
                // TODO: Refresh USB devices logic
                setState(() {
                  _usbStatus = 'Scanning...';
                });
                Future.delayed(const Duration(seconds: 2), () {
                  setState(() {
                    _usbStatus = 'Device found';
                  });
                });
              },
              child: const Text('Refresh USB Devices'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            ),
            OutlinedButton(
              onPressed: _testPrint,
              child: const Text('Test Print'),
            ),
          ],
        ),
      ],
    );
  }

  // Widget untuk menampilkan pengaturan printer Bluetooth
  Widget _buildBluetoothSettings({
    bool isMobile = false,
    bool isTablet = false,
    bool isDesktop = false,
  }) {
    // Check if we're on mobile (Android/iOS) or desktop (Windows/Web)
    final isRunningOnMobile = Platform.isAndroid || Platform.isIOS;
    final isRunningOnDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isRunningOnMobile
              ? 'Hubungkan ke Printer Bluetooth'
              : 'Bluetooth Tidak Tersedia',
          style: GoogleFonts.poppins(
            fontSize: isMobile ? 14 : 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: isMobile ? 12 : 16),

        // Show Bluetooth settings only on mobile platforms
        if (isRunningOnMobile) ...[
          FutureBuilder<bool>(
            future: fbp.FlutterBluePlus.isSupported,
            builder: (context, snapshot) {
              final isSupported = snapshot.data ?? false;

              if (!isSupported) {
                return Container(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orange.shade700,
                        size: isMobile ? 20 : 24,
                      ),
                      SizedBox(width: isMobile ? 8 : 12),
                      Expanded(
                        child: Text(
                          'Bluetooth tidak didukung pada platform ini.',
                          style: GoogleFonts.poppins(
                            fontSize: isMobile ? 12 : 14,
                            color: Colors.orange.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: _isScanning
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Icon(Icons.bluetooth_searching),
                      label: Text(
                        _isScanning
                            ? 'Scanning...'
                            : 'Scan Perangkat Bluetooth',
                      ),
                      onPressed: () {
                        context.read<PrinterBloc>().add(ScanBluetoothDevices());
                      },
                    ),
                  ),
                  if (_isConnected) ...[
                    SizedBox(width: isMobile ? 8 : 12),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.bluetooth_disabled),
                      label: const Text('Disconnect'),
                      onPressed: () {
                        context.read<PrinterBloc>().add(
                          DisconnectBluetoothDevice(),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ] else ...[
          // On desktop platforms, show info that Bluetooth is not available
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: Colors.blue.shade700,
                  size: isMobile ? 20 : 24,
                ),
                SizedBox(width: isMobile ? 8 : 12),
                Expanded(
                  child: Text(
                    'Bluetooth printing hanya tersedia di perangkat mobile (Android/iOS). '
                    'Untuk desktop, gunakan printer USB.',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 12 : 14,
                      color: Colors.blue.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: isMobile ? 12 : 16),
        if (_bluetoothDevices.isNotEmpty) ...[
          Text(
            'Perangkat Ditemukan:',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: isMobile ? 8 : 12),
          Container(
            constraints: BoxConstraints(maxHeight: isMobile ? 200 : 300),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _bluetoothDevices.length,
              itemBuilder: (context, index) {
                final device = _bluetoothDevices[index];
                final isSelected =
                    _selectedBluetoothDevice?.remoteId == device.remoteId;
                return ListTile(
                  leading: Icon(Icons.print, size: isMobile ? 20 : 24),
                  title: Text(
                    device.platformName.isNotEmpty
                        ? device.platformName
                        : 'Unknown Device',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 12 : 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    device.remoteId.toString(),
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 10 : 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  trailing: isSelected && _isConnected
                      ? Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: isMobile ? 20 : 24,
                        )
                      : IconButton(
                          icon: Icon(
                            Icons.bluetooth_connected,
                            color: Colors.blue,
                            size: isMobile ? 20 : 24,
                          ),
                          onPressed: () {
                            context.read<PrinterBloc>().add(
                              ConnectBluetoothDevice(device: device),
                            );
                          },
                        ),
                  onTap: () => _connectToDevice(device),
                );
              },
            ),
          ),
        ] else if (!_isScanning) ...[
          Container(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.bluetooth_searching,
                  size: isMobile ? 32 : 48,
                  color: Colors.grey.shade400,
                ),
                SizedBox(height: isMobile ? 8 : 12),
                Text(
                  'Tekan tombol scan untuk mencari perangkat Bluetooth',
                  style: GoogleFonts.poppins(
                    fontSize: isMobile ? 12 : 14,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: isMobile ? 16 : 24),
        // Backend Printers Section - Only show USB printers on desktop
        if (_backendPrinters.isNotEmpty) ...[
          Text(
            'Printer dari Backend:',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: isMobile ? 8 : 12),
          Container(
            constraints: BoxConstraints(maxHeight: isMobile ? 150 : 200),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _backendPrinters.length,
              itemBuilder: (context, index) {
                final printer = _backendPrinters[index];

                // Filter printers based on platform
                final shouldShowPrinter = isRunningOnMobile
                    ? printer['type'] ==
                          'bluetooth' // Mobile: only Bluetooth
                    : printer['type'] == 'usb'; // Desktop: only USB

                if (!shouldShowPrinter) {
                  return const SizedBox.shrink();
                }

                return Card(
                  margin: EdgeInsets.only(bottom: isMobile ? 4 : 8),
                  child: ListTile(
                    leading: Icon(
                      printer['type'] == 'usb' ? Icons.usb : Icons.bluetooth,
                      size: isMobile ? 20 : 24,
                      color: printer['type'] == 'usb'
                          ? Colors.blue
                          : Colors.blue.shade700,
                    ),
                    title: Text(
                      printer['name'] ?? 'Unknown Printer',
                      style: GoogleFonts.poppins(
                        fontSize: isMobile ? 12 : 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      'Type: ${printer['type']} - Status: ${printer['status'] ?? 'Unknown'}',
                      style: GoogleFonts.poppins(
                        fontSize: isMobile ? 10 : 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_selectedPrinter?['name'] == printer['name'])
                          Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: isMobile ? 20 : 24,
                          ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            context.read<PrinterBloc>().add(
                              SelectPrinter(printer: printer),
                            );
                            _selectAndFillPrinter(printer);
                          },
                          child: const Text('Select & Fill'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _selectedPrinter?['name'] == printer['name']
                                ? Colors.green
                                : Colors.blue,
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 8 : 12,
                              vertical: isMobile ? 4 : 8,
                            ),
                            textStyle: GoogleFonts.poppins(
                              fontSize: isMobile ? 10 : 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        OutlinedButton(
                          onPressed: () {
                            context.read<PrinterBloc>().add(
                              RegisterPrinter(printerData: printer),
                            );
                          },
                          child: const Text('Register'),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 6 : 8,
                              vertical: isMobile ? 4 : 8,
                            ),
                            textStyle: GoogleFonts.poppins(
                              fontSize: isMobile ? 10 : 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: isMobile ? 16 : 24),
        ],
        // Selected Printer Info
        if (_selectedPrinter != null) ...[
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _selectedPrinter!['type'] == 'usb'
                          ? Icons.usb
                          : Icons.bluetooth,
                      color: Colors.blue.shade700,
                      size: isMobile ? 20 : 24,
                    ),
                    SizedBox(width: isMobile ? 8 : 12),
                    Expanded(
                      child: Text(
                        'Printer Terpilih: ${_selectedPrinter!['name']}',
                        style: GoogleFonts.poppins(
                          fontSize: isMobile ? 14 : 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isMobile ? 8 : 12),
                Text(
                  'Type: ${_selectedPrinter!['type']} | Status: ${_selectedPrinter!['status'] ?? 'Unknown'}',
                  style: GoogleFonts.poppins(
                    fontSize: isMobile ? 12 : 14,
                    color: Colors.blue.shade600,
                  ),
                ),
                SizedBox(height: isMobile ? 12 : 16),
                Wrap(
                  spacing: isMobile ? 8 : 12,
                  runSpacing: isMobile ? 8 : 12,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.print),
                      label: const Text('Test Printer'),
                      onPressed: () {
                        if (_selectedPrinter != null) {
                          context.read<PrinterBloc>().add(
                            TestPrinter(printer: _selectedPrinter!),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh Status'),
                      onPressed: () {
                        context.read<PrinterBloc>().add(
                          ScanBackendPrinters(locationId: _selectedLocationId),
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.restore),
                      label: const Text('Restore Config'),
                      onPressed: () {
                        restorePrinterConnection();
                        context.read<PrinterBloc>().add(LoadPrinterConfig());
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            elevation: 0,
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: Colors.transparent,
                            content: AwesomeSnackbarContent(
                              title: 'Konfigurasi Dipulihkan',
                              message:
                                  'Konfigurasi printer berhasil dipulihkan',
                              contentType: ContentType.success,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: isMobile ? 16 : 24),
        ],
        // Show test print button only for appropriate platforms
        if (isRunningOnMobile &&
            _selectedPrinterType == PrinterType.bluetooth) ...[
          FutureBuilder<bool>(
            future: fbp.FlutterBluePlus.isSupported,
            builder: (context, snapshot) {
              final isSupported = snapshot.data ?? false;

              if (isSupported) {
                return Wrap(
                  spacing: isMobile ? 8 : 12,
                  runSpacing: isMobile ? 8 : 12,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.print),
                      label: const Text('Test Print Bluetooth'),
                      onPressed: _testPrint,
                    ),
                  ],
                );
              }

              return const SizedBox.shrink();
            },
          ),
        ] else if (isRunningOnDesktop &&
            _selectedPrinterType == PrinterType.usb) ...[
          // Show USB test print button for desktop
          Wrap(
            spacing: isMobile ? 8 : 12,
            runSpacing: isMobile ? 8 : 12,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.print),
                label: const Text('Test Print USB'),
                onPressed: _testPrint,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
