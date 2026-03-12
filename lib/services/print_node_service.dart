import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:funderland_indonesia/models/agents.dart';
import 'package:funderland_indonesia/models/outlet_mapping.dart';
import 'package:funderland_indonesia/models/print_request.dart';
import 'package:funderland_indonesia/models/printers_by_agent.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service untuk PrintNode API
/// - localhost:9110 = PrintNode Mini (agents & printers)
/// - localhost:8000 = Backend API (outlet mapping & print operations)
class PrintNodeService {
  // PrintNode Mini (agents & printers)
  // Untuk VPS: gunakan reverse proxy nginx
  // Contoh: 'https://itmsmartsafety.biz.id/printnode' (tanpa port)
  //
  // Setup nginx reverse proxy:
  // location /printnode/ {
  //   proxy_pass http://printnode:9110/;
  // }
  static const String printNodeBase = 'https://itmsmartsafety.biz.id/printnode';

  // New Print API (agent info & printers)
  static const String printApiBase = 'https://print.itmsmartsafety.biz.id';

  // Key untuk menyimpan agent key di SharedPreferences
  static const String agentKeyPrefsKey = 'printnode_agent_key';

  // Backend API (outlet mapping & print)
  static const String backendBase = 'http://localhost:8000';

  static const String apiVersion = '/api/v1';

  /// Timeout untuk request
  static const Duration timeout = Duration(seconds: 30);

