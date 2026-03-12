// lib/screens/content/laporan/laporan_penjualan_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:excel/excel.dart' as ex;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _PayAgg {
  int count = 0;
  int amount = 0;
}

enum ReportDateType { daily, range }

// ✅ NEW: Add-ons info (total + rincian)
class _AddOnInfo {
  final int total;
  final String detail; // contoh: "Popcorn x2 (Rp 40.000); Soda x1 (Rp 15.000)"

  const _AddOnInfo({required this.total, required this.detail});
}

class _DetailRow {
  final String group; // "TUNAI" | "NON TUNAI" | "MIDTRANS"
  final DateTime wibDateTime;
  final String eventName; // Nama Event
  final int utamaQty; // Jumlah ticket utama
  final int pendampingQty; // Jumlah ticket pendamping
  final int total; // Total harga keseluruhan
  final int scanQty; // Jumlah ticket yang di-scan
  final bool printed; // Apakah sudah print

  const _DetailRow({
    required this.group,
    required this.wibDateTime,
    required this.eventName,
    required this.utamaQty,
    required this.pendampingQty,
    required this.total,
    required this.scanQty,
    required this.printed,
  });
}

class LaporanPenjualanContent extends StatefulWidget {
  const LaporanPenjualanContent({super.key});

  @override
  State<LaporanPenjualanContent> createState() =>
      _LaporanPenjualanContentState();
}

class _LaporanPenjualanContentState extends State<LaporanPenjualanContent> {
  /// ✅ Makna toggle:
  /// - ON  => kolom tampil + (opsional) filter jika dropdown dipilih
  /// - OFF => kolom hilang + tidak ada filter
  bool _includeKasir = true;
  bool _includeLokasi = false;

  String? _selectedKasirName;
  String? _selectedLokasiId;

  String _selectedFormat = 'PDF'; // PDF | EXCEL

  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;
  TimeOfDay? _selectedStartTime; // Untuk jam di filter
  TimeOfDay? _selectedEndTime; // Untuk jam di filter

  bool _isLoading = false;
  static const int _exportMaxRows = 10000;

  int _reqNonce = 0; // naik setiap klik download
  int? _activeReq; // request yang sedang aktif
  bool _exportOnceLock = false; // cegah export double pada Loaded ganda

  /// NOTE:
  /// - _users: semua staff untuk report (kasir/admin/superadmin)
  /// - _locations: master lokasi
  List<dynamic> _users = [];
  List<dynamic> _locations = [];

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // TIMEZONE
  // =========================
  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  tz.TZDateTime _toWib(DateTime dt) {
    final utc = dt.isUtc
        ? dt
        : DateTime.utc(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
          );
    return tz.TZDateTime.from(utc, _jakarta());
  }

