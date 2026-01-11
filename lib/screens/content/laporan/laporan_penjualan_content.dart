// lib/screens/content/laporan/laporan_penjualan_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shimmer/shimmer.dart';

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';

// timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReportDateType { daily, range }

class LaporanPenjualanContent extends StatefulWidget {
  const LaporanPenjualanContent({super.key});

  @override
  State<LaporanPenjualanContent> createState() =>
      _LaporanPenjualanContentState();
}

class _LaporanPenjualanContentState extends State<LaporanPenjualanContent> {
  bool _includeKasir = true;
  bool _includeLokasi = false;

  String? _selectedKasirName;
  String? _selectedLokasiId;

  String _selectedFormat = 'PDF';

  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  bool _isLoading = false;
  List<dynamic> _users = [];
  List<dynamic> _locations = [];

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // ✅ TIMEZONE SAFE (NO LATE)
  // =========================
  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  /// FIX UTC -> WIB
  /// - kalau dt.isUtc => aman
  /// - kalau dt bukan UTC => anggap itu UTC (kasus API kirim tanpa "Z")
  tz.TZDateTime _toWib(DateTime dt) {
    final DateTime utc = dt.isUtc
        ? dt
        : DateTime.utc(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
            dt.millisecond,
            dt.microsecond,
          );

    return tz.TZDateTime.from(utc, _jakarta());
  }