  /// Get agent key dari SharedPreferences
  static Future<String> getAgentKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(agentKeyPrefsKey) ?? '';
  }

  /// Simpan agent key ke SharedPreferences
  static Future<void> setAgentKey(String agentKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(agentKeyPrefsKey, agentKey);
    debugPrint('[PrintNode] Agent key saved: $agentKey');
  }

  // ================= HELPER: Cek koneksi lokal =================

  /// Test koneksi ke PrintNode Mini
  static Future<bool> testConnection() async {
    try {
      final res = await http
          .get(Uri.parse('$printNodeBase/agents'))
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Dapatkan nama hostname PC ini (dari sistem lokal)
  /// Untuk Windows: menggunakan environment variable COMPUTERNAME
  static Future<String> getLocalHostname() async {
    try {
      // Untuk Windows, coba gunakan environment variable
      final computerName = Platform.environment['COMPUTERNAME'];
      if (computerName != null && computerName.isNotEmpty) {
        debugPrint(
          '[PrintNode] Local hostname from COMPUTERNAME: $computerName',
        );
        return computerName;
      }

      // Fallback: coba panggil endpoint /hostname jika ada
      final res = await http
          .get(Uri.parse('$printNodeBase/hostname'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return data['hostname'] ?? 'unknown';
      }
    } catch (e) {
      debugPrint('[PrintNode] Error getting hostname: $e');
    }
    return 'unknown';
  }

  // ================= PRINTNODE MINI (localhost:9110) =================

  /// Ambil semua agent (PC Kasir)
  /// GET /agents
  Future<AgentsResponse> fetchAgents() async {
    try {
      final res = await http
          .get(Uri.parse('$printNodeBase/agents'))
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        // Debug: Print semua agent yang ditemukan
        debugPrint('[PrintNode] Agents response: $data');

        return AgentsResponse.fromJson(data);
      } else {
        throw Exception('Failed to fetch agents: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('[PrintNode] Error fetching agents: $e');
      throw Exception('Error fetching agents: $e');
    }
  }

  /// Ambil semua printer
  /// GET /printers
  Future<Map<String, dynamic>> fetchAllPrinters() async {
    try {
      final res = await http
          .get(Uri.parse('$printNodeBase/printers'))
          .timeout(timeout);

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      } else {
        throw Exception('Failed to fetch printers: ${res.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching printers: $e');
    }
  }

  /// Ambil printer per agent
  /// GET /agents/{agent_id}/printers
  Future<Map<String, dynamic>> fetchPrintersByAgent(String agentId) async {
    try {
      final res = await http
          .get(Uri.parse('$printNodeBase/agents/$agentId/printers'))
          .timeout(timeout);

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      } else {
        throw Exception(
          'Failed to fetch printers for agent: ${res.statusCode}',
        );
      }
    } catch (e) {
      throw Exception('Error fetching printers by agent: $e');
    }
  }

  /// Ambil semua printer dikelompokkan per agent (PC)
  /// GET /printers/by-agent
  /// Ini akan mengambil semua agent dan printer, lalu kita filter di Flutter
  Future<PrintersByAgentResponse> fetchPrintersByAgentGrouped() async {
    try {
      final res = await http
          .get(Uri.parse('$printNodeBase/printers/by-agent'))
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('[PrintNode] Printers by agent response: $data');
        return PrintersByAgentResponse.fromJson(data);
      } else {
        throw Exception('Failed to fetch printers by agent: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('[PrintNode] Error fetching printers by agent: $e');
      throw Exception('Error fetching printers by agent: $e');
    }
  }

  /// Ambil printer untuk PC ini (berdasarkan X-Agent-Key)
  /// GET /printers/me
  /// Endpoint ini otomatis mengembalikan printer PC yang sedang aktif
  Future<Map<String, dynamic>> fetchMyPrinters() async {
    try {
      // Get agent key from SharedPreferences
      final agentKey = await getAgentKey();

      if (agentKey.isEmpty) {
        throw Exception(
          'Agent key not configured. Please set agent key first.',
        );
      }

      final res = await http
          .get(
            Uri.parse('$printNodeBase/printers/me'),
            headers: {'X-Agent-Key': agentKey},
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('[PrintNode] My printers response: $data');
        return data;
      } else {
        throw Exception('Failed to fetch my printers: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('[PrintNode] Error fetching my printers: $e');
      throw Exception('Error fetching my printers: $e');
    }
  }

  // ================= BACKEND API (localhost:8000) =================

  /// Buat mapping outlet
  /// POST /api/v1/print/outlets
  Future<OutletMappingResponse> createOutletMapping({
    required String outletId,
    required String agentId,
    required String receiptPrinterKey,
  }) async {
    try {
      final body = jsonEncode({
        'outlet_id': outletId,
        'agent_id': agentId,
        'receipt_printer_key': receiptPrinterKey,
      });

      final res = await http
          .post(
            Uri.parse('$backendBase$apiVersion/print/outlets'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: body,
          )
          .timeout(timeout);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        return OutletMappingResponse.fromJson(data);
      } else {
        throw Exception(
          'Failed to create outlet mapping: ${res.statusCode} - ${res.body}',
        );
      }
    } catch (e) {
      throw Exception('Error creating outlet mapping: $e');
    }
  }

  /// Ambil semua outlet mapping
  /// GET /api/v1/print/outlets
  Future<OutletMappingsResponse> fetchOutletMappings() async {
    try {
      final res = await http
          .get(
            Uri.parse('$backendBase$apiVersion/print/outlets'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return OutletMappingsResponse.fromJson(data);
      } else {
        throw Exception('Failed to fetch outlet mappings: ${res.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching outlet mappings: $e');
    }
  }

  /// Print receipt (struk)
  /// POST /api/v1/print/receipt
  Future<PrintResponse> printReceipt(ReceiptPrintRequest request) async {
    try {
      final res = await http
          .post(
            Uri.parse('$backendBase$apiVersion/print/receipt'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return PrintResponse.fromJson(data);
      } else {
        throw Exception(
          'Failed to print receipt: ${res.statusCode} - ${res.body}',
        );
      }
    } catch (e) {
      throw Exception('Error printing receipt: $e');
    }
  }

  /// Print QR Code + Teks Event
  /// POST /api/v1/print/qr
  Future<PrintResponse> printQR(QRPrintRequest request) async {
    try {
      final res = await http
          .post(
            Uri.parse('$backendBase$apiVersion/print/qr'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return PrintResponse.fromJson(data);
      } else {
        throw Exception('Failed to print QR: ${res.statusCode} - ${res.body}');
      }
    } catch (e) {
      throw Exception('Error printing QR: $e');
    }
  }

  /// Print teks biasa
  /// POST /api/v1/print/text
  Future<PrintResponse> printText(TextPrintRequest request) async {
    try {
      final res = await http
          .post(
            Uri.parse('$backendBase$apiVersion/print/text'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return PrintResponse.fromJson(data);
      } else {
        throw Exception(
          'Failed to print text: ${res.statusCode} - ${res.body}',
        );
      }
    } catch (e) {
      throw Exception('Error printing text: $e');
    }
  }

  // ================= NEW PRINT API (https://print.itmsmartsafety.biz.id) =================

  /// Ambil informasi agent dan printer dari API baru
  /// GET /api/agent/me
  /// Endpoint ini mengembalikan informasi agent PC yang sedang aktif
  Future<AgentInfo> fetchAgentInfo() async {
    try {
      // Get agent key from SharedPreferences
      final agentKey = await getAgentKey();

      if (agentKey.isEmpty) {
        throw Exception(
          'Agent key not configured. Please set agent key first.',
        );
      }

      final res = await http
          .get(
            Uri.parse('$printApiBase/api/agent/me'),
            headers: {'X-Agent-Key': agentKey, 'Accept': 'application/json'},
          )
          .timeout(timeout);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('[PrintNode] Agent info response: $data');
        return AgentInfo.fromJson(data);
      } else {
        throw Exception(
          'Failed to fetch agent info: ${res.statusCode} - ${res.body}',
        );
      }
    } catch (e) {
      debugPrint('[PrintNode] Error fetching agent info: $e');
      throw Exception('Error fetching agent info: $e');
    }
  }

  /// Ambil printer untuk agent saat ini dari API baru
  /// GET /api/agent/me
  /// Mengembalikan daftar printer yang tersedia
  Future<List<PrinterItem>> fetchMyPrintersFromNewApi() async {
    try {
      final agentInfo = await fetchAgentInfo();

      // Convert printers from agent info to PrinterItem list
      // The new API already provides printers in the response
      final printers = agentInfo.printers.map((p) {
        // Create PrinterItem from new API format
        return PrinterItem(
          id: 0, // Not provided in new API
          printerKey: p.name, // Use name as printer key
          displayName: p.name,
          meta: const PrinterMeta(port: '', driver: ''),
          name: p.name,
          type: p.type,
          ready: p.ready,
          connected: p.connected,
        );
      }).toList();

      debugPrint(
        '[PrintNode] Converted ${printers.length} printers from new API',
      );
      return printers;
    } catch (e) {
      debugPrint('[PrintNode] Error fetching printers from new API: $e');
      rethrow;
    }
  }
}

/// Debug print helper
void debugPrint(String message) {
  // ignore: avoid_print
  print(message);
}
