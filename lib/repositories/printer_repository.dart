// lib/repositories/printer_repository.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

import 'package:funderland_indonesia/api/api_client.dart';

// models untuk Bloc/UI
import 'package:funderland_indonesia/models/agents.dart';
import 'package:funderland_indonesia/models/agent_printer.dart';

class PrinterRepository {
  final ApiClient apiClient;
  PrinterRepository({required this.apiClient});

  // ===== Local Windows Agent =====
  static String _agentOrigin = 'http://127.0.0.1:9109';

  static void setAgentUrl(String url) => _agentOrigin = _normalizeBase(url);
  static String getAgentUrl() => _agentOrigin;

  // ===== Printnode-mini (VPS) =====
  static String _miniBase = 'https://funderlandindonesia.com/printnode-mini';

  static void setMiniBase(String url) => _miniBase = _normalizeBase(url);
  static String getMiniBase() => _miniBase;

  bool get _isDesktopWindows {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows;
  }

  // ===== cache (biar printJob tidak scan ulang terus) =====
  List<AgentPrinter>? _cachedBackendPrinters;
  int _cachedPrintersAt = 0; // epoch seconds
  static const int _cacheTtlSeconds = 15;

  // ===================== HELPERS =====================
  static String _normalizeBase(String input) {
    var url = input.trim();
    if (url.isEmpty) return url;
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  static int _toInt0(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? 0;
    return 0;
  }

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return {};
  }

