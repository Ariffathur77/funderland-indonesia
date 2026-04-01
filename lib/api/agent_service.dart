import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AgentService {
  // VPS base - Updated to print server
  static const String apiBase = 'https://print.funderlandindonesia.com';
  static const String miniBase = '$apiBase/printnode-mini';

  // Agent Token (pb_global_12e3ee98ab4b216ef2f90cfa21302ba5)
  static const String agentToken = 'pb_global_12e3ee98ab4b216ef2f90cfa21302ba5';

  // API Key (pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0)
  static const String apiKey =
      'pbapi_620b90ea8d01b40d4275a093b87d08f7d8f23a240a6e9607fb4236d0';

  // Local Windows agent
  static const String localHealth = 'http://127.0.0.1:9109/health';

  static const String prefsKey = 'saved_printer_config';

  static bool needsGuard() {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows;
  }

  static Future<String?> getSavedAgentId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;

      final id = (decoded['agent_id'] ?? '').toString().trim();
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  /// ✅ True hanya jika:
  /// - WEB: agent_id tersimpan & ada di /agents & online=true
  /// - WINDOWS APP: localhost /health 200
  static Future<bool> isAgentRunning({String? token}) async {
    try {
      // Web → cek agent online dari server
      if (kIsWeb) {
        final agentId = await getSavedAgentId();
        if (agentId == null) return false;

        final uri = Uri.parse('$miniBase/agents');

        final headers = <String, String>{};
        // (optional) kalau kamu ingin endpoint ini pakai auth:
        if (token != null && token.trim().isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }

        final res = await http
            .get(uri, headers: headers.isEmpty ? null : headers)
            .timeout(const Duration(seconds: 8));

        if (res.statusCode != 200) return false;

        final data = jsonDecode(res.body);
        if (data is! Map) return false;

        final agents = data['agents'];
        if (agents is! List) return false;

        for (final a in agents) {
          if (a is! Map) continue;
          final id = (a['agent_id'] ?? '').toString().trim();
          if (id == agentId) return a['online'] == true;
        }
        return false;
      }

      // Native Windows → cek local agent
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
        final res = await http
            .get(Uri.parse(localHealth))
            .timeout(const Duration(seconds: 2));
        return res.statusCode == 200;
      }

      return false;
    } catch (_) {
      return false;
    }
  }
}
