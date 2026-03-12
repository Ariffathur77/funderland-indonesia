import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:funderland_indonesia/models/agent_printer.dart';
import 'package:funderland_indonesia/models/agents.dart';

class PrintnodeRepository {
  final Dio dio;
  PrintnodeRepository(this.dio);

  Options get _opt =>
      Options(validateStatus: (code) => code != null && code < 600);

  Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return {};
  }

  dynamic _decodeIfString(dynamic data) {
    if (data is String) {
      final s = data.trim();
      if (s.isEmpty) return {};
      try {
        return jsonDecode(s);
      } catch (_) {
        return data;
      }
    }
    return data;
  }

  Never _throwHttp(int status, dynamic data) {
    final body = (data is String) ? data : jsonEncode(data);
    throw Exception('HTTP $status: $body');
  }

  // ================= AGENTS =================
  /// Expect backend: { "ok": true, "agents": [ ... ] }
  Future<List<AgentItem>> fetchAgents() async {
    // ✅ kalau kamu sudah pakai blueprint /api/v1/printnode, cukup ini saja
    final res = await dio.get('/printnode/agents', options: _opt);

    final status = res.statusCode ?? 0;
    final decoded = _decodeIfString(res.data);

    if (status >= 400) _throwHttp(status, decoded);

    if (decoded is! Map) {
      throw Exception('Format response agents tidak dikenali: $decoded');
    }

    final m = _asMap(decoded);
    final raw = m['agents'];

    if (raw is! List) {
      throw Exception('Response tidak punya field "agents": $decoded');
    }

    final agents = raw
        .whereType<Map>()
        .map((e) => AgentItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    // online dulu, lalu last_seen desc (kalau lastSeen kamu DateTime/int, sesuaikan)
    agents.sort((a, b) {
      final ao = a.online ? 1 : 0;
      final bo = b.online ? 1 : 0;
      if (ao != bo) return bo.compareTo(ao);
      return b.lastSeen.compareTo(a.lastSeen);
    });

    return agents;
  }

  // ================= PRINTERS (FILTERED BY AGENT) =================
  /// Expect backend: { "ok": true, "printers": [ ... ] }
  Future<List<AgentPrinter>> fetchPrintersByAgentId(String agentId) async {
    final res = await dio.get(
      '/printnode/printers',
      queryParameters: {'agent_id': agentId},
      options: _opt, // ✅ penting biar error body kebaca
    );

    final status = res.statusCode ?? 0;
    final decoded = _decodeIfString(res.data);

    if (status >= 400) _throwHttp(status, decoded);

    if (decoded is! Map) {
      throw Exception('Format response printers tidak dikenali: $decoded');
    }

    final m = _asMap(decoded);
    final raw = m['printers'];

    if (raw is! List) {
      throw Exception('Response tidak punya field "printers": $decoded');
    }

    return raw
        .whereType<Map>()
        .map((e) => AgentPrinter.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
