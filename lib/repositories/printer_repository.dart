// lib/repositories/printer_repository.dart
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:funderland_indonesia/api/api_client.dart';

class PrinterRepository {
  final ApiClient apiClient;
  PrinterRepository({required this.apiClient});

  bool get _isMobile {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  String _norm(dynamic v) => (v ?? '').toString().trim().toLowerCase();

  bool _isNotSupportedMessage(String msg) {
    final m = msg.toLowerCase();
    return m.contains('not supported') ||
        m.contains('bukan windows') ||
        m.contains('server ini bukan windows') ||
        m.contains('scan printer') && m.contains('tidak tersedia') ||
        m.contains('tidak didukung') && m.contains('platform');
  }

  List<Map<String, dynamic>> _extractList(dynamic resp) {
    dynamic d = resp;

    if (resp is Map<String, dynamic>) {
      d = resp['data'];

      if (d is Map) {
        final items = d['items'];
        if (items is List) d = items;
      }
    }

    if (d is List) {
      return d
          .where((e) => e is Map)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }

  Map<String, dynamic> _extractMap(dynamic resp) {
    dynamic d = resp;
    if (resp is Map<String, dynamic>) d = resp['data'] ?? resp;
    if (d is Map) return Map<String, dynamic>.from(d);
    return <String, dynamic>{};
  }

  int? _toIntOrNull(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  // =========================
  // fetch all devices (registered)
  // =========================
  Future<List<Map<String, dynamic>>> fetchDevices({String? locationId}) async {
    dynamic resp;
    try {
      resp = await apiClient.get(
        '/devices',
        queryParameters: (locationId != null && locationId.isNotEmpty)
            ? {'location_id': locationId}
            : null,
        useCustomerToken: false,
      );
    } catch (_) {
      resp = await apiClient.get(
        '/devices/',
        queryParameters: (locationId != null && locationId.isNotEmpty)
            ? {'location_id': locationId}
            : null,
        useCustomerToken: false,
      );
    }

    return _extractList(resp);
  }

  Map<String, dynamic>? _findMatchedDevice(
    Map<String, dynamic> scannedPrinter,
    List<Map<String, dynamic>> devices,
  ) {
    final pName = _norm(scannedPrinter['name']);
    final pPort = _norm(scannedPrinter['port_name'] ?? scannedPrinter['port']);
    final pDriver = _norm(scannedPrinter['driver']);

    for (final d in devices) {
      final dName = _norm(d['name']);
      final dKey = _norm(d['api_key']);
      final meta = (d['meta'] is Map)
          ? Map<String, dynamic>.from(d['meta'])
          : <String, dynamic>{};
      final dPort = _norm(meta['port_name'] ?? meta['port']);
      final dDriver = _norm(meta['driver']);

      final nameMatch = pName.isNotEmpty && dName == pName;
      final portMatch = pPort.isNotEmpty && (dPort == pPort);
      final driverMatch = pDriver.isNotEmpty && (dDriver == pDriver);
      final apiKeyPrefixMatch =
          pName.isNotEmpty && dKey.isNotEmpty && dKey.startsWith(pName);

      if (nameMatch || portMatch || driverMatch || apiKeyPrefixMatch) {
        return d;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _annotateRegistered(
    List<Map<String, dynamic>> scanned,
    List<Map<String, dynamic>> devices,
  ) {
    return scanned.map((p) {
      final printer = Map<String, dynamic>.from(p);
      final matched = _findMatchedDevice(printer, devices);

      if (matched != null) {
        printer['registered'] = true;
        printer['device'] = matched;
        printer['device_id'] = matched['id'] ?? matched['device_id'];
        printer['api_key'] = matched['api_key'];
      } else {
        printer['registered'] = false;
      }
      return printer;
    }).toList();
  }

  // ✅ backend scan (server-side)
  // FIX: jika server linux / not supported -> return [] (jangan throw)
  Future<List<Map<String, dynamic>>> scanBackendPrinters({
    String? locationId,
  }) async {
    dynamic resp;
    try {
      resp = await apiClient.get(
        '/devices/scan/printers',
        queryParameters: (locationId != null && locationId.isNotEmpty)
            ? {'location_id': locationId}
            : null,
        useCustomerToken: false,
      );
    } on ApiException catch (e) {
      final msg = e.message.toString();
      if (_isNotSupportedMessage(msg)) {
        // VPS linux / platform tidak mendukung scan -> normal, return kosong
        final devices = await fetchDevices(locationId: locationId);
        return _annotateRegistered(<Map<String, dynamic>>[], devices);
      }
      rethrow;
    } catch (e) {
      // fallback: treat as empty only if message indicates not supported
      final msg = e.toString();
      if (_isNotSupportedMessage(msg)) {
        final devices = await fetchDevices(locationId: locationId);
        return _annotateRegistered(<Map<String, dynamic>>[], devices);
      }
      rethrow;
    }

    final scanned = _extractList(resp);

    // kalau backend balikin list berisi {"error": "...not supported..."} -> buang
    final cleaned = scanned.where((p) {
      final err = p['error']?.toString() ?? '';
      return err.trim().isEmpty || !_isNotSupportedMessage(err);
    }).toList();

    final devices = await fetchDevices(locationId: locationId);
    return _annotateRegistered(cleaned, devices);
  }

  // ✅ scan USB = scan backend + filter usb
  Future<List<Map<String, dynamic>>> scanUSBPrinters({
    String? locationId,
  }) async {
    final list = await scanBackendPrinters(locationId: locationId);
    return list.where((p) => _norm(p['type']) == 'usb').toList();
  }

  Future<Map<String, dynamic>> registerPrinter({
    required Map<String, dynamic> printerData,
    String? locationId,
  }) async {
    final name = (printerData['name'] ?? '').toString().trim();
    if (name.isEmpty) {
      throw Exception('printer_name kosong dari hasil scan');
    }

    final portName = (printerData['port_name'] ?? printerData['port'] ?? '')
        .toString()
        .trim();

    final mode = (printerData['mode'] ?? 'windows_spooler').toString().trim();

    final body = <String, dynamic>{
      'printer_name': name,
      'mode': mode,
      if (portName.isNotEmpty) 'port_name': portName,
      if (locationId != null && locationId.isNotEmpty)
        'location_id': locationId,
    };

    final resp = await apiClient.post(
      '/devices/printers/register',
      useCustomerToken: false,
      body: body,
    );

    final m = _extractMap(resp);
    if (m['device'] is Map) return Map<String, dynamic>.from(m['device']);
    return m;
  }

  Future<Map<String, dynamic>> getPrinterStatus(int deviceId) async {
    final candidates = <String>[
      '/devices/printers/$deviceId/status',
      '/devices/$deviceId/printer-status',
      '/devices/$deviceId/printer-status/',
    ];

    Object? lastErr;

    for (final path in candidates) {
      try {
        final resp = await apiClient.get(path, useCustomerToken: false);
        final m = _extractMap(resp);

        final statusCode = (m['status_code'] ?? '').toString().trim();
        final offline = m['offline'] == true;
        final paperOut = m['paper_out'] == true;
        final paused = m['paused'] == true;
        final msg = (m['message'] ?? m['hint'] ?? '').toString().trim();
        final presenceMethod = (m['presence_method'] ?? '').toString().trim();

        if (statusCode.isNotEmpty || offline || paperOut || paused) {
          String hint = msg;
          if (hint.isEmpty) {
            if (paperOut) {
              hint = 'Kertas habis / tidak ada kertas.';
            } else if (offline) {
              hint = 'Printer tidak terhubung / offline.';
            } else if (paused) {
              hint = 'Printer sedang pause.';
            } else if (statusCode == 'OK') {
              hint = 'Printer siap / normal.';
            } else {
              hint = 'Status printer: $statusCode';
            }
          }

          if (presenceMethod == 'NoPNPMapping' &&
              !offline &&
              !paperOut &&
              !paused) {
            final testSuccess = await checkPrinterConnection(deviceId);
            if (!testSuccess) {
              return {
                ...m,
                'paper': 'OFFLINE',
                'disconnected': true,
                'hint': 'Printer tidak dapat diakses. Periksa kabel USB.',
                'presence_method': presenceMethod,
              };
            }
          }

          return {
            ...m,
            'paper': statusCode.isNotEmpty
                ? statusCode
                : (offline ? 'OFFLINE' : 'UNKNOWN'),
            'hint': hint,
            'presence_method': presenceMethod,
          };
        }

        final paperStatus =
            (m['paper'] ?? m['paper_status'] ?? m['status'] ?? 'UNKNOWN')
                .toString();
        final flags = m['flags'];
        String hint = msg;
        String finalPaperStatus = paperStatus;

        if (flags is List) {
          if (flags.contains('ERROR')) {
            hint = 'Printer error detected. $hint'.trim();
            finalPaperStatus = 'ERROR';
          }
        }

        return {
          ...m,
          'paper': finalPaperStatus,
          'hint': hint,
          'presence_method': presenceMethod,
        };
      } catch (e) {
        lastErr = e;
        if (e is ApiException && e.statusCode != 404) rethrow;
      }
    }

    return {
      'paper': 'OFFLINE',
      'hint':
          'Printer tidak dapat diakses. Periksa kabel USB dan pastikan printer menyala.',
      'error': lastErr?.toString() ?? 'All status endpoints failed',
      'disconnected': true,
      'presence_method': 'NoPNPMapping',
    };
  }

  Future<Map<String, dynamic>> testPrinter(Map<String, dynamic> printer) async {
    final id = printer['device_id'] ?? printer['id'];
    final deviceId = _toIntOrNull(id);
    if (deviceId == null) {
      throw Exception('Printer belum punya device_id. Register dulu.');
    }

    final postCandidates = <String>[
      '/devices/$deviceId/print-test',
      '/devices/printers/$deviceId/print-test',
    ];

    final getCandidates = <String>['/devices/printers/$deviceId/test'];

    for (final path in postCandidates) {
      try {
        final resp = await apiClient.post(
          path,
          useCustomerToken: false,
          body: {},
        );
        final m = _extractMap(resp);
        return m.isNotEmpty ? m : {'message': 'OK'};
      } catch (e) {
        if (e is ApiException && e.statusCode != 404) rethrow;
      }
    }

    for (final path in getCandidates) {
      try {
        final resp = await apiClient.get(path, useCustomerToken: false);
        final m = _extractMap(resp);
        return m.isNotEmpty ? m : {'message': 'OK'};
      } catch (e) {
        if (e is ApiException && e.statusCode != 404) rethrow;
      }
    }

    throw Exception(
      'Endpoint test printer tidak ditemukan. Sudah coba: '
      '${[...postCandidates, ...getCandidates].join(", ")}',
    );
  }

  Future<Map<String, dynamic>> resolveDeviceByApiKey(String apiKey) async {
    dynamic resp;
    try {
      resp = await apiClient.get('/devices', useCustomerToken: false);
    } catch (_) {
      resp = await apiClient.get('/devices/', useCustomerToken: false);
    }

    final devices = _extractList(resp);
    final key = apiKey.trim().toUpperCase();

    final found = devices.firstWhere(
      (d) => (d['api_key'] ?? '').toString().trim().toUpperCase() == key,
      orElse: () => <String, dynamic>{},
    );

    if (found.isEmpty) throw Exception('Device api_key=$key tidak ditemukan');
    return found;
  }

  Future<bool> checkPrinterConnection(int deviceId) async {
    try {
      final r = await testPrinter({'device_id': deviceId});
      final jobId = r['job_id'];
      final bytes = (r['bytes_written'] is num)
          ? (r['bytes_written'] as num).toInt()
          : 0;

      if (jobId != null) return bytes > 0;
      return true;
    } catch (_) {
      return false;
    }
  }

  // =========================
  // Bluetooth (Mobile only)
  // =========================
  Future<List<dynamic>> scanBluetoothDevices() async {
    if (!_isMobile) throw Exception('Bluetooth scanning hanya Android/iOS');

    if (await fbp.FlutterBluePlus.isSupported == false) {
      throw UnsupportedError('Bluetooth tidak didukung');
    }

    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth belum dinyalakan');
    }

    await fbp.FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    final results = await fbp.FlutterBluePlus.scanResults.first;
    final devices = results.map((r) => r.device).toList();
    await fbp.FlutterBluePlus.stopScan();
    return devices;
  }

  Future<void> connectBluetoothDevice(dynamic device) async {
    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth belum dinyalakan');
    }
    await device.connect(timeout: const Duration(seconds: 10));
  }

  Future<void> disconnectBluetoothDevice() async {}
}
