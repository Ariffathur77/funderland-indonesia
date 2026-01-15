import 'package:flutter/material.dart';
import 'package:funderland_indonesia/api/api_client.dart';

class PrinterStatusWidget extends StatefulWidget {
  final int deviceId;
  const PrinterStatusWidget({super.key, required this.deviceId});

  @override
  State<PrinterStatusWidget> createState() => _PrinterStatusWidgetState();
}

class _PrinterStatusWidgetState extends State<PrinterStatusWidget> {
  final _api = ApiClient(debug: true);
  bool _loading = false;

  String _label = "Status: -";
  String _hint = "";
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (_loading) return;
    setState(() => _loading = true);

    try {
      final resp = await _api.get(
        '/devices/printers/${widget.deviceId}/status',
      );
      final data = (resp is Map && resp['data'] is Map)
          ? resp['data'] as Map
          : resp;

      final paper = (data['paper'] ?? data['status_code'] ?? 'UNKNOWN')
          .toString()
          .toUpperCase();
      final hint = (data['hint'] ?? data['message'] ?? '').toString();

      setState(() {
        _ok = paper == 'OK';
        _label = "Status: $paper";
        _hint = hint;
      });
    } catch (e) {
      setState(() {
        _ok = false;
        _label = "Status: ERROR";
        _hint = e.toString();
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
                    style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                  ),
                  if (_hint.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      _hint,
                      style: TextStyle(
                        color: fg.withOpacity(0.85),
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),

            // ✅ tombol reload fix: area klik besar + IconButton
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
