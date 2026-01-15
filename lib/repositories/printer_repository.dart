// lib/repositories/printer_repository.dart
import 'dart:io' show Platform;
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:funderland_indonesia/api/api_client.dart';

class PrinterRepository {
  final ApiClient apiClient;
  PrinterRepository({required this.apiClient});

  List<Map<String, dynamic>> _extractList(dynamic resp) {
    dynamic d = resp;

    if (resp is Map<String, dynamic>) {
      d = resp['data'];

      // support: {data:{items:[...]}}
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
  // NEW: fetch all devices (registered)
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

  String _norm(dynamic v) => (v ?? '').toString().trim().toLowerCase();

  // Heuristik matching: name, port_name, driver, atau api_key prefix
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
      // kalau backend kamu simpan meta port/driver, coba ambil juga:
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

  // ✅ backend scan
  Future<List<Map<String, dynamic>>> scanBackendPrinters({
    String? locationId,
  }) async {
    final resp = await apiClient.get(
      '/devices/scan/printers',
      queryParameters: (locationId != null && locationId.isNotEmpty)
          ? {'location_id': locationId}
          : null,
      useCustomerToken: false,
    );

    final scanned = _extractList(resp);
    final devices = await fetchDevices(locationId: locationId);
    return _annotateRegistered(scanned, devices);
  }

  // ✅ scan USB = scan backend + filter usb + annotate already done
  Future<List<Map<String, dynamic>>> scanUSBPrinters({
    String? locationId,
  }) async {
    final list = await scanBackendPrinters(locationId: locationId);
    return list.where((p) => _norm(p['type']) == 'usb').toList();
  }

  // ✅ register scan-register (sudah cocok dengan backend kamu)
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

    // mode windows spooler untuk Canon/Windows, sesuaikan kalau backend kamu beda
    final mode = (printerData['mode'] ?? 'windows_spooler').toString().trim();

    final body = <String, dynamic>{
      'printer_name': name,
      'mode': mode,
      if (portName.isNotEmpty) 'port_name': portName,
      if (locationId != null && locationId.isNotEmpty)
        'location_id': locationId,
    };

    // endpoint register yang benar
    final resp = await apiClient.post(
      '/devices/printers/register',
      useCustomerToken: false,
      body: body,
    );

    final m = _extractMap(resp);

    // dukung beberapa format balikan:
    // {data:{device:{...}}} atau {data:{...device...}} atau {...device...}
    if (m['device'] is Map) return Map<String, dynamic>.from(m['device']);
    return m;
  }

  Future<Map<String, dynamic>> getPrinterStatus(int deviceId) async {
    final candidates = <String>[
      '/devices/printers/$deviceId/status', // ✅ alias yang kamu pakai di UI
      '/devices/$deviceId/printer-status', // ✅ endpoint utama lama/baru
      '/devices/$deviceId/printer-status/', // optional
    ];

    Object? lastErr;

    for (final path in candidates) {
      try {
        final resp = await apiClient.get(path, useCustomerToken: false);
        final m = _extractMap(resp);

        // =========================
        // ✅ FORMAT BARU (disarankan)
        // =========================
        final statusCode = (m['status_code'] ?? '').toString().trim();
        final offline = m['offline'] == true;
        final paperOut = m['paper_out'] == true;
        final paused = m['paused'] == true;
        final msg = (m['message'] ?? m['hint'] ?? '').toString().trim();
        final presenceMethod = (m['presence_method'] ?? '').toString().trim();

        if (statusCode.isNotEmpty || offline || paperOut || paused) {
          // bikin hint manusia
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

          // Untuk thermal printer dengan NoPNPMapping, lakukan test print untuk konfirmasi
          if (presenceMethod == 'NoPNPMapping' &&
              !offline &&
              !paperOut &&
              !paused) {
            bool testSuccess = await checkPrinterConnection(deviceId);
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

          // supaya UI kamu tetap pakai key "paper"
          return {
            ...m,
            'paper': statusCode.isNotEmpty
                ? statusCode
                : (offline ? 'OFFLINE' : 'UNKNOWN'),
            'hint': hint,
            'presence_method': presenceMethod,
          };
        }

        // =========================
        // fallback format lama
        // =========================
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
          // Add more flag checks if needed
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

    // ✅ urutan penting: POST yang beneran print, baru GET alias
    final postCandidates = <String>[
      '/devices/$deviceId/print-test', // ✅ endpoint utama di backend kamu
      '/devices/printers/$deviceId/print-test', // optional
    ];

    final getCandidates = <String>[
      '/devices/printers/$deviceId/test', // ✅ alias GET
    ];

    // 1) coba POST dulu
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

    // 2) fallback GET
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

  // ✅ Check printer connection using test print as primary indicator
  Future<bool> checkPrinterConnection(int deviceId) async {
    try {
      final r = await testPrinter({'device_id': deviceId});
      final jobId = r['job_id'];
      final bytes = (r['bytes_written'] is num)
          ? (r['bytes_written'] as num).toInt()
          : 0;

      // kalau backend kamu tidak mengembalikan job_id, cukup anggap OK kalau status 200
      if (jobId != null) return bytes > 0;
      return true;
    } catch (_) {
      return false;
    }
  }

  // Bluetooth tetap...
  Future<List<dynamic>> scanBluetoothDevices() async {
    final isMobile = Platform.isAndroid || Platform.isIOS;
    if (!isMobile) throw Exception('Bluetooth scanning hanya Android/iOS');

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
    if (await fbp.FlutterBluePlus.isSupported == false) {}
    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth belum dinyalakan');
    }
    await device.connect(timeout: const Duration(seconds: 10));
  }

  Future<void> disconnectBluetoothDevice() async {}
}