  DateTime? _eventStartDate() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final time = _selectedStartTime;
      return DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final time = _selectedStartTime;
      return DateTime(
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
    }
    return null;
  }

  DateTime? _eventEndDate() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final time = _selectedEndTime ?? _selectedStartTime;
      return DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time?.hour ?? 23,
        time?.minute ?? 59,
      );
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final time = _selectedEndTime;
      return DateTime(
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
        time?.hour ?? 23,
        time?.minute ?? 59,
      );
    }
    return null;
  }

  static const String _midtransCashierName = 'Biantika';

  bool _isMidtransOnly(Transaction t) {
    // ✅ pakai bucket yang sudah kamu hitung dengan aman
    return _payBucket(t) == 'MIDTRANS';
  }

  bool _isKasir() {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'kasir' || roleLower == 'cashier';
  }

  @override
  void initState() {
    super.initState();
    _jakarta();
    _loadUsersAndLocations();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // kasir login => lock tampilan filter di UI (seperti sebelumnya)
      if (_isKasir()) {
        setState(() {
          // untuk kasir, tidak tampil filter card (udah by UI condition)
          // tapi kolom kasir & lokasi tetap boleh tampil di export (di-handle di export)
          _includeKasir = true;
          _includeLokasi = true;
        });
      }
    });
  }

  // =========================================================
  // PDF FONT SUPPORT
  // Using Courier font which has better Unicode support than Helvetica
  // =========================================================

  // Get the appropriate font for PDF - Courier has better Unicode support
  pw.Font _getPdfFont({bool bold = false}) {
    // Courier has better Unicode support than Helvetica
    return bold ? pw.Font.courierBold() : pw.Font.courier();
  }

  // =========================================================
  // LOAD USERS & LOCATIONS
  // - superadmin/admin: ambil semua staff (kasir/admin/superadmin)
  // - fallback aman kalau method repo belum ada
  // =========================================================
  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepo = context.read<UserRepository>();
      final locRepo = context.read<EventLocationRepository>();
      final api = context.read<ApiClient>();

      // 1) Coba method baru (kalau sudah kamu buat di repo)
      List<dynamic>? staff;
      try {
        final dynamic dynRepo = userRepo;
        final dynamic res = await dynRepo.getStaffOptionsForReport();
        if (res is List) staff = res;
      } catch (_) {
        staff = null;
      }

      // 2) fallback lama: cashier only
      staff ??= await userRepo.getCashierOptionsForReport();

      // 3) fallback terakhir: hit /users (kalau endpoint ada)
      //    (biar superadmin tetap bisa lihat semua staff)
      if (staff.isEmpty) {
        try {
          final res = await api.get('/users', useCustomerToken: false);
          dynamic payload = res;
          if (res is Map && res['data'] != null) payload = res['data'];

          if (payload is List) {
            staff = payload;
          } else if (payload is Map && payload['items'] is List) {
            staff = payload['items'] as List;
          }
        } catch (_) {
          // ignore
        }
      }

      _users = staff ?? [];
      _locations = await locRepo.getEventLocations();
    } catch (_) {
      _users = [];
      _locations = [];
    }

    if (!mounted) return;
    setState(() {});

    if ((_selectedKasirName ?? '').trim().isNotEmpty) {
      _autoPickLokasiFromSelectedKasir(_selectedKasirName);
    }
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  void _startGenerate() {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih tanggal / periode terlebih dahulu'),
        ),
      );
      return;
    }

    // ✅ 1️⃣ Batasi Periode Maksimal 30 Hari (WAJIB)
    DateTime? startDate;
    DateTime? endDate;

    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final time = _selectedStartTime;
      startDate = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime ?? _selectedStartTime;
      endDate = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      );
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      final time = _selectedStartTime;
      startDate = DateTime(
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime;
      endDate = DateTime(
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      );
    }

    if (startDate != null && endDate != null) {
      final diff = endDate.difference(startDate).inDays;
      if (diff > 30) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('❌ Export PDF maksimal hanya 30 hari')),
        );
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _exportOnceLock = false;
      _activeReq = ++_reqNonce;
    });

    // ✅ pageSize kita set besar tapi dibatasi _exportMaxRows
    // (nanti bloc fetch bisa sampai 5000 karena clamp sudah kita ubah)
    context.read<SalesHistoryBloc>().add(
      LoadSalesHistory(
        mode: SalesHistoryMode.paid,
        page: 1,
        pageSize: _exportMaxRows,
        forceRefresh: true,
        fetchAll: true,
        startDate: _eventStartDate(),
        endDate: _eventEndDate(),
        searchQuery: null,

        // String? -> int?
        locationId:
            (_includeLokasi && (_selectedLokasiId ?? '').trim().isNotEmpty)
            ? int.tryParse(_selectedLokasiId!.trim())
            : null,

        currentUserName: null,
        currentUserPhone: null,
      ),
    );
  }

  String _loggedInCashierName() {
    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final n = (st.user.name ?? '').toString().trim();
      if (n.isNotEmpty) return n;
      final u = (st.user.username ?? '').toString().trim();
      if (u.isNotEmpty) return u;
    }
    return '';
  }

  String _loggedInLocationName() {
    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final cl = st.user.currentLocation?.name;
      if ((cl ?? '').toString().trim().isNotEmpty) return cl!.trim();

      final ln = (st.user.locationName ?? '').toString().trim();
      if (ln.isNotEmpty) return ln;

      final acc = st.user.accessibleLocations;
      if (acc != null && acc.isNotEmpty) {
        final n = (acc.first.name ?? '').toString().trim();
        if (n.isNotEmpty) return n;
      }
    }
    return '';
  }

  String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  bool _locationIdExists(String id) {
    final target = id.trim();
    if (target.isEmpty) return false;

    for (final l in _locations) {
      final lid = (l?.id ?? (l is Map ? l['id'] : null) ?? '')
          .toString()
          .trim();
      if (lid == target) return true;
    }
    return false;
  }

  // =========================================================
  // AUTO LOKASI DARI KASIR (SAFE PARSING)
  // =========================================================
  dynamic _findUserByName(String? name) {
    final n = (name ?? '').trim();
    if (n.isEmpty) return null;

    try {
      return _users.firstWhere((u) {
        final un = (u?.name ?? (u is Map ? u['name'] : null) ?? '')
            .toString()
            .trim();
        return _norm(un) == _norm(n);
      });
    } catch (_) {
      return null;
    }
  }

  String _extractUserLocationId(dynamic u) {
    if (u == null) return '';

    dynamic getMap(dynamic key) {
      if (u is Map) return u[key];
      return null;
    }

    dynamic getMapPath(List<dynamic> path) {
      dynamic cur = u;
      for (final p in path) {
        if (cur is Map) {
          cur = cur[p];
        } else {
          return null;
        }
      }
      return cur;
    }

    final candidates = <dynamic>[
      u?.locationId,
      u?.lokasiId,
      u?.eventLocationId,
      u?.currentLocation?.id,
      u?.location?.id,
      getMap('location_id'),
      getMap('locationId'),
      getMap('lokasi_id'),
      getMap('lokasiId'),
      getMap('event_location_id'),
      getMap('eventLocationId'),
      getMapPath(['current_location', 'id']),
      getMapPath(['currentLocation', 'id']),
      getMapPath(['location', 'id']),
    ];

    for (final c in candidates) {
      final s = (c ?? '').toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    return '';
  }

  String _extractUserLocationName(dynamic u) {
    if (u == null) return '';

    dynamic getMap(dynamic key) {
      if (u is Map) return u[key];
      return null;
    }

    dynamic getMapPath(List<dynamic> path) {
      dynamic cur = u;
      for (final p in path) {
        if (cur is Map) {
          cur = cur[p];
        } else {
          return null;
        }
      }
      return cur;
    }

    final candidates = <dynamic>[
      u?.locationName,
      u?.lokasiName,
      u?.eventLocationName,
      u?.currentLocation?.name,
      u?.location?.name,
      getMap('location_name'),
      getMap('locationName'),
      getMap('lokasi_name'),
      getMap('lokasiName'),
      getMap('event_location_name'),
      getMap('eventLocationName'),
      getMapPath(['current_location', 'name']),
      getMapPath(['currentLocation', 'name']),
      getMapPath(['location', 'name']),
      getMapPath(['current_location', 'nama']),
      getMapPath(['location', 'nama']),
    ];

    for (final c in candidates) {
      final s = (c ?? '').toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
    }
    return '';
  }

  String _findLocationIdByName(String name) {
    final n = _norm(name);
    if (n.isEmpty) return '';

    try {
      final found = _locations.firstWhere((l) {
        final ln = (l?.name ?? (l is Map ? l['name'] : null) ?? '')
            .toString()
            .trim();
        return _norm(ln) == n;
      });

      return (found?.id ?? (found is Map ? found['id'] : null) ?? '')
          .toString()
          .trim();
    } catch (_) {
      try {
        final found = _locations.firstWhere((l) {
          final ln = (l?.name ?? (l is Map ? l['name'] : null) ?? '')
              .toString()
              .trim();
          return _norm(ln).contains(n) || n.contains(_norm(ln));
        });

        return (found?.id ?? (found is Map ? found['id'] : null) ?? '')
            .toString()
            .trim();
      } catch (_) {
        return '';
      }
    }
  }

  void _autoPickLokasiFromSelectedKasir(String? kasirName) {
    final u = _findUserByName(kasirName);
    if (u == null) return;

    // ✅ kalau user memilih kasir, auto nyalakan lokasi (biar bisa autofill),
    // tapi user tetap boleh matikan lagi.
    if (!_includeLokasi) {
      setState(() => _includeLokasi = true);
    }

    final locId = _extractUserLocationId(u);
    if (locId.isNotEmpty && _locationIdExists(locId)) {
      setState(() => _selectedLokasiId = locId);
      return;
    }

    final locName = _extractUserLocationName(u);
    if (locName.isNotEmpty) {
      final id = _findLocationIdByName(locName);
      if (id.isNotEmpty && _locationIdExists(id)) {
        setState(() => _selectedLokasiId = id);
        return;
      }
    }
  }

  Future<void> _exportToExcelDetail3Table({
    required List<_DetailRow> tunaiRows,
    required List<_DetailRow> nonTunaiRows,
    required List<_DetailRow> midtransRows,
  }) async {
    try {
      developer.log(
        'Excel Export START: TUNAI=${tunaiRows.length}, NON TUNAI=${nonTunaiRows.length}, MIDTRANS=${midtransRows.length}',
        name: 'LaporanPenjualan',
      );

      // Check if there's any data
      if (tunaiRows.isEmpty && nonTunaiRows.isEmpty && midtransRows.isEmpty) {
        developer.log('Excel: ERROR - No data rows!', name: 'LaporanPenjualan');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Tidak ada data untuk di-export ke Excel'),
          ),
        );
        return;
      }

      // Show a snackbar to confirm we're trying to export
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('⏳ Membuat file Excel...')));

      // Get additional info for the report (like PDF)
      final cashierName = _loggedInCashierName();
      final periodeText = _periodeWibTextForDisplay();
      final exportDate = DateFormat(
        'dd/MM/yyyy HH:mm:ss',
        'id_ID',
      ).format(tz.TZDateTime.now(_jakarta()));

      // Get unique event names from all rows
      final allRows = [...tunaiRows, ...nonTunaiRows, ...midtransRows];
      developer.log(
        'Excel: Total rows = ${allRows.length}',
        name: 'LaporanPenjualan',
      );

      final uniqueEvents = allRows.map((r) => r.eventName).toSet().toList();
      final eventText = uniqueEvents.isEmpty ? '-' : uniqueEvents.join(', ');

      // Create Excel workbook - simpler approach with default sheet
      final excel = ex.Excel.createExcel();
      String mainSheetName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel.sheets[mainSheetName];

      if (sheet == null) {
        developer.log(
          'Excel: ERROR - Could not get default sheet for main export',
          name: 'LaporanPenjualan',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Gagal: Tidak dapat membuat sheet Excel utama'),
          ),
        );
        return;
      }

      // Row counter for Excel
      int rowIndex = 0;

      // Helper to set cell value
      void setCell(int col, int row, String value) {
        final cell = sheet.cell(
          ex.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
        );
        cell.value = ex.TextCellValue(value);
      }

      void setCellInt(int col, int row, int value) {
        final cell = sheet.cell(
          ex.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
        );
        cell.value = ex.IntCellValue(value);
      }

      // =========================================
      // HEADER SECTION
      // =========================================

      // Title
      setCell(0, rowIndex, 'LAPORAN DETAIL PENJUALAN');
      rowIndex++;

      // Info rows
      setCell(0, rowIndex, 'Kasir: ${cashierName.isEmpty ? '-' : cashierName}');
      rowIndex++;
      setCell(0, rowIndex, 'Periode: $periodeText');
      rowIndex++;
      setCell(0, rowIndex, 'Event: $eventText');
      rowIndex++;
      setCell(0, rowIndex, 'Export: $exportDate');
      rowIndex++;

      // Empty row
      rowIndex++;

      // =========================================
      // SECTION: TUNAI
      // =========================================
      setCell(0, rowIndex, 'TUNAI');
      rowIndex++;

      // Header row
      final headers = [
        'Tanggal',
        'Jam',
        'Event',
        'Utama',
        'Pendamping',
        'Total',
        'Scan',
        'Print',
      ];
      for (int i = 0; i < headers.length; i++) {
        setCell(i, rowIndex, headers[i]);
      }
      rowIndex++;

      // Data rows
      for (final r in tunaiRows) {
        final tgl = DateFormat('dd/MM/yyyy', 'id_ID').format(r.wibDateTime);
        final jam = DateFormat('HH:mm:ss', 'id_ID').format(r.wibDateTime);
        setCell(0, rowIndex, tgl);
        setCell(1, rowIndex, jam);
        setCell(2, rowIndex, r.eventName);
        setCellInt(3, rowIndex, r.utamaQty);
        setCellInt(4, rowIndex, r.pendampingQty);
        setCellInt(5, rowIndex, r.total);
        setCellInt(6, rowIndex, r.scanQty);
        setCell(7, rowIndex, r.printed ? 'Ya' : 'Tidak');
        rowIndex++;
      }

      // Total row
      final totalUtamaTunai = tunaiRows.fold(0, (a, b) => a + b.utamaQty);
      final totalPendampingTunai = tunaiRows.fold(
        0,
        (a, b) => a + b.pendampingQty,
      );
      setCell(2, rowIndex, 'TOTAL');
      setCellInt(3, rowIndex, totalUtamaTunai);
      setCellInt(4, rowIndex, totalPendampingTunai);
      setCellInt(5, rowIndex, _sumTotal(tunaiRows));
      rowIndex++;
      rowIndex++;

      // =========================================
      // SECTION: NON TUNAI
      // =========================================
      setCell(0, rowIndex, 'NON TUNAI');
      rowIndex++;

      // Header row
      for (int i = 0; i < headers.length; i++) {
        setCell(i, rowIndex, headers[i]);
      }
      rowIndex++;

      // Data rows
      for (final r in nonTunaiRows) {
        final tgl = DateFormat('dd/MM/yyyy', 'id_ID').format(r.wibDateTime);
        final jam = DateFormat('HH:mm:ss', 'id_ID').format(r.wibDateTime);
        setCell(0, rowIndex, tgl);
        setCell(1, rowIndex, jam);
        setCell(2, rowIndex, r.eventName);
        setCellInt(3, rowIndex, r.utamaQty);
        setCellInt(4, rowIndex, r.pendampingQty);
        setCellInt(5, rowIndex, r.total);
        setCellInt(6, rowIndex, r.scanQty);
        setCell(7, rowIndex, r.printed ? 'Ya' : 'Tidak');
        rowIndex++;
      }

      // Total row
      final totalUtamaNonTunai = nonTunaiRows.fold(0, (a, b) => a + b.utamaQty);
      final totalPendampingNonTunai = nonTunaiRows.fold(
        0,
        (a, b) => a + b.pendampingQty,
      );
      setCell(2, rowIndex, 'TOTAL');
      setCellInt(3, rowIndex, totalUtamaNonTunai);
      setCellInt(4, rowIndex, totalPendampingNonTunai);
      setCellInt(5, rowIndex, _sumTotal(nonTunaiRows));
      rowIndex++;
      rowIndex++;

      // =========================================
      // SECTION: MIDTRANS
      // =========================================
      setCell(0, rowIndex, 'MIDTRANS');
      rowIndex++;

      // Header row
      for (int i = 0; i < headers.length; i++) {
        setCell(i, rowIndex, headers[i]);
      }
      rowIndex++;

      // Data rows
      for (final r in midtransRows) {
        final tgl = DateFormat('dd/MM/yyyy', 'id_ID').format(r.wibDateTime);
        final jam = DateFormat('HH:mm:ss', 'id_ID').format(r.wibDateTime);
        setCell(0, rowIndex, tgl);
        setCell(1, rowIndex, jam);
        setCell(2, rowIndex, r.eventName);
        setCellInt(3, rowIndex, r.utamaQty);
        setCellInt(4, rowIndex, r.pendampingQty);
        setCellInt(5, rowIndex, r.total);
        setCellInt(6, rowIndex, r.scanQty);
        setCell(7, rowIndex, r.printed ? 'Ya' : 'Tidak');
        rowIndex++;
      }

      // Total row
      final totalUtamaMidtrans = midtransRows.fold(0, (a, b) => a + b.utamaQty);
      final totalPendampingMidtrans = midtransRows.fold(
        0,
        (a, b) => a + b.pendampingQty,
      );
      setCell(2, rowIndex, 'TOTAL');
      setCellInt(3, rowIndex, totalUtamaMidtrans);
      setCellInt(4, rowIndex, totalPendampingMidtrans);
      setCellInt(5, rowIndex, _sumTotal(midtransRows));
      rowIndex++;

      developer.log(
        'Excel: Final rowIndex = $rowIndex',
        name: 'LaporanPenjualan',
      );
      developer.log('Excel: Calling encode...', name: 'LaporanPenjualan');

      final bytes = excel.encode();

      developer.log(
        'Excel: encode result = ${bytes?.length ?? 0} bytes',
        name: 'LaporanPenjualan',
      );

      if (bytes == null || bytes.isEmpty) {
        developer.log(
          'Excel: ERROR - bytes is null or empty!',
          name: 'LaporanPenjualan',
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Gagal: File Excel kosong setelah encoding'),
          ),
        );
        return;
      }

      final baseName =
          'laporan_detail_penjualan_${DateFormat('yyyyMMdd_HHmm').format(tz.TZDateTime.now(_jakarta()))}';

      developer.log(
        'Excel: Saving file: $baseName.xlsx with ${bytes.length} bytes...',
        name: 'LaporanPenjualan',
      );

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: Uint8List.fromList(bytes),
        ext: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );

      developer.log(
        'Excel: File saved successfully!',
        name: 'LaporanPenjualan',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('✅ Excel berhasil diunduh')));
    } catch (e, stack) {
      developer.log('Excel Export Error: $e', name: 'LaporanPenjualan');
      developer.log('Stack: $stack', name: 'LaporanPenjualan');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat Excel: $e')));
    }
  }

  Future<void> _exportToPDFDetail3Table({
    required List<_DetailRow> tunaiRows,
    required List<_DetailRow> nonTunaiRows,
    required List<_DetailRow> midtransRows,
  }) async {
    try {
      // Debug: Check row counts
      developer.log(
        'PDF Export: TUNAI=${tunaiRows.length}, NON TUNAI=${nonTunaiRows.length}, MIDTRANS=${midtransRows.length}',
        name: 'LaporanPenjualan',
      );

      // Gunakan Helvetica font
      final pdfFont = pw.Font.helvetica();

      // Compression untuk file lebih kecil
      final pdf = pw.Document(
        compress: true,
        theme: pw.ThemeData(defaultTextStyle: pw.TextStyle(font: pdfFont)),
      );

      // Get additional info for the report
      final cashierName = _loggedInCashierName();
      final periodeText = _periodeWibTextForDisplay();
      final exportDate = DateFormat(
        'dd/MM/yyyy HH:mm:ss',
        'id_ID',
      ).format(tz.TZDateTime.now(_jakarta()));

      // Get unique event names from all rows
      final allRows = [...tunaiRows, ...nonTunaiRows, ...midtransRows];
      final uniqueEvents = allRows.map((r) => r.eventName).toSet().toList();
      final eventText = uniqueEvents.isEmpty ? '-' : uniqueEvents.join(', ');

      // Header untuk setiap halaman
      pw.Widget buildHeader() {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                'LAPORAN DETAIL PENJUALAN',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(4),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                borderRadius: pw.BorderRadius.circular(3),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Kasir: ${cashierName.isEmpty ? '-' : cashierName}',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          'Event: $eventText',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      ],
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Periode: $periodeText',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          'Export: $exportDate',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }

      // Fungsi buat table - pake pw.TableHelper.fromTextArray (lebih stabil)
      pw.Widget tableFor(
        String title,
        List<_DetailRow> rows, {
        bool showTitle = true,
      }) {
        if (rows.isEmpty) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (showTitle)
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              pw.SizedBox(height: 4),
              pw.Text(
                '-Tidak ada data-',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
              ),
              pw.SizedBox(height: 10),
            ],
          );
        }

        // Convert rows ke format array untuk TableHelper
        final data = rows.map((r) {
          final tgl = DateFormat('dd/MM/yyyy', 'id_ID').format(r.wibDateTime);
          final jam = DateFormat('HH:mm:ss', 'id_ID').format(r.wibDateTime);
          return [
            tgl,
            jam,
            r.eventName,
            r.utamaQty.toString(),
            r.pendampingQty.toString(),
            _currency.format(r.total),
            r.scanQty.toString(),
            r.printed ? 'Ya' : 'Tidak',
          ];
        }).toList();

        final totalUtama = rows.fold(0, (a, b) => a + b.utamaQty);
        final totalPendamping = rows.fold(0, (a, b) => a + b.pendampingQty);
        final totalAmt = _sumTotal(rows);

        // Tambah total row
        data.add([
          '',
          '',
          'TOTAL',
          totalUtama.toString(),
          totalPendamping.toString(),
          _currency.format(totalAmt),
          '',
          '',
        ]);

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (showTitle)
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: [
                'Tanggal',
                'Jam',
                'Event',
                'Utama',
                'Pendamping',
                'Total',
                'Scan',
                'Print',
              ],
              data: data,
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
              cellAlignment: pw.Alignment.centerLeft,
              headerAlignment: pw.Alignment.centerLeft,
              cellPadding: const pw.EdgeInsets.all(2),
            ),
            pw.SizedBox(height: 14),
          ],
        );
      }

      // Use MultiPage to support multiple pages if content overflows
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.copyWith(
            marginLeft: 15,
            marginRight: 15,
            marginTop: 15,
            marginBottom: 15,
          ),
          build: (context) => [
            buildHeader(),
            pw.SizedBox(height: 10),
            tableFor('TUNAI', tunaiRows, showTitle: true),
            tableFor('NON TUNAI', nonTunaiRows, showTitle: true),
            tableFor('MIDTRANS', midtransRows, showTitle: true),
          ],
        ),
      );

      final bytes = await pdf.save();

      final baseName =
          'laporan_detail_penjualan_${DateFormat('yyyyMMdd_HHmm').format(tz.TZDateTime.now(_jakarta()))}';

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: Uint8List.fromList(bytes),
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('✅ PDF berhasil diunduh')));
    } catch (e, stack) {
      // Tampilkan error saja, tidak ada fallback ke Excel
      developer.log('PDF Export Error: $e', name: 'LaporanPenjualan');
      developer.log('Stack: $stack', name: 'LaporanPenjualan');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat PDF: $e')));
    }
  }

  // =========================================================
  // BUILD
  // =========================================================
  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);

    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;

    final double hPad = isDesktop ? 40 : (isTablet ? 28 : 16);
    final double vPad = isMobile ? 16 : 24;

    return BlocConsumer<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) async {
        if (!_isLoading) return;

        if (state is SalesHistoryError) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _activeReq = null;
              _exportOnceLock = false;
            });
          }
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('❌ ${state.message}')));
          return;
        }

        if (state is SalesHistoryLoaded) {
          if (_activeReq == null) return;
          if (_exportOnceLock) return;

          _exportOnceLock = true;

          try {
            var data = _filterByDate(state.transactions);
            data = _filterKasirLokasiSafe(data);

            if (data.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tidak ada data sesuai filter')),
              );
              return;
            }

            // Debug: Log payment methods from raw transactions
            final paymentMethods = data
                .map((t) => t.paymentMethod ?? 'null')
                .toSet();
            developer.log(
              'Raw data: ${data.length} transactions, Payment methods: $paymentMethods',
              name: 'LaporanPenjualan',
            );

            final detailRows = _buildDetailRows(data);

            // Debug: Log actual groups from detail rows
            final groups = detailRows.map((r) => r.group).toSet();
            developer.log(
              'Detail rows: ${detailRows.length}, Groups: $groups',
              name: 'LaporanPenjualan',
            );

            final tunaiRows = _onlyGroup(detailRows, 'TUNAI');
            final nonTunaiRows = _onlyGroup(detailRows, 'NON TUNAI');
            final midtransRows = _onlyGroup(detailRows, 'MIDTRANS');

            // Debug: Log row counts after grouping
            developer.log(
              'Filtered: TUNAI=${tunaiRows.length}, NON TUNAI=${nonTunaiRows.length}, MIDTRANS=${midtransRows.length}',
              name: 'LaporanPenjualan',
            );

            developer.log(
              'Format selected: $_selectedFormat',
              name: 'LaporanPenjualan',
            );

            if (_selectedFormat == 'PDF') {
              await _exportToPDFDetail3Table(
                tunaiRows: tunaiRows,
                nonTunaiRows: nonTunaiRows,
                midtransRows: midtransRows,
              );
            } else {
              developer.log(
                'Calling Excel export with: TUNAI=${tunaiRows.length}, NON TUNAI=${nonTunaiRows.length}, MIDTRANS=${midtransRows.length}',
                name: 'LaporanPenjualan',
              );
              await _exportToExcelDetail3Table(
                tunaiRows: tunaiRows,
                nonTunaiRows: nonTunaiRows,
                midtransRows: midtransRows,
              );
            }
          } finally {
            if (mounted) {
              setState(() {
                _isLoading = false;
                _activeReq = null;
              });
            }
          }
        }
      },
      builder: (context, state) {
        Widget card({
          required String title,
          required String subtitle,
          required IconData icon,
          required Color accent,
          required Widget child,
        }) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.90),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: accent, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12.2,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          );
        }

        Widget simpleToggleRow({
          required String title,
          required bool value,
          required ValueChanged<bool> onChanged,
        }) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                  ),
                ),
                Switch.adaptive(value: value, onChanged: onChanged),
              ],
            ),
          );
        }

        InputDecoration inputDecBlue({
          String? label,
          String? hint,
          IconData? prefixIcon,
        }) {
          return InputDecoration(
            labelText: label,
            hintText: hint,
            filled: true,
            fillColor: Colors.grey.shade50,
            isDense: true,
            prefixIcon: prefixIcon == null
                ? null
                : Icon(prefixIcon, size: 18, color: Colors.grey.shade700),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.blue.shade700, width: 1.4),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          );
        }

        Widget kasirDropdownBlue() {
          if (_users.isEmpty) {
            return Text(
              'Data staff belum tersedia',
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            );
          }

          String userName(dynamic u) {
            if (u == null) return '';
            if (u is Map) {
              return (u['name'] ?? '').toString().trim();
            }
            // For objects with name property
            try {
              return (u.name ?? '').toString().trim();
            } catch (_) {
              return '';
            }
          }

          String userRole(dynamic u) {
            if (u == null) return '';
            if (u is Map) {
              final role = u['role'];
              if (role is Map) {
                return (role['name'] ?? '').toString().toLowerCase().trim();
              }
              return (u['role_name'] ?? u['roleName'] ?? '')
                  .toString()
                  .toLowerCase()
                  .trim();
            }
            return '';
          }

          // Langsung gunakan _users (sudah difilter oleh repository untuk role 1,2,3,4)
          // Tapi tetap tambahkan filter di UI untuk exclude customer
          final staffUsers = _users.where((u) {
            final role = userRole(u);
            // Exclude customer dan customer_auth
            if (role == 'customer' || role == 'customer_auth') return false;
            // Juga exclude jika role kosong/null (lebih aman)
            if (role.isEmpty) return false;
            return true;
          }).toList();

          final items = staffUsers
              .map((u) {
                final name = userName(u);
                if (name.isEmpty) return null;
                return DropdownMenuItem<String>(
                  value: name,
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                );
              })
              .whereType<DropdownMenuItem<String>>()
              .toList();

          // Tidak ada fallback - kalau kosong ya kosong
          if (items.isEmpty) {
            return Text(
              'Belum ada data staff',
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            );
          }

          return DropdownButtonFormField<String>(
            value: _selectedKasirName,
            isExpanded: true,
            hint: const Text('Pilih staff (opsional)'),
            items: items,
            onChanged: (v) {
              setState(() {
                _selectedKasirName = v;
              });

              // kalau memilih staff, auto-pick lokasi (opsional)
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _autoPickLokasiFromSelectedKasir(v);
              });
            },
            decoration: inputDecBlue(
              label: 'Kasir / Staff',
              hint: 'Kosong = semua staff',
              prefixIcon: Icons.person_rounded,
            ),
          );
        }

        Widget lokasiDropdownBlue() {
          if (_locations.isEmpty) {
            return Text(
              'Data lokasi belum tersedia',
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            );
          }

          String locId(dynamic l) =>
              (l?.id ?? (l is Map ? l['id'] : null) ?? '').toString().trim();
          String locName(dynamic l) =>
              (l?.name ?? (l is Map ? l['name'] : null) ?? '')
                  .toString()
                  .trim();

          final items = _locations
              .map((l) {
                final id = locId(l);
                final name = locName(l);
                if (id.isEmpty) return null;
                return DropdownMenuItem<String>(
                  value: id,
                  child: Text(
                    name.isEmpty ? '-' : name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                );
              })
              .whereType<DropdownMenuItem<String>>()
              .toList();

          return DropdownButtonFormField<String>(
            value: _selectedLokasiId,
            isExpanded: true,
            hint: const Text('Pilih lokasi (opsional)'),
            items: items,
            onChanged: (v) => setState(() => _selectedLokasiId = v),
            decoration: inputDecBlue(
              label: 'Lokasi',
              hint: 'Kosong = semua lokasi',
              prefixIcon: Icons.location_on_rounded,
            ),
          );
        }

        Widget formatFieldBlue() {
          return DropdownButtonFormField<String>(
            value: _selectedFormat,
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: 'PDF', child: Text('PDF')),
              DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
            ],
            onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
            decoration: inputDecBlue(
              label: 'Format Laporan',
              hint: 'Pilih format',
              prefixIcon: Icons.description_rounded,
            ),
          );
        }

        Widget dateTypeSegmentBlue({required bool isMobile}) {
          final seg = SegmentedButton<ReportDateType>(
            segments: const [
              ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
              ButtonSegment(
                value: ReportDateType.range,
                label: Text('Periode'),
              ),
            ],
            selected: {_reportDateType},
            onSelectionChanged: (s) {
              setState(() {
                _reportDateType = s.first;
                _selectedDate = null;
                _selectedDateRange = null;
              });
            },
          );

          if (isMobile) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 320),
                child: seg,
              ),
            );
          }
          return seg;
        }

        Widget datePickerFieldBlue({required bool isMobile}) {
          final text = _reportDateType == ReportDateType.daily
              ? (_selectedDate == null
                    ? 'Pilih Tanggal'
                    : DateFormat('dd/MM/yyyy').format(_selectedDate!))
              : (_selectedDateRange == null
                    ? 'Pilih Range Tanggal'
                    : '${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_selectedDateRange!.end)}');

          return InkWell(
            onTap: () async {
              if (_reportDateType == ReportDateType.daily) {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (d != null) {
                  setState(() => _selectedDate = d);
                }
              } else {
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (r != null) {
                  setState(() => _selectedDateRange = r);
                }
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(14),
                color: Colors.grey.shade50,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 18,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: GoogleFonts.poppins(),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ===== HEADER CARD =====
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue.shade50.withOpacity(0.7), Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade700,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Laporan Penjualan',
                          style: GoogleFonts.poppins(
                            fontSize: isDesktop ? 28 : (isTablet ? 26 : 22),
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Generate laporan transaksi berdasarkan periode dan filter.',
                          style: GoogleFonts.poppins(
                            fontSize: isMobileSmall ? 11.5 : 13,
                            color: Colors.grey.shade600,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ===== FILTER CARD (non-kasir saja) =====
            if (!_isKasir()) ...[
              card(
                title: 'Filter Data',
                subtitle:
                    'Toggle menentukan kolom di file + filter (jika dipilih).',
                icon: Icons.filter_alt_rounded,
                accent: Colors.blue,
                child: Column(
                  children: [
                    simpleToggleRow(
                      title: 'Filter Kasir / Staff',
                      value: _includeKasir,
                      onChanged: (v) {
                        setState(() {
                          _includeKasir = v;
                          if (!v) {
                            // OFF => tidak ada filter + kolom hilang
                            _selectedKasirName = null;
                          }
                        });
                      },
                    ),
                    if (_includeKasir) ...[
                      const SizedBox(height: 10),
                      kasirDropdownBlue(),
                    ],
                    const SizedBox(height: 14),
                    simpleToggleRow(
                      title: 'Filter Lokasi',
                      value: _includeLokasi,
                      onChanged: (v) {
                        setState(() {
                          _includeLokasi = v;
                          if (!v) {
                            // OFF => tidak ada filter + kolom hilang
                            _selectedLokasiId = null;
                          }
                        });
                      },
                    ),
                    if (_includeLokasi) ...[
                      const SizedBox(height: 10),
                      lokasiDropdownBlue(),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            // ===== 2 kolom: Format + Tanggal&Periode =====
            LayoutBuilder(
              builder: (context, c) {
                final bool twoCol = !isMobile && c.maxWidth >= 900;

                final formatCard = card(
                  title: 'Format Laporan',
                  subtitle: 'Pilih format file yang diinginkan.',
                  icon: Icons.description_rounded,
                  accent: Colors.blue,
                  child: formatFieldBlue(),
                );

                final dateCard = card(
                  title: 'Tanggal & Periode',
                  subtitle: 'Waktu yang dipilih dianggap WIB.',
                  icon: Icons.calendar_month_rounded,
                  accent: Colors.blue,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      dateTypeSegmentBlue(isMobile: isMobile),
                      const SizedBox(height: 14),
                      datePickerFieldBlue(isMobile: isMobile),
                    ],
                  ),
                );

                if (twoCol) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: formatCard),
                      const SizedBox(width: 16),
                      Expanded(child: dateCard),
                    ],
                  );
                }

                return Column(
                  children: [formatCard, const SizedBox(height: 16), dateCard],
                );
              },
            ),

            const SizedBox(height: 18),

            // ===== DOWNLOAD CARD =====
            Container(
              padding: EdgeInsets.all(isMobile ? 14 : 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Download laporan',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w800,
                            fontSize: isMobileSmall ? 12.5 : 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isDateSelected()
                              ? 'Siap download laporan'
                              : 'Pilih tanggal / periode agar tombol aktif.',
                          style: GoogleFonts.poppins(
                            fontSize: isMobileSmall ? 11 : 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    icon: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      _isLoading ? 'Memuat...' : 'Download',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
                    ),
                    onPressed: (_isLoading || !_isDateSelected())
                        ? null
                        : _startGenerate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      disabledForegroundColor: Colors.grey.shade600,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobileSmall ? 14 : 18,
                        vertical: isMobileSmall ? 12 : 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        );

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.blue.shade50.withOpacity(0.35), Colors.white],
            ),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isDesktop ? 1180 : 980),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // FILTER DATE
  // =========================================================
  List<Transaction> _filterByDate(List<Transaction> items) {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final time = _selectedStartTime;
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime ?? _selectedStartTime;
      final end = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      ).add(const Duration(minutes: 1));

      return items
          .where(
            (t) =>
                !_toWib(t.transactionDate).isBefore(start) &&
                _toWib(t.transactionDate).isBefore(end),
          )
          .toList();
    }

    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final time = _selectedStartTime;
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime;
      final end = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      ).add(const Duration(minutes: 1));

      return items
          .where(
            (t) =>
                !_toWib(t.transactionDate).isBefore(start) &&
                _toWib(t.transactionDate).isBefore(end),
          )
          .toList();
    }

    return items;
  }

  // =========================================================
  // FILTER KASIR/LOKASI (SAFE)
  // ✅ Toggle OFF => tidak memfilter
  // ✅ Toggle ON + dropdown kosong => semua tampil
  // =========================================================
  List<Transaction> _filterKasirLokasiSafe(List<Transaction> items) {
    var out = items;

    // kasir login => tetap lock data kasir+lokasi sesuai akun
    if (_isKasir()) {
      final kasir = _norm(_loggedInCashierName());
      if (kasir.isNotEmpty) {
        out = out
            .where((t) => _norm(t.cashierDisplay).contains(kasir))
            .toList();
      }

      final loc = _norm(_loggedInLocationName());
      if (loc.isNotEmpty) {
        out = out.where((t) {
          final lokasi = _norm(t.lokasiName);
          return lokasi == loc || lokasi.contains(loc);
        }).toList();
      }
      return out;
    }

    // NON-KASIR:
    // Kasir
    if (_includeKasir && (_selectedKasirName ?? '').trim().isNotEmpty) {
      final target = _norm(_selectedKasirName!);
      out = out.where((t) => _norm(_pdfCashier(t)).contains(target)).toList();
    }

    // Lokasi
    if (_includeLokasi && (_selectedLokasiId ?? '').trim().isNotEmpty) {
      final targetName = _getLocationNameById(_selectedLokasiId).trim();
      final target = targetName.isNotEmpty
          ? _norm(targetName)
          : _norm(_selectedLokasiId!);

      out = out.where((t) {
        final lokasi = _norm(t.lokasiName);
        return lokasi == target || lokasi.contains(target);
      }).toList();
    }

    return out;
  }

  // =========================================================
  // PDF WIDGETS
  // =========================================================
  pw.Widget _reportHeaderPdf({
    required String title,
    required String subtitle,
    required String periode,
    required String? kasir,
    required String? lokasi,
    required String exportAt,
  }) {
    pw.Widget kv(String k, String v) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '$k: ',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Expanded(
              child: pw.Text(
                (v.trim().isEmpty ? '-' : v),
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(
          child: pw.Column(
            children: [
              pw.Text(
                title.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                subtitle,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Container(
          width: 320,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'INFORMASI FILTER',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              if (kasir != null) kv('Kasir/Staff', kasir),
              if (lokasi != null) kv('Lokasi', lokasi),
              kv('Periode', periode),
              kv('Export', exportAt),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _summaryBoxPdf({
    required String title,
    required List<List<String>> rows,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          ...rows.map((r) {
            final left = (r.isNotEmpty ? r[0] : '').trim();
            final right = (r.length >= 2 ? r[1] : '').trim();
            if (left.isEmpty && right.isEmpty) return pw.SizedBox(height: 6);
            return pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(left, style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Text(
                  right,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  pw.Widget _cashPaymentTablePdf({
    required int cashCount,
    required int cashAmount,
    required int nonTunaiCount,
    required int nonTunaiAmount,
    required int midtransCount,
    required int midtransAmount,
  }) {
    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
      PdfColor? bg,
    }) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(6),
        color: bg,
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(width: 0.6, color: PdfColors.grey400),
      columnWidths: {
        0: const pw.FlexColumnWidth(3),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          children: [
            cell('Jenis', bold: true, bg: PdfColors.grey300),
            cell(
              'Jumlah',
              bold: true,
              align: pw.TextAlign.center,
              bg: PdfColors.grey300,
            ),
            cell(
              'Total',
              bold: true,
              align: pw.TextAlign.right,
              bg: PdfColors.grey300,
            ),
          ],
        ),
        pw.TableRow(
          children: [
            cell('Tunai'),
            cell('$cashCount', align: pw.TextAlign.center),
            cell(_currency.format(cashAmount), align: pw.TextAlign.right),
          ],
        ),
        pw.TableRow(
          children: [
            cell('Non Tunai'),
            cell('$nonTunaiCount', align: pw.TextAlign.center),
            cell(_currency.format(nonTunaiAmount), align: pw.TextAlign.right),
          ],
        ),
        pw.TableRow(
          children: [
            cell('Midtrans'),
            cell('$midtransCount', align: pw.TextAlign.center),
            cell(_currency.format(midtransAmount), align: pw.TextAlign.right),
          ],
        ),
      ],
    );
  }

  // ✅ NEW: tabel rincian add-ons (PDF)
  pw.Widget _addOnsDetailTablePdf(
    List<Transaction> data,
    Map<String, _AddOnInfo> addOnsInfoMap, {
    required bool showKasir,
    required bool showLokasi,
  }) {
    String ellipsize(String s, int max) {
      final t = s.trim();
      if (t.length <= max) return t;
      return '${t.substring(0, max - 1)}…';
    }

    String dtWib(DateTime dt) {
      final w = _toWib(dt);
      return DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(w);
    }

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
      PdfColor? bg,
      double fs = 6.5,
      int maxLines = 1,
      pw.TextOverflow overflow = pw.TextOverflow.clip,
    }) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        color: bg,
        alignment: align == pw.TextAlign.right
            ? pw.Alignment.centerRight
            : (align == pw.TextAlign.center
                  ? pw.Alignment.center
                  : pw.Alignment.centerLeft),
        child: pw.Text(
          text,
          textAlign: align,
          maxLines: maxLines,
          overflow: overflow,
          style: pw.TextStyle(
            fontSize: fs,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    final headerBg = PdfColors.grey300;

    final headerCells = <pw.Widget>[
      cell('No', bold: true, align: pw.TextAlign.center, bg: headerBg, fs: 7.0),
      cell(
        'Tanggal',
        bold: true,
        align: pw.TextAlign.center,
        bg: headerBg,
        fs: 8.2,
      ),
      cell('Customer', bold: true, bg: headerBg, fs: 8.2),
      if (showKasir) cell('Kasir', bold: true, bg: headerBg, fs: 8.2),
      if (showLokasi) cell('Lokasi', bold: true, bg: headerBg, fs: 8.2),
      cell('Rincian Add-Ons', bold: true, bg: headerBg, fs: 8.2),
      cell(
        'Total Add-Ons',
        bold: true,
        align: pw.TextAlign.right,
        bg: headerBg,
        fs: 8.2,
      ),
    ];

    final rows = <pw.TableRow>[
      pw.TableRow(children: headerCells),
      ...data.asMap().entries.map((entry) {
        final idx = entry.key;
        final t = entry.value;

        final zebra = (idx % 2 == 0) ? PdfColors.white : PdfColors.grey100;

        final customer = ellipsize(_getCustomerDisplay(t), 22);
        final kasir = ellipsize(_pdfCashier(t), 12);
        final lokasi = ellipsize(_pdfLokasi(t), 12);

        final info = addOnsInfoMap[_addonsKey(t)];
        final detail = (info?.detail ?? '').trim();
        final total = info?.total ?? 0;

        final rowCells = <pw.Widget>[
          cell('${idx + 1}', align: pw.TextAlign.center, bg: zebra),
          cell(
            dtWib(t.transactionDate),
            align: pw.TextAlign.center,
            bg: zebra,
            fs: 7.2,
          ),
          cell(customer, bg: zebra),
          if (showKasir) cell(kasir, bg: zebra),
          if (showLokasi) cell(lokasi, bg: zebra),
          cell(
            detail.isEmpty ? '-' : detail,
            bg: zebra,
            maxLines: 3,
            overflow: pw.TextOverflow.clip,
          ),
          cell(_currency.format(total), align: pw.TextAlign.right, bg: zebra),
        ];

        return pw.TableRow(children: rowCells);
      }),
    ];

    // column widths dinamis
    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(32),
      1: const pw.FixedColumnWidth(62),
      2: const pw.FixedColumnWidth(70),
    };

    int col = 3;
    if (showKasir) {
      colWidths[col] = const pw.FixedColumnWidth(45);
      col++;
    }
    if (showLokasi) {
      colWidths[col] = const pw.FixedColumnWidth(45);
      col++;
    }
    colWidths[col++] = const pw.FlexColumnWidth(2.2); // rincian
    colWidths[col++] = const pw.FixedColumnWidth(62); // total add-ons

    return pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      columnWidths: colWidths,
      children: rows,
    );
  }

  // ✅ TABLE DETAIL TRANSAKSI (kolom Kasir/Lokasi bisa hilang)
  pw.Widget _transactionTablePdfDesigned(
    List<Transaction> data,
    Map<String, int> addOnsMap, {
    required bool showKasir,
    required bool showLokasi,
  }) {
    String ellipsize(String s, int max) {
      final t = s.trim();
      if (t.length <= max) return t;
      return '${t.substring(0, max - 1)}…';
    }

    String dtWib(DateTime dt) {
      final w = _toWib(dt);
      return DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(w);
    }

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
      PdfColor? bg,
      double fs = 6.5,
      int maxLines = 1,
      pw.TextOverflow overflow = pw.TextOverflow.clip,
    }) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        color: bg,
        alignment: align == pw.TextAlign.right
            ? pw.Alignment.centerRight
            : (align == pw.TextAlign.center
                  ? pw.Alignment.center
                  : pw.Alignment.centerLeft),
        child: pw.Text(
          text,
          textAlign: align,
          maxLines: maxLines,
          overflow: overflow,
          style: pw.TextStyle(
            fontSize: fs,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    final headerBg = PdfColors.grey300;

    final headerCells = <pw.Widget>[
      cell('No', bold: true, align: pw.TextAlign.center, bg: headerBg, fs: 7.0),
      cell(
        'Tanggal',
        bold: true,
        align: pw.TextAlign.center,
        bg: headerBg,
        fs: 7.0,
      ),
      cell('Event', bold: true, bg: headerBg, fs: 7.0),
      cell('Customer', bold: true, bg: headerBg, fs: 7.0),
      if (showKasir) cell('Kasir', bold: true, bg: headerBg, fs: 7.0),
      if (showLokasi) cell('Lokasi', bold: true, bg: headerBg, fs: 7.0),
      cell(
        'Pembayaran',
        bold: true,
        align: pw.TextAlign.center,
        bg: headerBg,
        fs: 7.0,
      ),
      cell(
        'Status',
        bold: true,
        align: pw.TextAlign.center,
        bg: headerBg,
        fs: 7.0,
      ),
      cell(
        'Harga Tiket',
        bold: true,
        align: pw.TextAlign.right,
        bg: headerBg,
        fs: 7.0,
      ),
      cell(
        'Add-Ons',
        bold: true,
        align: pw.TextAlign.right,
        bg: headerBg,
        fs: 7.0,
      ),
      cell(
        'Total',
        bold: true,
        align: pw.TextAlign.right,
        bg: headerBg,
        fs: 7.0,
      ),
    ];

    final rows = <pw.TableRow>[
      pw.TableRow(children: headerCells),
      ...data.asMap().entries.map((entry) {
        final idx = entry.key;
        final t = entry.value;

        final zebra = (idx % 2 == 0) ? PdfColors.white : PdfColors.grey100;

        final customer = ellipsize(_getCustomerDisplay(t), 22);
        final kasir = ellipsize(_pdfCashier(t), 12);
        final lokasi = ellipsize(_pdfLokasi(t), 12);
        final event = ellipsize(pickEventName(t), 16);

        final pay = _paymentLabel(t);
        final statusRaw = (t.paymentStatus).toString().trim();
        final status = statusRaw.isEmpty ? '-' : ellipsize(statusRaw, 8);

        final add = addOnsMap[_addonsKey(t)] ?? 0;
        final total = (t.grandTotal ?? 0) + add;

        final rowCells = <pw.Widget>[
          cell('${idx + 1}', align: pw.TextAlign.center, bg: zebra),
          cell(
            dtWib(t.transactionDate),
            align: pw.TextAlign.center,
            bg: zebra,
            fs: 6.5,
          ),
          cell(event, bg: zebra),
          cell(customer, bg: zebra),
          if (showKasir) cell(kasir, bg: zebra),
          if (showLokasi) cell(lokasi, bg: zebra),
          cell(pay, align: pw.TextAlign.center, bg: zebra),
          cell(status, align: pw.TextAlign.center, bg: zebra),
          cell(
            _currency.format(t.grandTotal ?? 0),
            align: pw.TextAlign.right,
            bg: zebra,
          ),
          cell(_currency.format(add), align: pw.TextAlign.right, bg: zebra),
          cell(_currency.format(total), align: pw.TextAlign.right, bg: zebra),
        ];

        return pw.TableRow(children: rowCells);
      }),
    ];

    // column widths dinamis
    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(32), // ✅ No (biar 1000+ aman)
      1: const pw.FixedColumnWidth(62), // (optional) tanggal sedikit lega
      2: const pw.FixedColumnWidth(58),
      3: const pw.FlexColumnWidth(1.2),
    };

    int col = 4;
    if (showKasir) {
      colWidths[col] = const pw.FixedColumnWidth(45);
      col++;
    }
    if (showLokasi) {
      colWidths[col] = const pw.FixedColumnWidth(45);
      col++;
    }
    colWidths[col++] = const pw.FixedColumnWidth(55); // Pembayaran
    colWidths[col++] = const pw.FixedColumnWidth(40); // Status
    colWidths[col++] = const pw.FixedColumnWidth(54); // Harga Tiket
    colWidths[col++] = const pw.FixedColumnWidth(50); // Add-ons
    colWidths[col++] = const pw.FixedColumnWidth(58); // Total

    return pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      columnWidths: colWidths,
      children: rows,
    );
  }

  // =========================================================
  // FIELD HELPERS
  // =========================================================
  int _getTicketPrice(Transaction t) {
    if (t.details.isEmpty) return 0;

    final detail = t.details.first;
    final saleEvent = detail.saleEvent;

    if (detail.priceAtTransaction > 0) {
      return detail.priceAtTransaction;
    }

    if (detail.total > 0 && detail.qty > 0) {
      final unitPrice = detail.total ~/ detail.qty;
      if (unitPrice > 0) return unitPrice;
    }

    final dayType = (saleEvent?.dayType ?? '').toString().toLowerCase().trim();
    final weekendPrice = saleEvent?.weekendPrice ?? 0;
    final weekdayPrice = saleEvent?.price ?? 0;

    if (dayType == 'weekend' && weekendPrice > 0) return weekendPrice;
    if (dayType == 'weekday' && weekdayPrice > 0) return weekdayPrice;

    final isWeekend = _isWeekendTransaction(t);
    if (isWeekend && weekendPrice > 0) return weekendPrice;

    return weekdayPrice;
  }

  bool _isWeekendTransaction(Transaction t) {
    final wibDate = _toWib(t.transactionDate);
    return wibDate.weekday == DateTime.saturday ||
        wibDate.weekday == DateTime.sunday;
  }

  String _getCustomerDisplay(Transaction t) {
    final name = (t.customerName ?? '').trim();
    final phone = (t.customerPhone ?? '').trim();

    bool isValidPhone(String p) {
      if (p.isEmpty) return false;
      final digits = p.replaceAll(RegExp(r'[^0-9]'), '');
      return digits.length >= 8;
    }

    if (name.isNotEmpty) return name;
    if (isValidPhone(phone)) return phone;
    return '-';
  }

  String _pdfCashier(Transaction t) {
    // ✅ HANYA MIDTRANS => Biantika
    if (_isMidtransOnly(t)) return _midtransCashierName;

    // ✅ selain itu: kasir asli
    final s = (t.cashierDisplay).trim();
    if (s.isNotEmpty && s != '-') return s;

    // fallback optional (kalau mau)
    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final name = (st.user.name ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    return '-';
  }

  String _pdfLokasi(Transaction t) {
    final s = (t.lokasiName).trim();
    return s.isEmpty ? '-' : s;
  }

  String pickEventName(Transaction t) {
    final a = (t.eventName ?? '').trim();
    if (a.isNotEmpty && a != '-') return a;

    final b = (t.details.isNotEmpty)
        ? (t.details.first.saleEvent?.name ?? '').trim()
        : '';
    if (b.isNotEmpty && b != '-') return b;

    final c = (t.saleEventName ?? '').trim();
    if (c.isNotEmpty && c != '-') return c;

    return '-';
  }

  String _pdfPayMethod(Transaction t) {
    final raw = (t.paymentMethod ?? '').toString().trim();
    if (raw.isNotEmpty) {
      final up = raw.toUpperCase().trim();
      if (up != 'N/A' && up != 'NA' && up != 'NULL' && up != '-') {
        return up;
      }
    }

    final cr = t.cashReceived;
    final type = (t.transactionType).toString().toLowerCase().trim();

    // If has cash received, it's cash
    if (cr != null && cr > 0) return 'CASH';
    // If transaction type is pos, it's cash
    if (type == 'pos') return 'CASH';

    // If isPaid is true and no cash, it's non-cash (could be midtrans or manual)
    if (t.isPaid) return 'NON-CASH';
    return '-';
  }

  bool _isCashPaymentTx(Transaction t) {
    final m = _pdfPayMethod(t).toUpperCase().trim();

    // Explicit cash payments - these are definitely CASH/TUNAI
    if (m == 'CASH' || m == 'TUNAI' || m == 'KAS' || m == 'POS') return true;

    // Check cashReceived - if > 0, it's cash payment
    final cr = t.cashReceived;
    if (cr != null && cr > 0) return true;

    // For empty/null paymentMethod, check if it's explicitly marked as non-cash
    // If paymentMethod is empty and isPaid is true and no cashReceived, it's likely NON-TUNAI or MIDTRANS
    if (m.isEmpty || m == '-' || m == 'NON-CASH') return false;

    // Default: assume not cash if payment method doesn't match cash keywords
    return false;
  }

  // =========================
  // PAYMENT BUCKET HELPERS
  // =========================

  String _pmLower(Transaction t) =>
      (t.paymentMethod ?? '').toString().toLowerCase().trim();

  String _paymentLabel(Transaction t) {
    final raw = (t.paymentMethod ?? '').toString().trim();
    if (raw.isNotEmpty && raw != '-' && raw.toLowerCase() != 'n/a') {
      return raw.toUpperCase();
    }

    // fallback
    final bucket = _payBucket(t);
    if (bucket == 'MIDTRANS') return 'MIDTRANS (${_midtransViaLabel(t)})';
    return _payBucketDisplay(t);
  }

  bool _containsAny(String s, List<String> keys) {
    for (final k in keys) {
      if (s.contains(k)) return true;
    }
    return false;
  }

  bool _isMidtransTxSafe(Transaction t) {
    final pm = _pmLower(t);

    // 1) keyword langsung
    if (pm.contains('midtrans') || pm.contains('snap')) return true;

    // 2) yang umum lewat payment gateway
    const midtransKeywords = <String>[
      'qris',
      'gopay',
      'shopeepay',
      'ovo',
      'dana',
      'linkaja',
      'paylater',
      'akulaku',
      'kredivo',
      'credit_card',
      'debit_online',
      'va',
      'virtual_account',
      'bank_transfer',
      'echannel',
      'bca_va',
      'bni_va',
      'bri_va',
      'mandiri_va',
      'permata_va',
      'indomaret',
      'alfamart',
    ];

    return _containsAny(pm, midtransKeywords);
  }

  bool _isNonTunaiManualSafe(Transaction t) {
    final pm = _pmLower(t);

    const manualKeywords = <String>[
      'edc',
      'debit_edc',
      'kartu_edc',
      'transfer_manual',
      'bank_manual',
      'manual',
      'non-tunai',
      'non tunai',
      'nontunai',
      'debit',
      'kredit',
      'card',
      'kartu',
    ];

    const midtransLike = <String>[
      'qris',
      'gopay',
      'shopeepay',
      'ovo',
      'dana',
      'va',
      'virtual',
      'midtrans',
      'snap',
      'bank_transfer',
      'echannel',
      'indomaret',
      'alfamart',
    ];

    if (_containsAny(pm, midtransLike)) return false;
    if (_containsAny(pm, manualKeywords)) return true;

    if (t.isPaid && !_isCashPaymentTx(t)) return true;
    return false;
  }

  String _midtransViaLabel(Transaction t) {
    final pm = _pmLower(t);

    if (pm.contains('qris')) return 'QRIS';
    if (pm.contains('gopay')) return 'GOPAY';
    if (pm.contains('shopeepay')) return 'SHOPEEPAY';
    if (pm.contains('ovo')) return 'OVO';
    if (pm.contains('dana')) return 'DANA';
    if (pm.contains('linkaja')) return 'LINKAJA';
    if (pm.contains('credit_card')) return 'CREDIT CARD';
    if (pm.contains('debit_online')) return 'DEBIT ONLINE';
    if (pm.contains('bca_va')) return 'BCA VA';
    if (pm.contains('bni_va')) return 'BNI VA';
    if (pm.contains('bri_va')) return 'BRI VA';
    if (pm.contains('mandiri_va')) return 'MANDIRI VA';
    if (pm.contains('permata_va')) return 'PERMATA VA';
    if (pm.contains('va') || pm.contains('virtual_account')) return 'VA';
    if (pm.contains('bank_transfer')) return 'BANK TRANSFER';
    if (pm.contains('echannel')) return 'MANDIRI ECHANNEL';
    if (pm.contains('indomaret')) return 'INDOMARET';
    if (pm.contains('alfamart')) return 'ALFAMART';
    if (pm.contains('snap')) return 'SNAP';
    if (pm.contains('midtrans')) return 'MIDTRANS';

    return 'LAINNYA';
  }

  String _payBucket(Transaction t) {
    if (_isCashPaymentTx(t)) return 'CASH';
    if (_isMidtransTxSafe(t)) return 'MIDTRANS';
    if (_isNonTunaiManualSafe(t)) return 'NON-TUNAI';
    return 'NON-TUNAI';
  }

  String _payBucketDisplay(Transaction t) {
    final b = _payBucket(t);
    if (b == 'CASH') return 'CASH';
    if (b == 'MIDTRANS') return 'MIDTRANS';
    return 'NON-TUNAI';
  }

  String _addonsKey(Transaction t) {
    final rawId = ((t as dynamic).id ?? t.id ?? '').toString().trim();
    if (rawId.isEmpty) return '';

    final lower = rawId.toLowerCase();
    if (lower.startsWith('booking-')) return lower;

    final type = ((t as dynamic).transactionType ?? t.transactionType ?? '')
        .toString()
        .toLowerCase()
        .trim();

    if (type.contains('booking')) return 'booking-$lower';
    return lower;
  }

  // =========================================================
  // ✅ NEW: fetch add-ons total + rincian
  // =========================================================
  Future<Map<String, _AddOnInfo>> _fetchAddOnsInfo(
    List<Transaction> data,
  ) async {
    final api = context.read<ApiClient>();
    final out = <String, _AddOnInfo>{};

    int asInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.toInt();
      return int.tryParse(v.toString()) ?? 0;
    }

    String asStr(dynamic v) => (v ?? '').toString().trim();

    // Ambil nama dari item add-ons (tahan banting)
    String pickName(Map it) {
      final cands = <dynamic>[
        it['name'],
        it['add_on_name'],
        it['addOnName'],
        it['title'],
        it['product_name'],
        it['item_name'],
      ];
      for (final c in cands) {
        final s = asStr(c);
        if (s.isNotEmpty && s.toLowerCase() != 'null' && s != '-') return s;
      }
      return 'Add-On';
    }

    int pickQty(Map it) {
      final cands = <dynamic>[it['qty'], it['quantity'], it['q'], it['count']];
      for (final c in cands) {
        final n = asInt(c);
        if (n > 0) return n;
      }
      return 1;
    }

    int pickTotal(Map it) {
      final cands = <dynamic>[
        it['total'],
        it['subtotal'],
        it['amount'],
        it['price_total'],
        it['line_total'],
      ];
      for (final c in cands) {
        final n = asInt(c);
        if (n > 0) return n;
      }

      // fallback: qty * price
      final qty = pickQty(it);
      final price = asInt(it['price'] ?? it['unit_price'] ?? it['unitPrice']);
      final calc = qty * price;
      return calc > 0 ? calc : 0;
    }

    for (final t in data) {
      final key = _addonsKey(t);
      if (key.isEmpty) continue;
      if (out.containsKey(key)) continue;

      final path = '/transactions/$key/add-ons';
      try {
        final res = await api.get(path, useCustomerToken: false);

        dynamic payload = res;
        if (res is Map && res['data'] != null) payload = res['data'];

        int total = 0;
        final parts = <String>[];

        // normalisasi list add-ons
        List list = const [];

        if (payload is Map) {
          total = asInt(payload['add_on_total']);
          final maybeList =
              payload['add_ons'] ?? payload['addons'] ?? payload['items'];
          if (maybeList is List) list = maybeList;

          // kalau total belum ada, hitung dari list
          if (total <= 0 && list.isNotEmpty) {
            for (final it in list) {
              if (it is Map) total += pickTotal(it);
            }
          }
        } else if (payload is List) {
          list = payload;
          for (final it in list) {
            if (it is Map) total += pickTotal(it);
          }
        }

        // build detail string
        if (list.isNotEmpty) {
          for (final it in list) {
            if (it is! Map) continue;
            final name = pickName(it);
            final qty = pickQty(it);
            final lineTotal = pickTotal(it);

            // contoh output: "Popcorn x2 (Rp 40.000)"
            final line = lineTotal > 0
                ? '$name x$qty (${_currency.format(lineTotal)})'
                : '$name x$qty';
            parts.add(line);
          }
        }

        final detail = parts.join('; ').trim();
        out[key] = _AddOnInfo(total: total, detail: detail);
      } catch (_) {
        out[key] = const _AddOnInfo(total: 0, detail: '');
      }
    }

    return out;
  }

  int _safeInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  // 1) “jam pas ticket udah tebayar berarti udah terprint”
  bool _isPrinted(Transaction t) {
    if (t.isPaid == true) return true;
    final st = (t.paymentStatus).toString().toLowerCase().trim();
    return st == 'paid' || st == 'settlement' || st == 'success';
  }

  // scan count -优先 dari usedTicketCount, lalu field lain, lalu fallback = qty
  int _scanQtyFromTx(Transaction t, int fallbackQty) {
    // 1) Coba dari usedTicketCount getter (hitung dari tickets yang sudah di-scan)
    final usedCount = t.usedTicketCount;
    if (usedCount > 0) return usedCount;

    const keys = <String>[
      'scanQty',
      'scannedQty',
      'ticketScanCount',
      'ticketsScanned',
      'jumlahTiketScan',
      'usedTicketCount',
    ];

    // 2) Coba dari toJson() (paling aman buat class model)
    try {
      final dyn = t as dynamic;
      final m = (dyn.toJson != null) ? dyn.toJson() : null;
      if (m is Map) {
        for (final k in keys) {
          final n = _safeInt(m[k]);
          if (n > 0) return n;
        }
      }
    } catch (_) {
      // ignore
    }

    // 3) Kalau tidak ada, fallback: scan = qty
    return fallbackQty;
  }

  // mapping group report: 3 tabel
  String _reportGroup(Transaction t) {
    final b = _payBucket(t);

    if (b == 'CASH') return 'TUNAI';
    if (b == 'MIDTRANS') return 'MIDTRANS';
    return 'NON TUNAI';
  }

  int _detailQty(dynamic detail) {
    final q = _safeInt((detail as dynamic).qty);
    final companionQty = _safeInt((detail as dynamic).companionQty);
    final totalQty = q + companionQty;

    if (totalQty > 0) return totalQty;

    // fallback: total / unit (hanya main ticket)
    final total = _safeInt((detail as dynamic).total);
    final unit = _safeInt((detail as dynamic).priceAtTransaction);
    if (total > 0 && unit > 0) {
      final calc = total ~/ unit;
      if (calc > 0) return calc;
    }
    return 1;
  }

  String _detailName(dynamic detail) {
    final se = (detail as dynamic).saleEvent;
    final n = (se?.name ?? '').toString().trim();
    return n.isNotEmpty ? n : '-';
  }

  int _detailLineTotal(dynamic detail, Transaction t) {
    final line = _safeInt((detail as dynamic).total);
    if (line > 0) return line;

    // Fallback: hitung manual dengan main ticket + companion ticket
    final qty = _safeInt((detail as dynamic).qty);
    final companionQty = _safeInt((detail as dynamic).companionQty);
    final unit = _getTicketPrice(t);

    // Coba dapat harga companion dari detail
    final companionPrice = _safeInt(
      (detail as dynamic).companionPriceAtTransaction,
    );
    final effectiveCompanionPrice = companionPrice > 0 ? companionPrice : unit;

    return (qty * unit) + (companionQty * effectiveCompanionPrice);
  }

  // builder utama: satu baris per transaksi dengan info utama + pendamping
  // - Menggunakan qty dan companionQty dari Transaction
  // - utamaQty = jumlah ticket utama
  // - pendampingQty = jumlah ticket pendamping
  // - total = grandTotal dari transaksi
  List<_DetailRow> _buildDetailRows(List<Transaction> txs) {
    final rows = <_DetailRow>[];

    for (final t in txs) {
      final wib = _toWib(t.transactionDate);
      final printed = _isPrinted(t);
      final group = _reportGroup(t);
      final eventName = pickEventName(t);

      // Ambil info ticket langsung dari Transaction
      // Prioritas 1: dari field Transaction (qty, companionQty)
      int mainQty = t.qty ?? 0;
      int companionQty = t.companionQty ?? 0;

      // Prioritas 2: fallback ke details jika tidak ada di Transaction
      if (mainQty == 0 && companionQty == 0 && t.details.isNotEmpty) {
        final detail = t.details.first;
        mainQty = _safeInt(detail.qty);
        companionQty = _safeInt(detail.companionQty);
      }

      // Prioritas 3: fallback ke totalTicketCount jika masih 0
      if (mainQty == 0 && companionQty == 0) {
        final totalTickets = t.totalTicketCount;
        if (totalTickets > 0) {
          mainQty = totalTickets;
        }
      }

      final total = _safeInt(t.grandTotal);

      // Hitung scan qty proporsional
      int scanQty = 0;
      final totalTickets = mainQty + companionQty;
      if (t.usedTicketCount > 0 && totalTickets > 0) {
        // Proporsikan: scan count * (utama / total)
        scanQty = (t.usedTicketCount * mainQty ~/ totalTickets);
      }

      // Satu baris per transaksi
      rows.add(
        _DetailRow(
          group: group,
          wibDateTime: wib,
          eventName: eventName,
          utamaQty: mainQty,
          pendampingQty: companionQty,
          total: total,
          scanQty: scanQty,
          printed: printed,
        ),
      );
    }

    rows.sort((a, b) => a.wibDateTime.compareTo(b.wibDateTime));
    return rows;
  }

  List<_DetailRow> _onlyGroup(List<_DetailRow> all, String g) {
    // Handle both 'NON TUNAI' and 'NON-TUNAI' formats
    return all
        .where(
          (r) =>
              r.group == g ||
              r.group.replaceAll('-', ' ') == g.replaceAll('-', ' '),
        )
        .toList();
  }

  int _sumTotal(List<_DetailRow> rows) => rows.fold(0, (a, r) => a + r.total);

  // Helper method for PDF info row
  pw.Widget _infoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '$label: ',
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 9)),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PERIODE TEXT
  // =========================================================
  String _periodeWibTextForDisplay() {
    if (_reportDateType == ReportDateType.daily && _selectedDate == null) {
      return '-';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange == null) {
      return '-';
    }

    tz.TZDateTime start;
    tz.TZDateTime endExclusive;

    if (_reportDateType == ReportDateType.daily) {
      final time = _selectedStartTime;
      start = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime ?? _selectedStartTime;
      endExclusive = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      ).add(const Duration(minutes: 1));
    } else {
      final time = _selectedStartTime;
      start = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );
      final endTime = _selectedEndTime;
      endExclusive = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
        endTime?.hour ?? 23,
        endTime?.minute ?? 59,
      ).add(const Duration(minutes: 1));
    }

    final endInclusive = endExclusive.subtract(const Duration(minutes: 1));
    final f = DateFormat('dd/MM/yyyy HH:mm', 'id_ID');
    return '${f.format(start)} - ${f.format(endInclusive)}';
  }

  // =========================================================
  // lookup lokasi name by id (safe)
  // =========================================================
  String _getLocationNameById(String? id) {
    if (id == null || id.trim().isEmpty) return '';
    final target = id.trim();

    try {
      final found = _locations.firstWhere((l) {
        final lid = (l?.id ?? (l is Map ? l['id'] : null) ?? '')
            .toString()
            .trim();
        return lid == target;
      });

      return (found?.name ?? (found is Map ? found['name'] : null) ?? '')
          .toString()
          .trim();
    } catch (_) {
      return '';
    }
  }
}