  String _fmtWib(DateTime dt, {String pattern = 'dd/MM/yyyy HH:mm'}) {
    return DateFormat(pattern, 'id_ID').format(_toWib(dt));
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  @override
  void initState() {
    super.initState();
    // init tz lebih awal biar aman
    _jakarta();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();

      _users = allUsers.where((user) {
        final role = user.role.toString().toLowerCase();
        return role.contains('kasir') || role.contains('cashier');
      }).toList();

      final locationRepository = context.read<EventLocationRepository>();
      _locations = await locationRepository.getEventLocations();
    } catch (_) {
      _users = [];
      _locations = [];
    }

    if (mounted) setState(() {});
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  void _startGenerate() {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih tanggal/periode dulu.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        // kalau backend ada filter, bisa lempar start/end di event ini
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================
  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) async {
        if (!_isLoading) return;

        if (state is SalesHistoryError) {
          if (mounted) setState(() => _isLoading = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('❌ Error: ${state.message}')));
          return;
        }

        if (state is SalesHistoryLoaded) {
          try {
            var filtered = List<Transaction>.from(state.transactions);

            // ✅ Filter tanggal (WIB)
            filtered = _filterByDate(filtered);

            // ✅ Filter kasir
            if (_includeKasir &&
                (_selectedKasirName?.trim().isNotEmpty == true)) {
              final target = _selectedKasirName!.trim().toLowerCase();
              filtered = filtered.where((t) {
                final cashier = (t.cashierName ?? '').trim().toLowerCase();
                return cashier == target;
              }).toList();
            }

            // ✅ Filter lokasi
            if (_includeLokasi &&
                (_selectedLokasiId?.trim().isNotEmpty == true)) {
              final targetLoc = _selectedLokasiId!.trim();
              filtered = filtered.where((t) {
                final locId = _pickLocationIdFromTransaction(t);
                return locId != null && locId.trim() == targetLoc;
              }).toList();
            }

            if (filtered.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tidak ada data sesuai filter.')),
              );
              return;
            }

            if (_selectedFormat == 'PDF') {
              await _exportToPDF(filtered);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Format belum didukung.')),
              );
            }
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('❌ Gagal membuat laporan: $e')),
            );
          } finally {
            if (mounted) setState(() => _isLoading = false);
          }
        }
      },
      builder: (context, state) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth > 800;

            final content = SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Laporan Penjualan Detail',
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  isDesktop ? _buildDesktopFilters() : _buildMobileFilters(),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  _buildFormatAndDateFilters(),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: const Icon(Icons.download_for_offline),
                            ),
                      label: Text(
                        _isLoading ? 'Memuat...' : 'Download Laporan',
                      ),
                      onPressed: (_isLoading || !_isDateSelected())
                          ? null
                          : _startGenerate,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );

            if (isDesktop) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: content,
                  ),
                ),
              );
            }

            return content;
          },
        );
      },
    );
  }

  // =========================
  // FILTER DATE (WIB)
  // =========================
  List<Transaction> _filterByDate(List<Transaction> items) {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final startWib = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      final endWib = startWib.add(const Duration(days: 1));

      return items.where((t) {
        final dtWib = _toWib(t.transactionDate);
        return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
      }).toList();
    }

    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final startWib = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
      );

      final endWib = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
      ).add(const Duration(days: 1));

      return items.where((t) {
        final dtWib = _toWib(t.transactionDate);
        return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
      }).toList();
    }

    return items;
  }

  // =========================
  // UI FILTERS
  // =========================
  Widget _buildDesktopFilters() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildKasirFilter()),
        const SizedBox(width: 24),
        Expanded(child: _buildLokasiFilter()),
      ],
    );
  }

  Widget _buildMobileFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildKasirFilter(),
        const SizedBox(height: 24),
        _buildLokasiFilter(),
      ],
    );
  }

  Widget _buildKasirFilter() {
    final isKasirReady = _users.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Kasir'),
          value: _includeKasir,
          onChanged: (value) {
            setState(() {
              _includeKasir = value ?? false;
              if (!_includeKasir) _selectedKasirName = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        if (!_includeKasir)
          const SizedBox()
        else if (!isKasirReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data kasir belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            value: _selectedKasirName,
            hint: const Text('Pilih Kasir'),
            onChanged: (value) => setState(() => _selectedKasirName = value),
            items: _users
                .map(
                  (user) => DropdownMenuItem<String>(
                    value: user.name.toString(),
                    child: Text(user.name.toString()),
                  ),
                )
                .toList(),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
      ],
    );
  }

  Widget _buildLokasiFilter() {
    final isLokasiReady = _locations.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Lokasi'),
          value: _includeLokasi,
          onChanged: (value) {
            setState(() {
              _includeLokasi = value ?? false;
              if (!_includeLokasi) _selectedLokasiId = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        if (!_includeLokasi)
          const SizedBox()
        else if (!isLokasiReady)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Data lokasi belum tersedia',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          DropdownButtonFormField<String>(
            value: _selectedLokasiId,
            hint: const Text('Pilih Lokasi'),
            onChanged: (value) => setState(() => _selectedLokasiId = value),
            items: _locations
                .map(
                  (loc) => DropdownMenuItem<String>(
                    value: loc.id.toString(),
                    child: Text(loc.name.toString()),
                  ),
                )
                .toList(),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
      ],
    );
  }

  Widget _buildFormatAndDateFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          items: const ['PDF']
              .map(
                (format) =>
                    DropdownMenuItem(value: format, child: Text(format)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),
        Text(
          'Tipe Laporan Tanggal',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ReportDateType>(
          segments: const [
            ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
            ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
          ],
          selected: {_reportDateType},
          onSelectionChanged: (newSelection) {
            setState(() {
              _reportDateType = newSelection.first;
              _selectedDate = null;
              _selectedDateRange = null;
            });
          },
        ),
        const SizedBox(height: 16),
        if (_reportDateType == ReportDateType.daily)
          _buildDatePicker('Pilih Tanggal')
        else
          _buildDatePicker('Pilih Range Tanggal'),
      ],
    );
  }

  // =========================
  // LOCATION HELPERS
  // =========================
  String? _pickLocationIdFromTransaction(Transaction t) {
    try {
      final dynamic any = t as dynamic;

      final v1 = any.eventLocationId;
      if (v1 != null) return v1.toString();

      final v2 = any.locationId;
      if (v2 != null) return v2.toString();

      final v3 = any.lokasiId;
      if (v3 != null) return v3.toString();

      return null;
    } catch (_) {
      return null;
    }
  }

  String _locationNameById(String? id) {
    if (id == null || id.trim().isEmpty) return '-';
    final found = _locations.where((e) => e.id.toString() == id).toList();
    if (found.isEmpty) return '-';
    return found.first.name.toString();
  }

  // =========================
  // EXPORT PDF
  // =========================
  Future<void> _exportToPDF(List<Transaction> reportData) async {
    final pdf = pw.Document();

    final headers = <String>['No', 'Tanggal', 'Customer'];
    if (_includeLokasi) headers.add('Lokasi');
    if (_includeKasir) headers.add('Kasir');
    headers.addAll(['Total', 'Status']);

    final rows = reportData.asMap().entries.map((entry) {
      final i = entry.key + 1;
      final t = entry.value;

      final row = <String>[
        i.toString(),
        _fmtWib(t.transactionDate), // ✅ WIB
        t.customerName ?? '-',
      ];

      if (_includeLokasi) row.add((t.lokasiName ?? '-'));
      if (_includeKasir) row.add(t.cashierName ?? '-');

      row.add(_currency.format(t.grandTotal ?? 0));
      row.add(t.paymentStatus.isEmpty ? '-' : t.paymentStatus);

      return row;
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginTop: 40,
          marginBottom: 40,
          marginLeft: 30,
          marginRight: 30,
        ),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'LAPORAN PENJUALAN (DETAIL)',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.Text(_periodText(), style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 4),
            pw.Text(
              'Tanggal Export (WIB): ${_fmtWib(DateTime.now(), pattern: 'dd/MM/yyyy HH:mm')}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Total Data: ${reportData.length} transaksi',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Total Pendapatan: ${_calculateTotalRevenue(reportData)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            if (_includeLokasi && (_selectedLokasiId?.isNotEmpty == true)) ...[
              pw.SizedBox(height: 4),
              pw.Text(
                'Lokasi (dipilih): ${_locationNameById(_selectedLokasiId)}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
            if (_includeKasir && (_selectedKasirName?.isNotEmpty == true)) ...[
              pw.SizedBox(height: 4),
              pw.Text(
                'Kasir: ${_selectedKasirName!}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
            pw.Divider(),
          ],
        ),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (ctx) => [
          pw.Table.fromTextArray(
            headers: headers,
            data: rows,
            border: pw.TableBorder.all(width: 0.5),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4,
            ),
            headerPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            cellAlignments: _pdfAlignmentsDynamic(headers),
            columnWidths: _pdfWidthsDynamic(headers),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();

    final dateNow = DateFormat('yyyyMMdd_HHmm').format(_wibNow());
    final baseName = 'laporan_penjualan_$dateNow';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ PDF berhasil disimpan / didownload')),
      );
    }
  }

  // =========================
  // PDF ALIGN + WIDTHS
  // =========================
  Map<int, pw.Alignment> _pdfAlignmentsDynamic(List<String> headers) {
    final map = <int, pw.Alignment>{};
    for (int i = 0; i < headers.length; i++) {
      final h = headers[i].toLowerCase();
      if (h == 'no') map[i] = pw.Alignment.center;
      if (h.contains('tanggal')) map[i] = pw.Alignment.centerLeft;
      if (h.contains('customer')) map[i] = pw.Alignment.centerLeft;
      if (h.contains('lokasi')) map[i] = pw.Alignment.centerLeft;
      if (h.contains('kasir')) map[i] = pw.Alignment.centerLeft;
      if (h == 'total') map[i] = pw.Alignment.centerRight;
      if (h == 'status') map[i] = pw.Alignment.center;
    }
    return map;
  }

  Map<int, pw.TableColumnWidth> _pdfWidthsDynamic(List<String> headers) {
    final map = <int, pw.TableColumnWidth>{};
    for (int i = 0; i < headers.length; i++) {
      final h = headers[i].toLowerCase();
      if (h == 'no') {
        map[i] = const pw.FixedColumnWidth(25);
      } else if (h.contains('tanggal')) {
        map[i] = const pw.FixedColumnWidth(85);
      } else if (h == 'total') {
        map[i] = const pw.FixedColumnWidth(80);
      } else if (h == 'status') {
        map[i] = const pw.FixedColumnWidth(55);
      } else {
        map[i] = const pw.FlexColumnWidth(2);
      }
    }
    return map;
  }

  String _calculateTotalRevenue(List<Transaction> data) {
    final total = data.fold<int>(0, (sum, t) => sum + (t.grandTotal ?? 0));
    return _currency.format(total);
  }

  String _periodText() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return 'Tanggal: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return 'Periode: '
          '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
          ' - '
          '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }
    return '-';
  }

  Widget _buildDatePicker(String label) {
    String displayText;
    if (_reportDateType == ReportDateType.daily) {
      displayText = _selectedDate != null
          ? DateFormat('dd/MM/yyyy').format(_selectedDate!)
          : 'Pilih Tanggal';
    } else {
      displayText = _selectedDateRange != null
          ? '${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)}'
                ' - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}'
          : 'Pilih Range Tanggal';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            if (_reportDateType == ReportDateType.daily) {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (picked != null) {
                setState(() {
                  _selectedDate = picked;
                  _selectedDateRange = null;
                });
              }
            } else {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 30)),
                initialDateRange:
                    _selectedDateRange ??
                    DateTimeRange(
                      start: DateTime.now().subtract(const Duration(days: 30)),
                      end: DateTime.now(),
                    ),
              );
              if (picked != null) {
                setState(() {
                  _selectedDateRange = picked;
                  _selectedDate = null;
                });
              }
            }
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayText,
                    style: TextStyle(
                      color:
                          (displayText == 'Pilih Tanggal' ||
                              displayText == 'Pilih Range Tanggal')
                          ? Colors.grey
                          : Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
