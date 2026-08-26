import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DeviceEventUsageContent extends StatefulWidget {
  const DeviceEventUsageContent({super.key});

  @override
  State<DeviceEventUsageContent> createState() =>
      _DeviceEventUsageContentState();
}

class _DeviceEventUsageContentState extends State<DeviceEventUsageContent> {
  final ApiClient _api = ApiClient();

  bool _loading = true;
  bool _downloading = false;
  String? _error;
  List<Map<String, dynamic>> _devices = [];

  // ── Filter state ──
  String _categoryFilter = 'all'; // 'all' | 'android' | 'gate'
  DateTime? _selectedMonth; // null = tidak filter bulan
  int? _eventFilter; // null = semua event
  String? _eventFilterName;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  /// Device yang sedang tampil di layar & yang dipakai untuk PDF,
  /// setelah filter kategori/bulan (dari server) + filter event (client-side).
  List<Map<String, dynamic>> get _visibleDevices {
    if (_eventFilter == null) return _devices;
    return _devices.where((d) {
      final events = (d['events'] is List)
          ? (d['events'] as List).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];
      return events.any((e) => (e['id'] as num?)?.toInt() == _eventFilter);
    }).toList();
  }

  /// Daftar event unik (id + name) yang muncul di data device yang
  /// sedang ter-load, dipakai untuk mengisi pilihan filter event.
  List<Map<String, dynamic>> get _availableEvents {
    final seen = <int, Map<String, dynamic>>{};
    for (final d in _devices) {
      final events = (d['events'] is List)
          ? (d['events'] as List).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];
      for (final e in events) {
        final id = (e['id'] as num?)?.toInt();
        if (id != null) seen[id] = e;
      }
    }
    final list = seen.values.toList();
    list.sort(
      (a, b) =>
          (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()),
    );
    return list;
  }

  Map<String, dynamic> _buildQueryParams() {
    final queryParams = <String, dynamic>{};
    if (_categoryFilter != 'all') {
      queryParams['device_type'] = _categoryFilter;
    }
    if (_selectedMonth != null) {
      final first = DateTime(_selectedMonth!.year, _selectedMonth!.month, 1);
      final last = DateTime(_selectedMonth!.year, _selectedMonth!.month + 1, 0);
      queryParams['date_from'] = DateFormat('yyyy-MM-dd').format(first);
      queryParams['date_to'] = DateFormat('yyyy-MM-dd').format(last);
    }
    return queryParams;
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final queryParams = _buildQueryParams();

      final res = await _api.get(
        '/gate/devices/event-usage',
        useCustomerToken: false,
        queryParameters: queryParams.isEmpty ? null : queryParams,
      );

      final payload = (res is Map && res['data'] != null) ? res['data'] : res;
      final list = (payload is Map && payload['data'] is List)
          ? (payload['data'] as List)
          : <dynamic>[];

      setState(() {
        _devices = list.cast<Map<String, dynamic>>();
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ────────────────────────────────────────────────────────
  // DOWNLOAD LAPORAN
  // ────────────────────────────────────────────────────────
  // Endpoint export belum tersedia di backend, jadi laporan dibuat
  // langsung dari data yang sudah ter-load di layar ini (_devices) —
  // otomatis mengikuti filter kategori/bulan yang sedang aktif —
  // lalu dirender jadi PDF (package:pdf) dan di-download lewat
  // browser (dart:html, khusus Flutter Web).
  Future<void> _downloadReport() async {
    if (_downloading) return;

    setState(() => _downloading = true);
    try {
      final devices = _visibleDevices;
      if (devices.isEmpty) {
        throw Exception('Tidak ada data untuk diunduh');
      }

      final bytes = await _buildPdf(devices);
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final filename = 'laporan_device_event_$timestamp.pdf';

      html.AnchorElement(href: url)
        ..setAttribute('download', filename)
        ..click();
      html.Url.revokeObjectUrl(url);

      _showSnack('Laporan berhasil diunduh');
    } catch (e) {
      _showSnack('Gagal mengunduh laporan: $e');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<Uint8List> _buildPdf(List<Map<String, dynamic>> devices) async {
    final doc = pw.Document();

    final filterDesc = _categoryFilter == 'all'
        ? 'Semua Kategori'
        : _categoryFilter.toUpperCase();
    final eventDesc = _eventFilter != null
        ? (_eventFilterName ?? '-')
        : 'Semua Event';
    final monthDesc = _selectedMonth != null
        ? DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth!)
        : 'Semua periode';

    // ── Kelompokkan & agregasi device per event ──
    final Map<int, Map<String, dynamic>> eventGroups = {};
    int devicesWithoutEventCount = 0;
    int devicesWithoutEventScan = 0;

    for (final d in devices) {
      final events = (d['events'] is List)
          ? (d['events'] as List).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];

      final total = (d['total_scan_count'] as num?)?.toInt() ?? 0;
      final success = (d['success_scan_count'] as num?)?.toInt() ?? 0;
      final failed = (d['failed_scan_count'] as num?)?.toInt() ?? 0;
      final lastUsedRaw = d['last_used_at'];
      DateTime? lastUsed;
      if (lastUsedRaw != null) {
        try {
          lastUsed = DateTime.parse(lastUsedRaw.toString()).toLocal();
        } catch (_) {}
      }

      if (events.isEmpty) {
        devicesWithoutEventCount++;
        devicesWithoutEventScan += total;
        continue;
      }

      for (final e in events) {
        final id = (e['id'] as num?)?.toInt();
        if (id == null) continue;
        final name = (e['name'] ?? '-').toString();

        eventGroups.putIfAbsent(
          id,
          () => {
            'name': name,
            'deviceCount': 0,
            'total': 0,
            'success': 0,
            'failed': 0,
            'lastUsed': null,
          },
        );

        final g = eventGroups[id]!;
        g['deviceCount'] = (g['deviceCount'] as int) + 1;
        g['total'] = (g['total'] as int) + total;
        g['success'] = (g['success'] as int) + success;
        g['failed'] = (g['failed'] as int) + failed;

        final currentLast = g['lastUsed'] as DateTime?;
        if (lastUsed != null &&
            (currentLast == null || lastUsed.isAfter(currentLast))) {
          g['lastUsed'] = lastUsed;
        }
      }
    }

    final sortedEventIds = eventGroups.keys.toList()
      ..sort(
        (a, b) => (eventGroups[a]!['name'] as String).compareTo(
          eventGroups[b]!['name'] as String,
        ),
      );

    const headers = [
      'No',
      'Nama Event',
      'Jumlah Device',
      'Total Scan',
      'Terakhir Digunakan',
    ];
    const columnWidths = {
      0: pw.FixedColumnWidth(28),
      1: pw.FlexColumnWidth(3),
      2: pw.FixedColumnWidth(90),
      3: pw.FixedColumnWidth(120),
      4: pw.FlexColumnWidth(1.8),
    };

    String formatLastUsedDt(DateTime? dt) {
      if (dt == null) return 'Belum pernah digunakan';
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'Baru saja';
      if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
      if (diff.inHours < 24) return '${diff.inHours} jam lalu';
      if (diff.inDays < 7) return '${diff.inDays} hari lalu';
      return DateFormat('dd MMM yyyy, HH:mm').format(dt);
    }

    final rows = <List<String>>[];
    for (var i = 0; i < sortedEventIds.length; i++) {
      final g = eventGroups[sortedEventIds[i]]!;
      final total = g['total'] as int;
      final success = g['success'] as int;
      final failed = g['failed'] as int;
      final scanSummary = failed > 0
          ? '$total ($success sukses, $failed gagal)'
          : '$total';

      rows.add([
        '${i + 1}',
        g['name'] as String,
        '${g['deviceCount']}',
        scanSummary,
        formatLastUsedDt(g['lastUsed'] as DateTime?),
      ]);
    }

    if (devicesWithoutEventCount > 0) {
      rows.add([
        '${rows.length + 1}',
        'Tidak Terdaftar di Event',
        '$devicesWithoutEventCount',
        '$devicesWithoutEventScan',
        '-',
      ]);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Laporan Device per Event',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Filter: $filterDesc   |   Event: $eventDesc   |   Periode: $monthDesc',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.Text(
              'Dicetak: ${DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 8),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.centerLeft,
            columnWidths: columnWidths,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          ),
        ],
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
      ),
    );

    return doc.save();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatLastUsed(dynamic isoString) {
    if (isoString == null) return 'Belum pernah digunakan';
    try {
      final dt = DateTime.parse(isoString.toString()).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) return 'Baru saja';
      if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
      if (diff.inHours < 24) return '${diff.inHours} jam lalu';
      if (diff.inDays < 7) return '${diff.inDays} hari lalu';

      return DateFormat('dd MMM yyyy, HH:mm').format(dt);
    } catch (_) {
      return '-';
    }
  }

  String _formatScanSummary(Map<String, dynamic> d) {
    final total = (d['total_scan_count'] as num?)?.toInt() ?? 0;
    final success = (d['success_scan_count'] as num?)?.toInt() ?? 0;
    final failed = (d['failed_scan_count'] as num?)?.toInt() ?? 0;

    if (total == 0) return 'Belum ada scan';
    if (failed == 0) return '$total kali scan (semua sukses)';
    return '$total kali scan — $success sukses, $failed gagal';
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      helpText: 'Pilih bulan (tanggal diabaikan)',
    );
    if (picked != null) {
      setState(() => _selectedMonth = DateTime(picked.year, picked.month));
      _fetch();
    }
  }

  void _clearMonth() {
    setState(() => _selectedMonth = null);
    _fetch();
  }

  Future<void> _pickEvent() async {
    final events = _availableEvents;
    if (events.isEmpty) {
      _showSnack('Belum ada event pada data yang ditampilkan');
      return;
    }

    String query = '';
    // Sentinel -1 = user memilih "Semua Event" secara eksplisit.
    // null = dialog ditutup tanpa memilih (tidak mengubah filter).
    final result = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            final filtered = query.isEmpty
                ? events
                : events
                      .where(
                        (e) => (e['name'] ?? '')
                            .toString()
                            .toLowerCase()
                            .contains(query.toLowerCase()),
                      )
                      .toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.6,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              expand: false,
              builder: (context, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pilih Event',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        autofocus: false,
                        decoration: const InputDecoration(
                          hintText: 'Cari event...',
                          prefixIcon: Icon(Icons.search, size: 20),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        onChanged: (v) => setModalState(() => query = v),
                      ),
                      const SizedBox(height: 6),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.clear_all),
                        title: const Text('Semua Event'),
                        trailing: _eventFilter == null
                            ? Icon(Icons.check, color: Colors.orange.shade600)
                            : null,
                        onTap: () => Navigator.pop(sheetContext, -1),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text('Tidak ada event yang cocok'),
                                ),
                              )
                            : ListView.builder(
                                controller: scrollController,
                                itemCount: filtered.length,
                                itemBuilder: (context, i) {
                                  final e = filtered[i];
                                  final id = (e['id'] as num?)?.toInt();
                                  final selected = _eventFilter == id;
                                  return ListTile(
                                    dense: true,
                                    title: Text((e['name'] ?? '-').toString()),
                                    trailing: selected
                                        ? Icon(
                                            Icons.check,
                                            color: Colors.orange.shade600,
                                          )
                                        : null,
                                    onTap: () =>
                                        Navigator.pop(sheetContext, id),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    if (result == -1) {
      setState(() {
        _eventFilter = null;
        _eventFilterName = null;
      });
    } else {
      final match = events.firstWhere(
        (e) => (e['id'] as num?)?.toInt() == result,
        orElse: () => <String, dynamic>{},
      );
      setState(() {
        _eventFilter = result;
        _eventFilterName = (match['name'] ?? '-').toString();
      });
    }
  }

  void _clearEventFilter() {
    setState(() {
      _eventFilter = null;
      _eventFilterName = null;
    });
  }

  // ────────────────────────────────────────────────────────
  // FILTER BAR
  // ────────────────────────────────────────────────────────
  Widget _buildFilterBar() {
    Widget categoryChip(String value, String label, IconData icon) {
      final bool selected = _categoryFilter == value;
      return ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? Colors.white : Colors.grey.shade700,
            ),
            const SizedBox(width: 4),
            Text(label),
          ],
        ),
        selected: selected,
        selectedColor: Colors.orange.shade600,
        labelStyle: TextStyle(
          color: selected ? Colors.white : Colors.black87,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12.5,
        ),
        backgroundColor: Colors.grey.shade100,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.grey.shade300),
        ),
        onSelected: (_) {
          setState(() => _categoryFilter = value);
          _fetch();
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              categoryChip('all', 'Semua', Icons.devices_other),
              categoryChip('android', 'Android', Icons.phone_android),
              categoryChip('gate', 'Gate', Icons.sensor_door_outlined),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              InkWell(
                onTap: _pickMonth,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedMonth != null
                        ? Colors.blue.shade50
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _selectedMonth != null
                          ? Colors.blue.shade200
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month,
                        size: 15,
                        color: _selectedMonth != null
                            ? Colors.blue.shade700
                            : Colors.grey.shade700,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _selectedMonth != null
                            ? DateFormat(
                                'MMMM yyyy',
                                'id_ID',
                              ).format(_selectedMonth!)
                            : 'Filter bulan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _selectedMonth != null
                              ? Colors.blue.shade700
                              : Colors.black87,
                        ),
                      ),
                      if (_selectedMonth != null) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: _clearMonth,
                          borderRadius: BorderRadius.circular(20),
                          child: Icon(
                            Icons.close,
                            size: 15,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              InkWell(
                onTap: _pickEvent,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _eventFilter != null
                        ? Colors.purple.shade50
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _eventFilter != null
                          ? Colors.purple.shade200
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_note,
                        size: 15,
                        color: _eventFilter != null
                            ? Colors.purple.shade700
                            : Colors.grey.shade700,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _eventFilter != null
                              ? (_eventFilterName ?? 'Event')
                              : 'Filter event',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _eventFilter != null
                                ? Colors.purple.shade700
                                : Colors.black87,
                          ),
                        ),
                      ),
                      if (_eventFilter != null) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: _clearEventFilter,
                          borderRadius: BorderRadius.circular(20),
                          child: Icon(
                            Icons.close,
                            size: 15,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              _buildDownloadButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadButton() {
    return OutlinedButton.icon(
      onPressed: (_loading || _downloading) ? null : _downloadReport,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.blue.shade700,
        side: BorderSide(color: Colors.blue.shade300),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      icon: _downloading
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.blue.shade700,
              ),
            )
          : const Icon(Icons.file_download_outlined, size: 16),
      label: Text(
        _downloading ? 'Mengunduh...' : 'Unduh Laporan',
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterBar(),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: Colors.red.shade400, size: 40),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat data: $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black87),
              ),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _fetch, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    final devices = _visibleDevices;

    if (devices.isEmpty) {
      String emptyMsg;
      if (_eventFilter != null) {
        emptyMsg = 'Tidak ada device yang terdaftar untuk event ini.';
      } else if (_selectedMonth != null) {
        emptyMsg = 'Tidak ada device yang digunakan pada bulan ini.';
      } else {
        emptyMsg = 'Belum ada data device.';
      }
      return Center(child: Text(emptyMsg));
    }

    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: devices.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final d = devices[i];
          final events = (d['events'] is List)
              ? (d['events'] as List).cast<Map<String, dynamic>>()
              : <Map<String, dynamic>>[];
          final count = (d['event_count'] as num?)?.toInt() ?? events.length;
          final isActive = d['is_active'] == true;

          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: count > 1
                            ? Colors.orange.shade100
                            : Colors.green.shade100,
                        child: Text(
                          '$count',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: count > 1
                                ? Colors.orange.shade800
                                : Colors.green.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    (d['device_name'] ??
                                            'Device #${d['device_id']}')
                                        .toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _CategoryBadge(
                                  type: d['device_type']?.toString(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? Colors.green
                                        : Colors.grey,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(isActive ? 'Aktif' : 'Nonaktif'),
                                const SizedBox(width: 12),
                                Text(
                                  '$count event terdaftar',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.qr_code_scanner,
                                  size: 13,
                                  color: Colors.grey.shade500,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _formatScanSummary(d),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  if (events.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Tidak terdaftar di event apapun',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  else
                    ...events.map(
                      (e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_note,
                              size: 16,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (e['name'] ?? '-').toString(),
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  final String? type;
  const _CategoryBadge({required this.type});

  @override
  Widget build(BuildContext context) {
    final t = (type ?? '').toLowerCase();
    final bool isGate = t == 'gate';
    final bool isAndroid = t == 'android';

    if (!isGate && !isAndroid) return const SizedBox.shrink();

    final MaterialColor color = isGate ? Colors.blue : Colors.teal;
    final String label = isGate ? 'GATE' : 'ANDROID';
    final IconData icon = isGate
        ? Icons.sensor_door_outlined
        : Icons.phone_android;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color.shade700),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color.shade700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
