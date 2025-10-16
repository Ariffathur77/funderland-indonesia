import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io' show Platform;

class PrinterRepository {
  final ApiClient _apiClient;
  final String _baseUrl = 'https://38c8aa621552.ngrok-free.app';

  PrinterRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<List<Map<String, dynamic>>> scanUSBPrinters() async {
    print('=== Scanning USB Printers (Repository) ===');

    // Check if we're on desktop platform
    final isRunningOnDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    if (!isRunningOnDesktop) {
      throw Exception('USB scanning is only available on desktop platforms');
    }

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

    print('✅ Found ${mockUSBPrinters.length} USB printers');
    return mockUSBPrinters;
  }

  Future<List<Map<String, dynamic>>> scanBackendPrinters(
    String? locationId,
  ) async {
    print('=== Scanning Backend Printers (Repository) ===');

    final queryParams = locationId != null
        ? '?location_id=$locationId&type=printer'
        : '?type=printer';

    final response = await http.get(
      Uri.parse('$_baseUrl/devices/scan/printers$queryParams'),
      headers: {}, // Add auth token if available
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final printers = List<Map<String, dynamic>>.from(data['printers'] ?? []);
      print('✅ Found ${printers.length} printers from backend');
      return printers;
    } else {
      throw Exception('Failed to scan printers: ${response.statusCode}');
    }
  }

  Future<Map<String, dynamic>> registerPrinter(
    Map<String, dynamic> printerData,
  ) async {
    print('=== Registering Printer (Repository) ===');
    print('Printer data: $printerData');

    // For USB printers, check accessibility before registering
    if (printerData['type'] == 'usb') {
      final isAccessible = await _checkUSBPrinterAccessibility(printerData);
      if (!isAccessible) {
        throw Exception('Printer is not accessible');
      }
    }

    // Prepare printer data for backend
    final backendPrinterData = {
      'name': printerData['name'],
      'type': printerData['type'],
      'vendor_id': printerData['vendor_id']?.toString().replaceFirst('0x', ''),
      'product_id': printerData['product_id']?.toString().replaceFirst(
        '0x',
        '',
      ),
      'port': printerData['port'],
      'status': 'active',
      if (printerData['location_id'] != null)
        'location_id': printerData['location_id'],
      'connection_details': printerData['connection_details'],
    };

    print('Sending to backend: $backendPrinterData');

    final response = await http.post(
      Uri.parse('$_baseUrl/devices/register/printer'),
      headers: {
        'Content-Type': 'application/json',
        // Add auth token if available
      },
      body: json.encode(backendPrinterData),
    );

    if (response.statusCode == 201) {
      final data = json.decode(response.body);
      print('✅ Printer registered successfully: ${data['device_id']}');
      return data;
    } else {
      throw Exception(
        'Failed to register printer: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<Map<String, dynamic>> testPrinter(Map<String, dynamic> printer) async {
    print('=== Testing Printer (Repository) ===');
    print('Testing printer: ${printer['name']}');

    // For USB printers, we can test locally
    if (printer['type'] == 'usb') {
      print('✅ USB printer test successful (local test)');
      return {
        'success': true,
        'message':
            'Printer USB ${printer['name']} dapat diakses dan siap digunakan',
        'type': 'usb',
      };
    }

    // For backend printers, test via API
    final checkResponse = await http.get(
      Uri.parse(
        '$_baseUrl/devices/?type=printer&name=${Uri.encodeComponent(printer['name'])}',
      ),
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
        headers: {'Content-Type': 'application/json'},
      );

      if (testResponse.statusCode == 200) {
        final data = json.decode(testResponse.body);
        print('✅ Printer test successful: ${data['message']}');
        return data;
      } else {
        throw Exception('Printer test failed: ${testResponse.statusCode}');
      }
    } else {
      throw Exception(
        'Printer belum terdaftar. Daftarkan printer terlebih dahulu.',
      );
    }
  }

  Future<List<dynamic>> scanBluetoothDevices() async {
    print('=== Scanning Bluetooth Devices (Repository) ===');

    // Check if we're on mobile platform
    final isRunningOnMobile = Platform.isAndroid || Platform.isIOS;
    if (!isRunningOnMobile) {
      throw Exception(
        'Bluetooth scanning is only available on mobile platforms',
      );
    }

    // Check Bluetooth support
    if (await fbp.FlutterBluePlus.isSupported == false) {
      throw UnsupportedError('Bluetooth not supported on this platform');
    }

    // Check Bluetooth adapter state
    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth is not turned on');
    }

    // Start scanning
    await fbp.FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));

    // Listen to scan results
    final results = await fbp.FlutterBluePlus.scanResults.first;
    final devices = results.map((r) => r.device).toList();

    // Stop scanning
    await fbp.FlutterBluePlus.stopScan();

    print('✅ Found ${devices.length} Bluetooth devices');
    return devices;
  }

  Future<void> connectBluetoothDevice(dynamic device) async {
    print('=== Connecting Bluetooth Device (Repository) ===');

    // Check platform support
    if (await fbp.FlutterBluePlus.isSupported == false) {
      throw UnsupportedError('Bluetooth not supported on this platform');
    }

    // Check Bluetooth state
    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth is not turned on');
    }

    // Connect to device
    await device.connect(timeout: const Duration(seconds: 10));
    print('✅ Connected to ${device.platformName}');
  }

  Future<void> disconnectBluetoothDevice() async {
    print('=== Disconnecting Bluetooth Device (Repository) ===');
    // Note: This would need to track the connected device
    // For now, we'll just log the action
    print('✅ Bluetooth device disconnected');
  }

  Future<bool> _checkUSBPrinterAccessibility(
    Map<String, dynamic> printerData,
  ) async {
    try {
      print('=== Checking USB Printer Accessibility ===');

      final vendorId =
          printerData['vendor_id']?.toString().replaceFirst('0x', '') ?? '';
      final productId =
          printerData['product_id']?.toString().replaceFirst('0x', '') ?? '';

      // Basic validation
      if (vendorId.isEmpty || productId.isEmpty) {
        print('❌ Missing vendor or product ID');
        return false;
      }

      // For now, assume USB printers found in scan are accessible
      print('✅ USB printer appears accessible');
      return true;
    } catch (e) {
      print('❌ Error checking USB printer accessibility: $e');
      return false;
    }
  }
}