  static Map<String, dynamic> _safeJson(dynamic raw) {
    try {
      if (raw is String && raw.trim().isNotEmpty) {
        final v = json.decode(raw);
        if (v is Map) return Map<String, dynamic>.from(v);
      } else if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return {};
  }

  static DateTime? _epochToDateTime(dynamic v) {
    final n = _toInt0(v);
    if (n <= 0) return null;
    final isMillis = n > 1000000000000;
    final ms = isMillis ? n : (n * 1000);
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  }

  Future<http.Response> _get(
    Uri uri, {
    Duration timeout = const Duration(seconds: 12),
    Map<String, String>? headers,
  }) {
    return http.get(uri, headers: headers).timeout(timeout);
  }

  Future<http.Response> _postJson(
    Uri uri, {
    required Map<String, dynamic> body,
    Duration timeout = const Duration(seconds: 25),
    Map<String, String>? headers,
  }) {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (headers != null) h.addAll(headers);

    return http.post(uri, headers: h, body: jsonEncode(body)).timeout(timeout);
  }

  Map<String, dynamic> _decodeMapOrThrow(http.Response res, String context) {
    dynamic decoded;
    try {
      decoded = json.decode(res.body);
    } catch (_) {
      throw Exception('$context invalid json: ${res.body}');
    }
    if (decoded is! Map) {
      throw Exception('$context invalid response (not object): ${res.body}');
    }
    return Map<String, dynamic>.from(decoded);
  }

  // ===================== AGENTS (MODEL) =====================
  /// Backend response:
  /// { "ok": true, "agents": [ {..., online:true} ] }
  Future<List<AgentItem>> fetchAgents({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final uri = Uri.parse('$_miniBase/agents');
    final res = await _get(uri, timeout: timeout);

    if (res.statusCode != 200) {
      throw Exception('Backend agents error ${res.statusCode}: ${res.body}');
    }

    final decoded = _decodeMapOrThrow(res, 'Backend agents');
    final raw = decoded['agents'];
    if (raw is! List) return const <AgentItem>[];

    final out = <AgentItem>[];

    for (final e in raw) {
      if (e is! Map) continue;

      final m = Map<String, dynamic>.from(e);

      // normalize + enrich: last_seen_dt (optional)
      final lastSeen = _toInt0(m['last_seen']);
      final lastSeenDt = _epochToDateTime(lastSeen);

      if (lastSeenDt != null) {
        m['last_seen_dt'] = lastSeenDt.toIso8601String();
      }

      // AgentItem.fromJson harus bisa handle key sesuai @JsonKey(name:'agent_id')
      final a = AgentItem.fromJson(m);
      if ((a.agentId).trim().isEmpty) continue;
      out.add(a);
    }

    // sort: online dulu, lalu last_seen desc
    out.sort((a, b) {
      final ao = a.online ? 1 : 0;
      final bo = b.online ? 1 : 0;
      if (ao != bo) return bo.compareTo(ao);
      return b.lastSeen.compareTo(a.lastSeen);
    });

    debugPrint("[PrinterRepository] agents parsed: ${out.length}");
    return out;
  }

  // ===================== PRINTERS (MODEL) =====================
  /// Ambil backend printers sebagai List<AgentPrinter>.
  /// (Untuk UI pilih printer & printJob)
  Future<List<AgentPrinter>> fetchBackendPrinters({
    String? locationId,
    bool useCache = true,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (useCache &&
        _cachedBackendPrinters != null &&
        (now - _cachedPrintersAt) <= _cacheTtlSeconds) {
      return _cachedBackendPrinters!;
    }

    final maps = await _scanBackendPrintersMaps(locationId: locationId);

    final printers = maps.map((e) {
      final m = Map<String, dynamic>.from(e);

      // Normalisasi id (AgentPrinter biasanya butuh id int)
      m['id'] ??= m['device_id'] ?? m['printer_id'];
      m['printer_id'] ??= m['id'];

      // Normalisasi name
      m['name'] ??=
          m['display_name'] ?? m['displayName'] ?? m['printer_key'] ?? '';

      // Field optional biar gak null (tergantung model AgentPrinter kamu)
      m['description'] ??= '';
      m['state'] ??= (m['status'] ?? '').toString();
      m['computer_id'] ??= 0;
      m['create_timestamp'] ??= 0;

      // Ensure agent_id & printer_key exist
      m['agent_id'] ??= m['agentId'] ?? '';
      m['printer_key'] ??= m['printerKey'] ?? '';

      return AgentPrinter.fromJson(m);
    }).toList();

    _cachedBackendPrinters = printers;
    _cachedPrintersAt = now;

    debugPrint(
      "[PrinterRepository] backend printers models: ${printers.length}",
    );
    return printers;
  }

  // ================= USB STATUS (LOCAL AGENT) =================
  Future<Map<String, dynamic>> getUsbPrinterStatus({
    required String printerName,
  }) async {
    final name = printerName.trim();
    if (name.isEmpty) throw Exception('Printer name kosong');

    final encoded = Uri.encodeComponent(name);
    final uri = Uri.parse('$_agentOrigin/printers/$encoded/status');

    final res = await _get(uri);
    if (res.statusCode != 200) {
      throw Exception('Agent status error ${res.statusCode}: ${res.body}');
    }
    return _decodeMapOrThrow(res, 'Agent status');
  }

  // ================= BACKEND STATUS (VPS printnode-mini) =================
  Future<Map<String, dynamic>> getPrinterStatus(dynamic deviceId) async {
    final idStr = (deviceId ?? '').toString().trim();
    if (idStr.isEmpty) throw Exception('deviceId kosong');

    final uri = Uri.parse('$_miniBase/printers/$idStr/status');
    final res = await _get(uri);

    if (res.statusCode != 200) {
      throw Exception('Backend status error ${res.statusCode}: ${res.body}');
    }
    return _decodeMapOrThrow(res, 'Backend status');
  }

  // ================= SCAN USB PRINTERS (MAPS, LOW-LEVEL) =================
  Future<List<Map<String, dynamic>>> scanUSBPrinters({
    String? locationId,
  }) async {
    if (_isDesktopWindows) {
      final uri = Uri.parse('$_agentOrigin/printers');
      final res = await _get(uri);

      if (res.statusCode != 200) {
        throw Exception('Agent printers error ${res.statusCode}: ${res.body}');
      }

      dynamic decoded;
      try {
        decoded = json.decode(res.body);
      } catch (_) {
        throw Exception('Agent printers invalid json: ${res.body}');
      }

      if (decoded is! List) return const <Map<String, dynamic>>[];

      return decoded.whereType<Map>().map((e) {
        final m = Map<String, dynamic>.from(e);

        final name = (m['name'] ?? m['display_name'] ?? '').toString().trim();
        final pk = (m['printer_key'] ?? '').toString().trim();

        final meta = (m['meta'] is Map)
            ? _asMap(m['meta'])
            : (m['meta'] is String
                  ? _safeJson(m['meta'])
                  : <String, dynamic>{});

        return <String, dynamic>{
          'type': 'usb',
          'name': name.isNotEmpty ? name : (pk.isNotEmpty ? pk : '-'),
          'display_name': name.isNotEmpty ? name : '-',
          'printer_key': pk,
          'meta': meta,
          'registered': false,
          'status': 'LOCAL',
          if (locationId != null) 'location_id': locationId,
        };
      }).toList();
    }

    debugPrint(
      "[PrinterRepository] scanUSBPrinters (non-windows) -> fallback backend",
    );
    return _scanBackendPrintersMaps(locationId: locationId);
  }

  // ================= BACKEND PRINTERS (MAPS, LOW-LEVEL) =================
  Future<List<Map<String, dynamic>>> _scanBackendPrintersMaps({
    String? locationId,
  }) async {
    final uri = Uri.parse('$_miniBase/printers');
    final res = await _get(uri);

    if (res.statusCode != 200) {
      throw Exception('Backend printers error ${res.statusCode}: ${res.body}');
    }

    final decoded = _decodeMapOrThrow(res, 'Backend printers');
    final raw = decoded['printers'];
    if (raw is! List) return const <Map<String, dynamic>>[];

    final out = <Map<String, dynamic>>[];

    for (final e in raw) {
      if (e is! Map) continue;
      final m = Map<String, dynamic>.from(e);

      final idInt = _toInt0(m['id']);
      final displayName =
          (m['display_name'] ?? m['displayName'] ?? m['name'] ?? '')
              .toString()
              .trim();
      final printerKey = (m['printer_key'] ?? m['printerKey'] ?? '')
          .toString()
          .trim();
      final agentId = (m['agent_id'] ?? m['agentId'] ?? '').toString().trim();

      final apiKeyFromServer = (m['api_key'] ?? m['apiKey'] ?? '')
          .toString()
          .trim();
      final apiKeyShow = apiKeyFromServer.isNotEmpty
          ? apiKeyFromServer
          : (printerKey.isNotEmpty ? printerKey : 'ID:$idInt');

      final meta = (m['meta'] is Map)
          ? _asMap(m['meta'])
          : (m['meta'] is String ? _safeJson(m['meta']) : <String, dynamic>{});

      out.add(<String, dynamic>{
        'type': 'backend',
        'id': idInt,
        'device_id': idInt,
        'agent_id': agentId,
        'printer_key': printerKey,
        'api_key': apiKeyShow,
        'name': displayName.isNotEmpty
            ? displayName
            : (printerKey.isNotEmpty ? printerKey : '-'),
        'display_name': displayName.isNotEmpty ? displayName : '-',
        'meta': meta,
        'registered': true,
        'status': 'AVAILABLE',
        if (locationId != null) 'location_id': locationId,
      });
    }

    debugPrint("[PrinterRepository] backend printers parsed: ${out.length}");
    return out;
  }

  // ================= REGISTER PRINTER (NOP) =================
  Future<Map<String, dynamic>> registerPrinter({
    required Map<String, dynamic> printerData,
    String? locationId,
  }) async {
    return {
      "ok": true,
      "message": "Register handled by printnode-mini/agent (skip).",
      "data": printerData,
    };
  }

  // ================= TEST PRINTER =================
  Future<Map<String, dynamic>> testPrinter(Map<String, dynamic> printer) async {
    final type = (printer['type'] ?? '').toString().toLowerCase();

    // 1) USB (Windows desktop app) -> local agent /printers/<name>/test
    if (type == 'usb' && _isDesktopWindows) {
      final name = (printer['name'] ?? printer['display_name'] ?? '')
          .toString()
          .trim();
      if (name.isEmpty) throw Exception('Printer name kosong (USB)');

      final encoded = Uri.encodeComponent(name);
      final uri = Uri.parse('$_agentOrigin/printers/$encoded/test');

      final res = await _postJson(
        uri,
        body: const {},
        timeout: const Duration(seconds: 20),
      );
      if (res.statusCode != 200) {
        throw Exception('Agent test error ${res.statusCode}: ${res.body}');
      }
      return _decodeMapOrThrow(res, 'Agent test');
    }

    // 2) BACKEND -> VPS printnode-mini /printers/<id>/test
    final id = (printer['device_id'] ?? printer['id']).toString().trim();
    if (id.isEmpty) throw Exception('device_id kosong (Backend)');

    final uri = Uri.parse('$_miniBase/printers/$id/test');
    final res = await _postJson(
      uri,
      body: const {},
      timeout: const Duration(seconds: 25),
    );
    if (res.statusCode != 200) {
      throw Exception('Backend test error ${res.statusCode}: ${res.body}');
    }
    return _decodeMapOrThrow(res, 'Backend test');
  }

  // ================= PRINT JOB (SERVER /jobs) =================
  /// printerId: id dari AgentPrinter (int)
  Future<Map<String, dynamic>> printJob({
    required int printerId,
    required String content,
    String? title,
  }) async {
    // pakai cache supaya cepat
    final printers = await fetchBackendPrinters(useCache: true);
    final target = printers.where((p) => p.id == printerId).toList();

    if (target.isEmpty) {
      // fallback: scan ulang tanpa cache
      final printers2 = await fetchBackendPrinters(useCache: false);
      final target2 = printers2.where((p) => p.id == printerId).toList();
      if (target2.isEmpty) {
        throw Exception('Printer id=$printerId tidak ditemukan di backend.');
      }
      return _printJobToServer(target2.first, content: content, title: title);
    }

    return _printJobToServer(target.first, content: content, title: title);
  }

  Future<Map<String, dynamic>> _printJobToServer(
    AgentPrinter printer, {
    required String content,
    String? title,
  }) async {
    // Ambil map dari model tanpa tergantung field/getter
    Map<String, dynamic> pm = {};
    try {
      final dyn = printer as dynamic;
      final v = dyn.toJson();
      if (v is Map) pm = Map<String, dynamic>.from(v);
    } catch (_) {
      pm = {};
    }

    // Cari agent_id + printer_key dari berbagai kemungkinan key
    final agentId =
        (pm['agent_id'] ?? pm['agentId'] ?? pm['agentID'] ?? pm['agent'] ?? '')
            .toString()
            .trim();

    final printerKey =
        (pm['printer_key'] ??
                pm['printerKey'] ??
                pm['printerKEY'] ??
                pm['api_key'] ??
                pm['apiKey'] ??
                '')
            .toString()
            .trim();

    if (agentId.isEmpty || printerKey.isEmpty) {
      throw Exception(
        'Printer tidak valid: agent_id/printer_key kosong. '
        'Cek mapping AgentPrinter.toJson(): ${jsonEncode(pm)}',
      );
    }

    final uri = Uri.parse('$_miniBase/jobs');

    final body = {
      "agent_id": agentId,
      "printer_key": printerKey,
      "title": title ?? "Funderland Print",
      "type": "text",
      "payload": content,
    };

    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'X-Server-Key': 'FUNDERLAND-SERVER-2026-SECRET-ROTATED',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode != 200) {
      throw Exception('Backend print error ${res.statusCode}: ${res.body}');
    }

    final decoded = json.decode(res.body);
    if (decoded is! Map) throw Exception('Invalid backend print response');
    return Map<String, dynamic>.from(decoded);
  }
}
