import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:funderland_indonesia/repositories/printer_repository.dart';
import 'package:funderland_indonesia/api/api_client.dart';

class PrinterStatusWidget extends StatefulWidget {
  final int deviceId;
  const PrinterStatusWidget({super.key, required this.deviceId});

  @override
  State<PrinterStatusWidget> createState() => _PrinterStatusWidgetState();
}

class _PrinterStatusWidgetState extends State<PrinterStatusWidget> {
  late final PrinterRepository _repo;

  bool _loading = false;

  String _label = "Status: -";
  String _hint = "";
  String _sub = "";
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _repo = PrinterRepository(apiClient: ApiClient());
    _reload();
  }

  // ✅ Jangan pakai dartx .trim() di value dari server.
  // Flutter web bisa crash kalau value undefined.
  String _safeStr(dynamic v) {
    if (v == null) return '';
    try {
      return v.toString();
    } catch (_) {
      return '';
    }
  }

  String _safeTrim(dynamic v) {
    final s = _safeStr(v);
    // trim() bawaan String aman (bukan dartx)
    return s.trim();
  }

  int? _safeInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  bool _safeBool(dynamic v) {
    if (v == true) return true;
    if (v == false || v == null) return false;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.trim().toLowerCase();
      return s == '1' || s == 'true' || s == 'yes' || s == 'y';
    }
    return false;
  }

  Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
    return <String, dynamic>{};
  }

  Future<void> _reload() async {
    if (_loading) return;
    if (!mounted) return;

    setState(() => _loading = true);

    try {
      final resp = await _repo.getPrinterStatus(widget.deviceId);

      // response printnode-mini:
      // { ok:true, id, agent_id, printer_key, display_name, status:{...} }
      final status = _asMap(resp['status']);

      // ✅ safe parsing
      final paper = _safeStr(
        status['paper'] ?? status['status_code'] ?? 'UNKNOWN',
      ).toUpperCase();

      final offline = _safeBool(status['offline']);
      final paperOut = _safeBool(status['paper_out']);
      final paused = _safeBool(status['paused']);
      final disconnected = _safeBool(status['disconnected']);

      final hint = _safeTrim(status['hint'] ?? status['message']);

      final updatedAt = _safeInt(status['updated_at']);

      final presence = _safeStr(status['presence_method']).toUpperCase();
      final port = _safeTrim(status['port_name']);

      final ok =
          (!offline && !disconnected && !paperOut && !paused) &&
          (paper == 'OK' || paper == 'READY');

      String sub = 'Update: -';
      if (updatedAt != null && updatedAt > 0) {
        // updatedAt dari server kamu pakai UNIX seconds
        final dt = DateTime.fromMillisecondsSinceEpoch(
          updatedAt * 1000,
        ).toLocal();
        final ts = dt.toIso8601String().replaceFirst('T', ' ').split('.').first;
        sub = 'Update: $ts';
      }

      final extraParts = <String>[];
      if (presence.isNotEmpty) extraParts.add(presence);
      if (port.isNotEmpty) extraParts.add('Port: $port');
      final extra = extraParts.join(' • ');

      if (!mounted) return;
      setState(() {
        _ok = ok;
        _label = "Status: $paper";
        _hint = hint;
        _sub = extra.isNotEmpty ? '$sub • $extra' : sub;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _label = "Status: ERROR";
        _hint = _safeStr(e);
        _sub = '';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = _ok ? Colors.green.shade50 : Colors.orange.shade50;
    final border = _ok ? Colors.green.shade300 : Colors.orange.shade300;
    final fg = _ok ? Colors.green.shade800 : Colors.orange.shade800;

    final subText = _sub.trim();
    final hintText = _hint.trim();

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Icon(_ok ? Icons.print : Icons.print_disabled, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _label,
                    style: GoogleFonts.poppins(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  if (subText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subText,
                      style: GoogleFonts.poppins(
                        color: fg.withOpacity(0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (hintText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      hintText,
                      style: GoogleFonts.poppins(
                        color: fg.withOpacity(0.85),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                tooltip: "Reload status",
                onPressed: _loading ? null : _reload,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.refresh_rounded, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
