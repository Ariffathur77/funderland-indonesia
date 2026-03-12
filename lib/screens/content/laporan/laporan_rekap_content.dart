// lib/screens/content/laporan/laporan_rekap_content.dart
// ignore_for_file: file_names, deprecated_member_use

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

import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone safe init
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';

enum ReportDateType { daily, range }

class LaporanRekapContent extends StatefulWidget {
  const LaporanRekapContent({super.key});

  @override
  State<LaporanRekapContent> createState() => _LaporanRekapContentState();
}

class _LaporanRekapContentState extends State<LaporanRekapContent> {
  String _selectedFormat = 'PDF'; // PDF / EXCEL
  ReportDateType _reportDateType = ReportDateType.daily;

  DateTime? _selectedDate; // picker dianggap WIB
  DateTimeRange? _selectedDateRange; // picker dianggap WIB

  bool _isLoading = false;

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // =========================
  // ✅ TIMEZONE SAFE
  // =========================
  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  /// FIX UTC -> WIB (pakai toUtc() yang aman untuk semua format)
  tz.TZDateTime _toWib(DateTime dt) {
    return tz.TZDateTime.from(dt.toUtc(), _jakarta());
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  /// ✅ Helper: cek apakah transaksi sudah paid (pakai model getter)
  bool _isPaid(Transaction t) => t.isPaid;

  @override
  void initState() {
    super.initState();
    _jakarta();
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  /// ✅ Safe snackbar - avoids "cannot show snackbar during build" errors
  void _showSnackSafe(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: backgroundColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
    });
  }

  /// Check if user is admin or superadmin
  bool _isAdminOrSuperadmin() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final role = authState.user.role.name.toLowerCase();
        return role == 'admin' || role == 'superadmin';
      }
    } catch (_) {}
    return false;
  }

  /// Get current cashier's name for filtering (for kasir role)
  String _getCurrentCashierName() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        // Use name or username from auth
        final name = authState.user.name.trim();
        if (name.isNotEmpty) return name;

        final username = authState.user.username.trim();
        if (username.isNotEmpty) return username;
      }
    } catch (_) {}
    return '';
  }

  // =========================
  // FILTER BY CASHIER (for kasir role)
  // =========================
  List<Transaction> _filterByCashier(List<Transaction> items) {
    // If admin/superadmin, show all transactions
    if (_isAdminOrSuperadmin()) {
      return items;
    }

    // For kasir, filter to show only their transactions
    final currentCashier = _getCurrentCashierName();
    if (currentCashier.isEmpty) {
      return items;
    }

    return items.where((t) {
      final cashier = _cashierForRekap(t).toLowerCase();
      return cashier == currentCashier.toLowerCase();
    }).toList();
  }

  // =========================
  // UI DECOR
  // =========================
  InputDecoration _inputDec({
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
        borderSide: BorderSide(color: Colors.orange.shade700, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Widget _card({
    required String title,
    required String subtitle,
    required IconData icon,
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
                  color: Colors.orange.shade600.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.orange.shade700, size: 18),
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

  Widget _pillInfo({required IconData icon, required String text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _formatField() {
    return DropdownButtonFormField<String>(
      value: _selectedFormat,
      isExpanded: true,
      items: const [
        DropdownMenuItem(value: 'PDF', child: Text('PDF')),
        DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
      ],
      onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
      decoration: _inputDec(
        label: 'Format Laporan',
        hint: 'Pilih format',
        prefixIcon: Icons.description_rounded,
      ),
    );
  }

  Widget _dateTypeSegment({required bool isMobile}) {
    final seg = SegmentedButton<ReportDateType>(
      segments: const [
        ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
        ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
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

    if (!isMobile) return seg;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 320),
        child: seg,
      ),
    );
  }

  String _dateText() {
    if (_reportDateType == ReportDateType.daily) {
      return _selectedDate == null
          ? 'Pilih Tanggal'
          : DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!);
    }
    return _selectedDateRange == null
        ? 'Pilih Range Tanggal'
        : '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
              ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
  }

  Future<void> _pickDate() async {
    if (_reportDateType == ReportDateType.daily) {
      final d = await showDatePicker(
        context: context,
        initialDate: _selectedDate ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
      );
      if (d != null) setState(() => _selectedDate = d);
    } else {
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        initialDateRange: _selectedDateRange,
      );
      if (r != null) setState(() => _selectedDateRange = r);
    }
  }

  Widget _datePickerField() {
    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: Colors.grey.shade700,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _dateText(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade600),
          ],
        ),
      ),
    );
  }

  // =========================
  // BUILD (UI FIX)
  // =========================
  @override
  Widget build(BuildContext context) {
    AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;

    final double hPad = isDesktop ? 40 : (isTablet ? 28 : 16);
    final double vPad = isMobile ? 16 : 24;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ===== Header
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 16 : 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade50.withOpacity(0.7), Colors.white],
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
                  color: Colors.orange.shade700,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.summarize_rounded,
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
                      'Laporan Rekap Penjualan',
                      style: GoogleFonts.poppins(
                        fontSize: isDesktop ? 28 : (isTablet ? 26 : 22),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Generate rekap transaksi berdasarkan tanggal atau periode, lalu download PDF/Excel.',
                      style: GoogleFonts.poppins(
                        fontSize: isMobileSmall ? 11.5 : 13,
                        color: Colors.grey.shade600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _pillInfo(
                          icon: Icons.schedule_rounded,
                          text: _reportDateType == ReportDateType.daily
                              ? 'Mode: Harian'
                              : 'Mode: Periode',
                        ),
                        _pillInfo(
                          icon: Icons.file_present_rounded,
                          text: 'Format: ${_selectedFormat.toUpperCase()}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // ===== Card utama
        LayoutBuilder(
          builder: (context, c) {
            final bool twoCol = !isMobile && c.maxWidth >= 900;

            final left = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _formatField(),
                const SizedBox(height: 14),
                Text(
                  'Tipe Tanggal',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                _dateTypeSegment(isMobile: isMobile),
              ],
            );

            final right = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _reportDateType == ReportDateType.daily
                      ? 'Tanggal'
                      : 'Periode',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                _datePickerField(),
                const SizedBox(height: 10),
                Text(
                  'Catatan: tanggal yang kamu pilih dianggap WIB.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            );

            return _card(
              title: 'Tanggal & Format',
              subtitle:
                  'Pilih format file dan tentukan tanggal/periode laporan yang ingin di-generate.',
              icon: Icons.event_available_rounded,
              child: twoCol
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: left),
                        const SizedBox(width: 16),
                        Expanded(child: right),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [left, const SizedBox(height: 14), right],
                    ),
            );
          },
        ),

        const SizedBox(height: 18),

        // ===== CTA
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
                      'Download rekap penjualan',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: isMobileSmall ? 12.5 : 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      !_isDateSelected()
                          ? 'Pilih tanggal/periode agar tombol aktif.'
                          : 'Klik tombol untuk generate dan unduh file.',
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
                    : _generateReport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade700,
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
          colors: [Colors.orange.shade50.withOpacity(0.35), Colors.white],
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

  String _periodText() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return 'Harian: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return 'Periode: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
          ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }
    return '-';
  }

  // =========================
  // ✅ UNIVERSAL HELPERS (SAFE)
  // =========================
  Map<String, dynamic> _trxMap(Transaction t) {
    try {
      final d = t as dynamic;
      final m = d.toJson();
      if (m is Map<String, dynamic>) return m;
    } catch (_) {}
    return const {};
  }

  String _s(dynamic v) => (v ?? '').toString().trim();

  /// ✅ ambil string dari field dynamic dengan aman (anti NoSuchMethodError)
  String _dynS(Transaction t, List<String> keys) {
    for (final k in keys) {
      try {
        final d = t as dynamic;
        // coba getter
        final v = (d as dynamic).noSuchMethod(Invocation.getter(Symbol(k)));
        final s = _s(v);
        if (s.isNotEmpty) return s;
      } catch (_) {
        // lanjut
      }
    }
    return '';
  }

  /// ✅ ambil string dari trxMap dulu, lalu fallback ke dynamic getter
  String _getFieldS(Transaction t, List<String> keys) {
    final m = _trxMap(t);
    for (final k in keys) {
      final v = m[k];
      final s = _s(v);
      if (s.isNotEmpty) return s;
    }
    final dyn = _dynS(t, keys);
    if (dyn.isNotEmpty) return dyn;
    return '';
  }

  String _customerLabel(Transaction t) {
    // coba field model jika ada
    try {
      final d = t as dynamic;
      final v = d.customerName;
      final s = _s(v);
      if (s.isNotEmpty) return s;
    } catch (_) {}

    // coba dari map (paling sering)
    return _getFieldS(t, [
      'customer_name',
      'customerName',
      'name', // hati-hati, bisa customer
      'customer',
      'customer_fullname',
      'buyer_name',
      'pemesan',
    ]);
  }

  bool _looksLikeShift(String s) {
    final x = s.toLowerCase();
    return x.contains('kasir pagi') ||
        x.contains('kasir siang') ||
        x.contains('kasir malam') ||
        x == 'pagi' ||
        x == 'siang' ||
        x == 'malam' ||
        x.contains('shift');
  }

  /// ✅ Nama kasir yang lebih akurat (abaikan label shift)
  String _cashierLabel(Transaction t) {
    // 0) ambil customer untuk menghindari kebalik
    final cust = _customerLabel(t).toLowerCase();

    // 1) dari field model cashierName (kalau valid)
    final a = _s(t.cashierName);
    if (a.isNotEmpty &&
        !_looksLikeShift(a) &&
        a != 'UNKNOWN' &&
        a != '-' &&
        a.toLowerCase() != cust) {
      return a;
    }

    // 2) prioritas field yang memang “created_by / cashier”
    final m = _trxMap(t);

    // a) nested object yang jelas cashier/created_by
    for (final k in ['cashier', 'cashier_user', 'created_by', 'createdBy']) {
      final v = m[k];
      if (v is Map) {
        final nm = _s(v['name']);
        if (nm.isNotEmpty && !_looksLikeShift(nm) && nm.toLowerCase() != cust) {
          return nm;
        }
        final un = _s(v['username']);
        if (un.isNotEmpty && !_looksLikeShift(un) && un.toLowerCase() != cust) {
          return un;
        }
      }
    }

    // b) field string yang spesifik kasir
    final s = _getFieldS(t, [
      'cashier_name',
      'cashierName',
      'cashier_display',
      'created_by_name',
      'createdByName',
      'created_by_username',
      'createdByUsername',
      'operator_name',
      'kasir_name',
    ]);

    if (s.isNotEmpty &&
        !_looksLikeShift(s) &&
        s != 'UNKNOWN' &&
        s != '-' &&
        s.toLowerCase() != cust) {
      return s;
    }

    return 'UNKNOWN';
  }

  /// ✅ Metode pembayaran: CASH / MIDTRANS (lebih detail) / lainnya
  String _paymentMethodLabel(Transaction t) {
    final raw = _s(t.paymentMethod).toUpperCase();
    if (raw.isNotEmpty) {
      if (raw == 'CASH') return 'CASH';
      if (raw.contains('MIDTRANS')) return 'MIDTRANS';
      return raw;
    }

    final m = _trxMap(t);

    // deteksi Midtrans dari payload yang sering ada
    final hasMidtransTrace =
        _s(m['midtrans_order_id']).isNotEmpty ||
        _s(m['midtrans_transaction_id']).isNotEmpty ||
        _s(m['payment_gateway']).toUpperCase() == 'MIDTRANS' ||
        _s(m['gateway']).toUpperCase() == 'MIDTRANS';

    if (!hasMidtransTrace) return 'UNKNOWN';

    // bikin label detail: QRIS/GOPAY/VA/ALFAMART/INDOMARET/CC
    final payType = _s(m['midtrans_payment_type']).toUpperCase();
    final bank = _s(m['midtrans_bank']).toUpperCase();
    final store = _s(m['midtrans_store']).toUpperCase();
    final ewallet = _s(m['midtrans_ewallet']).toUpperCase();

    String detail = payType;
    if (detail.isEmpty) detail = _s(m['payment_type']).toUpperCase();

    if (detail.contains('BANK_TRANSFER') || detail.contains('VA')) {
      detail = bank.isNotEmpty ? 'VA $bank' : 'VA';
    }
    if (detail.contains('CSTORE')) {
      detail = store.isNotEmpty ? store : 'CSTORE';
    }
    if (detail.contains('EWALLET') || detail.contains('E_WALLET')) {
      if (ewallet.isNotEmpty) detail = ewallet;
    }

    if (detail.isEmpty) detail = 'MIDTRANS';

    return detail == 'MIDTRANS' ? 'MIDTRANS' : 'MIDTRANS ($detail)';
  }

  /// ✅ Ambil item add-ons dari payload transaksi (flexible)
  List<Map<String, dynamic>> _extractAddOnItems(Transaction t) {
    final m = _trxMap(t);

    final dynamic rawList =
        m['add_ons'] ??
        m['addons'] ??
        m['transaction_details'] ??
        m['details'] ??
        m['items'];

    if (rawList is! List) return const [];

    final out = <Map<String, dynamic>>[];
    for (final it in rawList) {
      if (it is! Map) continue;
      final mp = Map<String, dynamic>.from(it as Map);

      final type = _s(mp['type']).toUpperCase();
      final name = _s(mp['add_on_name']).isNotEmpty
          ? _s(mp['add_on_name'])
          : _s(mp['name']);

      final isAddon = type.contains('ADD') || _s(mp['add_on_id']).isNotEmpty;

      if (isAddon || name.isNotEmpty) {
        out.add(mp);
      }
    }
    return out;
  }

  int _i(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  /// ✅ Total add-ons per transaksi
  int _addOnsAmount(Transaction t) {
    final items = _extractAddOnItems(t);
    int sum = 0;
    for (final it in items) {
      final qty = _i(it['qty'] ?? it['quantity'] ?? 1);
      final price = _i(it['price'] ?? it['unit_price'] ?? 0);
      final total = _i(it['total'] ?? it['subtotal'] ?? 0);
      sum += total > 0 ? total : (qty * price);
    }
    return sum;
  }

  // =========================================================
  // ✅ Add-ons fetch (API) + Midtrans bucket (seperti laporan penjualan)
  // =========================================================

  // =========================
  // ✅ Add-ons key generator (consistent across all reports)
  // =========================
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

  int? _txIdInt(Transaction t) {
    final v = t.id;
    final s = (v).toString().trim();
    if (s.isEmpty) return null;

    final direct = int.tryParse(s);
    if (direct != null) return direct;

    final m = RegExp(r'(\d+)').firstMatch(s);
    if (m != null) return int.tryParse(m.group(1)!);

    return null;
  }

  /// ✅ Fetch add-ons from API - returns Map<String, int> for consistency
  Future<Map<String, int>> _fetchAddOnsTotals(List<Transaction> data) async {
    final api = context.read<ApiClient>();
    final out = <String, int>{};

    print(
      '🔍 DEBUG REKAP: Starting _fetchAddOnsTotals for ${data.length} transactions',
    );

    for (final t in data) {
      final key = _addonsKey(t);
      if (key.isEmpty) {
        print('⚠️ DEBUG REKAP: Skipping transaction with empty ID: ${t.id}');
        continue;
      }
      if (out.containsKey(key)) continue;

      print(
        '🔍 DEBUG REKAP: Fetching add-ons for transaction ID: ${t.id} (key: $key)',
      );

      final path = '/transactions/$key/add-ons';
      print('🔍 DEBUG REKAP: Using API path: $path');

      try {
        final res = await api.get(path, useCustomerToken: false);

        print('🔍 DEBUG REKAP: Response for $key: $res');

        dynamic payload = res;
        if (res is Map && res['data'] != null) payload = res['data'];

        int total = 0;

        if (payload is Map) {
          final addOnTotal = payload['add_on_total'];
          if (addOnTotal != null) {
            if (addOnTotal is int) {
              total = addOnTotal;
            } else if (addOnTotal is double) {
              total = addOnTotal.toInt();
            } else {
              total = int.tryParse(addOnTotal.toString()) ?? 0;
            }
          }

          if (total <= 0) {
            final list = payload['add_ons'];
            if (list is List) {
              print(
                '🔍 DEBUG REKAP: Found ${list.length} add-on items in add_ons list',
              );
              for (final it in list) {
                if (it is Map) {
                  final itemTotal = it['total'];
                  if (itemTotal is int) {
                    total += itemTotal;
                  } else if (itemTotal is double) {
                    total += itemTotal.toInt();
                  } else {
                    total += int.tryParse(itemTotal?.toString() ?? '') ?? 0;
                  }
                }
              }
            }
          }
        } else if (payload is List) {
          print('🔍 DEBUG REKAP: Found ${payload.length} add-on items in list');
          for (final it in payload) {
            if (it is Map) {
              final itemTotal = it['total'];
              if (itemTotal is int) {
                total += itemTotal;
              } else if (itemTotal is double) {
                total += itemTotal.toInt();
              } else {
                total += int.tryParse(itemTotal?.toString() ?? '') ?? 0;
              }
            }
          }
        } else {
          print(
            '⚠️ DEBUG REKAP: Unknown payload type for $key: ${payload.runtimeType}',
          );
        }

        print('💰 DEBUG REKAP: Add-ons sum for $key = $total');
        out[key] = total;
      } catch (e) {
        print('❌ DEBUG REKAP: Error fetching add-ons for $key: $e');
        out[key] = 0;
      }
    }

    print(
      '✅ DEBUG REKAP: _fetchAddOnsTotals complete. Total keys: ${out.length}',
    );
    print('🔍 DEBUG REKAP: Add-ons map contents: $out');

    return out;
  }

  // =========================
  // ✅ Fetch add-ons list for each transaction (returns Map<int, List>)
  // ✅ OPTIMIZED: Use parallel/concurrent API calls for better performance
  // =========================
  Future<Map<int, List<Map<String, dynamic>>>> _fetchAddOnsList(
    List<Transaction> data,
  ) async {
    final api = context.read<ApiClient>();
    final out = <int, List<Map<String, dynamic>>>{};

    print(
      '🔍 DEBUG REKAP: Starting _fetchAddOnsList for ${data.length} transactions (PARALLEL mode)',
    );

    // ✅ Build list of unique transaction keys to avoid duplicate calls
    final uniqueKeys = <String, int>{}; // key -> first txId found
    for (final t in data) {
      final txId = _txIdInt(t);
      if (txId == null) continue;

      final key = _addonsKey(t);
      if (key.isEmpty) continue;

      if (!uniqueKeys.containsKey(key)) {
        uniqueKeys[key] = txId;
      }
    }

    print(
      '🔍 DEBUG REKAP: Found ${uniqueKeys.length} unique transactions to fetch',
    );

    // ✅ Create all API call futures in parallel
    final futures = <Future<void>>[];

    for (final entry in uniqueKeys.entries) {
      final key = entry.key;
      final txId = entry.value;

      // Skip if already processed
      if (out.containsKey(txId)) continue;

      // Create the future for this API call
      futures.add(_fetchAddOnSingle(txId, key, api, out));
    }

    // ✅ Execute all API calls in parallel
    if (futures.isNotEmpty) {
      print(
        '🔍 DEBUG REKAP: Executing ${futures.length} API calls in parallel...',
      );
      await Future.wait(futures);
      print('🔍 DEBUG REKAP: All parallel API calls completed');
    }

    print(
      '✅ DEBUG REKAP: _fetchAddOnsList complete. Total keys: ${out.length}',
    );
    return out;
  }

  // ✅ Helper: Fetch single transaction's add-ons
  Future<void> _fetchAddOnSingle(
    int txId,
    String key,
    ApiClient api,
    Map<int, List<Map<String, dynamic>>> out,
  ) async {
    try {
      final res = await api.get(
        '/transactions/$key/add-ons',
        useCustomerToken: false,
      );

      dynamic payload = res;
      if (res is Map && res['data'] != null) payload = res['data'];

      final list = <Map<String, dynamic>>[];

      if (payload is Map) {
        final addOns = payload['add_ons'];
        if (addOns is List) {
          for (final it in addOns) {
            if (it is Map) {
              list.add(Map<String, dynamic>.from(it as Map));
            }
          }
        }
      } else if (payload is List) {
        for (final it in payload) {
          if (it is Map) {
            list.add(Map<String, dynamic>.from(it as Map));
          }
        }
      }

      out[txId] = list;
    } catch (e) {
      out[txId] = [];
    }
  }

  // =========================
  // ✅ Calculate total from add-ons list
  // =========================
  int _addonTotalFromList(List<Map<String, dynamic>> list) {
    int total = 0;
    for (final it in list) {
      final qty = _i(it['qty'] ?? it['quantity'] ?? 1);
      final price = _i(it['price'] ?? it['unit_price'] ?? 0);
      final itemTotal = _i(it['total'] ?? it['subtotal'] ?? 0);
      total += itemTotal > 0 ? itemTotal : (qty * price);
    }
    return total;
  }

  // =========================================================
  // ✅ FIX: MIDTRANS DETECTION + UNKNOWN CASHIER -> BIANTIKA
  // =========================================================
  static const String _midtransCashierName = 'Biantika';

  String _pmLower(Transaction t) =>
      (t.paymentMethod ?? '').toString().toLowerCase().trim();

  bool _containsAny(String s, List<String> keys) {
    for (final k in keys) {
      if (s.contains(k)) return true;
    }
    return false;
  }

  // =========================
  // ✅ Payment bucket (CASH / MIDTRANS / NON-TUNAI)
  // =========================
  String _payBucket(Transaction t) {
    // 1) CASH
    final pmUp = _s(t.paymentMethod).toUpperCase().trim();
    if (pmUp == 'CASH' || pmUp == 'TUNAI' || pmUp == 'KAS' || pmUp == 'POS') {
      return 'CASH';
    }

    // cashReceived (kalau ada)
    try {
      final d = t as dynamic;
      final cr = d.cashReceived;
      if (cr is num && cr > 0) return 'CASH';
    } catch (_) {}

    final type = _s(t.transactionType).toLowerCase().trim();
    if (type == 'pos') return 'CASH';

    // 2) MIDTRANS by keyword paymentMethod + trace fields (ini biar QRIS/GOPAY/VA masuk MIDTRANS)
    final pm = _pmLower(t);

    const midtransKeywords = <String>[
      // gateway generic
      'midtrans', 'snap',

      // QRIS / ewallet
      'qris', 'gopay', 'shopeepay', 'ovo', 'dana', 'linkaja',

      // paylater
      'paylater', 'akulaku', 'kredivo',

      // kartu
      'credit_card', 'debit_online',

      // VA / bank transfer
      'va', 'virtual_account', 'bank_transfer', 'echannel',
      'bca_va', 'bni_va', 'bri_va', 'mandiri_va', 'permata_va',

      // retail
      'indomaret', 'alfamart',
    ];

    if (_containsAny(pm, midtransKeywords)) return 'MIDTRANS';

    // fallback: cek trace midtrans dari map/dynamic
    final orderId = _getFieldS(t, [
      'midtrans_order_id',
      'midtransOrderId',
      'order_id',
      'midtrans_transaction_id',
      'midtransTransactionId',
    ]);

    final snap = _getFieldS(t, [
      'snap_token',
      'snapToken',
      'snap_url',
      'snapUrl',
      'redirect_url',
      'redirectUrl',
    ]);

    final gw = _getFieldS(t, [
      'payment_gateway',
      'paymentGateway',
      'gateway',
      'channel',
      'payment_channel',
    ]).toLowerCase();

    if (orderId.isNotEmpty ||
        snap.isNotEmpty ||
        gw.contains('midtrans') ||
        gw.contains('snap')) {
      return 'MIDTRANS';
    }

    // 3) NON-TUNAI manual (EDC/transfer manual/kartu)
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

    if (_containsAny(pm, manualKeywords)) return 'NON-TUNAI';

    // kalau paid tapi bukan cash dan bukan midtrans keyword => NON-TUNAI
    if (t.isPaid) return 'NON-TUNAI';

    return 'NON-TUNAI';
  }

  // =========================
  // ✅ Cashier for Rekap (MIDTRANS + UNKNOWN -> Biantika)
  // =========================
  String _cashierForRekap(Transaction t) {
    final bucket = _payBucket(t);

    if (bucket == 'MIDTRANS') {
      final c = _cashierLabel(t).trim();
      if (c.isEmpty || c == '-' || c.toUpperCase() == 'UNKNOWN') {
        return _midtransCashierName;
      }
      return c;
    }

    final c = _cashierLabel(t).trim();
    if (c.isEmpty) return 'UNKNOWN';
    return c;
  }

  // =========================
  // ✅ Payment bucket display (with details) - optional (not used in breakdown total)
  // =========================
  String _payBucketDisplay(Transaction t) {
    final b = _payBucket(t);
    if (b == 'CASH') return 'CASH';
    if (b != 'MIDTRANS') return 'NON-TUNAI';

    final payType = _getFieldS(t, [
      'midtrans_payment_type',
      'midtransPaymentType',
      'payment_type',
      'paymentType',
    ]).toUpperCase();

    final bank = _getFieldS(t, [
      'midtrans_bank',
      'midtransBank',
      'bank',
    ]).toUpperCase();

    final store = _getFieldS(t, [
      'midtrans_store',
      'midtransStore',
      'store',
    ]).toUpperCase();

    final ewallet = _getFieldS(t, [
      'midtrans_ewallet',
      'midtransEwallet',
      'ewallet',
      'e_wallet',
    ]).toUpperCase();

    String detail = payType;

    if (detail.contains('BANK_TRANSFER') || detail.contains('VA')) {
      detail = bank.isNotEmpty ? 'VA $bank' : 'VA';
    } else if (detail.contains('CSTORE')) {
      detail = store.isNotEmpty ? store : 'CSTORE';
    } else if (detail.contains('EWALLET') || detail.contains('E_WALLET')) {
      if (ewallet.isNotEmpty) detail = ewallet;
    }

    if (detail.trim().isEmpty) return 'MIDTRANS';
    return 'MIDTRANS ($detail)';
  }

  // =========================
  // GENERATE
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      _showSnackSafe('Silakan pilih tanggal / periode terlebih dahulu');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bookingRepository = context.read<BookingRepository>();
      final transactions = await bookingRepository.getTransactions();

      if (transactions.isEmpty) {
        _showSnackSafe('Tidak ada data penjualan untuk di-generate');
        return;
      }

      // ✅ Filter: hanya PAID, baru filter tanggal
      final paidOnly = transactions.where(_isPaid).toList();
      final filteredByDate = _filterByDate(paidOnly);

      // ✅ Filter by cashier (for kasir role - only show their own data)
      final filtered = _filterByCashier(filteredByDate);

      if (filtered.isEmpty) {
        _showSnackSafe('Tidak ada data sesuai filter tanggal');
        return;
      }

      // ✅ ambil add-ons via API (bener untuk CASH / NON-TUNAI / MIDTRANS)
      final addOnsListMap = await _fetchAddOnsList(filtered);

      final totalTransactions = filtered.length;

      int totalAddonsRevenue = 0;
      final totalRevenue = filtered.fold<int>(0, (sum, t) {
        final id = _txIdInt(t) ?? -1;
        final add = _addonTotalFromList(addOnsListMap[id] ?? const []);
        totalAddonsRevenue += add;
        return sum + (t.grandTotal ?? 0) + add;
      });

      final paymentBreakdown = <String, Map<String, int>>{};
      final statusBreakdown = <String, Map<String, int>>{};
      final cashierBreakdown = <String, Map<String, int>>{};
      final addonsBreakdown =
          <String, Map<String, int>>{}; // name -> {qty, amount}

      for (final t in filtered) {
        final base = (t.grandTotal ?? 0);

        final id = _txIdInt(t) ?? -1;
        final addItems = addOnsListMap[id] ?? const [];
        final addAmount = _addonTotalFromList(addItems);

        final amount = base + addAmount;

        // ✅ METODE PEMBAYARAN: CASH / MIDTRANS / NON-TUNAI
        final method = _payBucket(t);
        paymentBreakdown.putIfAbsent(method, () => {'count': 0, 'amount': 0});
        paymentBreakdown[method]!['count'] =
            (paymentBreakdown[method]!['count'] ?? 0) + 1;
        paymentBreakdown[method]!['amount'] =
            (paymentBreakdown[method]!['amount'] ?? 0) + amount;

        // ✅ STATUS
        final status = t.paymentStatus.trim().isEmpty
            ? 'UNKNOWN'
            : t.paymentStatus.trim();
        statusBreakdown.putIfAbsent(status, () => {'count': 0, 'amount': 0});
        statusBreakdown[status]!['count'] =
            (statusBreakdown[status]!['count'] ?? 0) + 1;
        statusBreakdown[status]!['amount'] =
            (statusBreakdown[status]!['amount'] ?? 0) + amount;

        // ✅ KASIR (FIX: UNKNOWN MIDTRANS -> Biantika)
        final cashier = _cashierForRekap(t);
        cashierBreakdown.putIfAbsent(cashier, () => {'count': 0, 'amount': 0});
        cashierBreakdown[cashier]!['count'] =
            (cashierBreakdown[cashier]!['count'] ?? 0) + 1;
        cashierBreakdown[cashier]!['amount'] =
            (cashierBreakdown[cashier]!['amount'] ?? 0) + amount;

        // ✅ BREAKDOWN ADD-ONS by name (qty + amount) dari API
        if (addItems.isNotEmpty) {
          for (final it in addItems) {
            final name = _s(it['add_on_name']).isNotEmpty
                ? _s(it['add_on_name'])
                : _s(it['name']);
            if (name.isEmpty) continue;

            final qty = _i(it['qty'] ?? it['quantity'] ?? 1);
            final price = _i(it['price'] ?? it['unit_price'] ?? 0);
            final total = _i(it['total'] ?? it['subtotal'] ?? 0);
            final amt = total > 0 ? total : (qty * price);

            addonsBreakdown.putIfAbsent(name, () => {'qty': 0, 'amount': 0});
            addonsBreakdown[name]!['qty'] =
                (addonsBreakdown[name]!['qty'] ?? 0) + qty;
            addonsBreakdown[name]!['amount'] =
                (addonsBreakdown[name]!['amount'] ?? 0) + amt;
          }
        }
      }

      // ✅ FIX: Pastikan 3 bucket selalu muncul
      paymentBreakdown.putIfAbsent('CASH', () => {'count': 0, 'amount': 0});
      paymentBreakdown.putIfAbsent(
        'NON-TUNAI',
        () => {'count': 0, 'amount': 0},
      );
      paymentBreakdown.putIfAbsent('MIDTRANS', () => {'count': 0, 'amount': 0});

      if (_selectedFormat == 'PDF') {
        await _exportPdf(
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          totalAddonsRevenue: totalAddonsRevenue,
          paymentBreakdown: paymentBreakdown,
          statusBreakdown: statusBreakdown,
          cashierBreakdown: cashierBreakdown,
          addonsBreakdown: addonsBreakdown,
        );
      } else {
        await _exportExcel(
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          totalAddonsRevenue: totalAddonsRevenue,
          paymentBreakdown: paymentBreakdown,
          statusBreakdown: statusBreakdown,
          cashierBreakdown: cashierBreakdown,
          addonsBreakdown: addonsBreakdown,
        );
      }

      if (!mounted) return;
      _showSnackSafe('✅ ${_selectedFormat.toUpperCase()} berhasil diunduh');
    } catch (e) {
      if (!mounted) return;
      _showSnackSafe('❌ Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // =========================
  // EXPORT PDF
  // =========================
  // PDF FONT SUPPORT
  // Using Helvetica font to match other reports (laporan_penjualan, laporan_per_shift)
  // =========================================================
  pw.Font _getPdfFont({bool bold = false}) {
    // Helvetica font - same as other reports for consistency
    return bold ? pw.Font.helveticaBold() : pw.Font.helvetica();
  }

  Future<void> _exportPdf({
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddonsRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required Map<String, Map<String, int>> statusBreakdown,
    required Map<String, Map<String, int>> cashierBreakdown,
    required Map<String, Map<String, int>> addonsBreakdown,
  }) async {
    final pdf = pw.Document();

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(font: _getPdfFont(bold: bold), fontSize: 9),
        ),
      );
    }

    pw.Widget breakdownTable(String title, Map<String, Map<String, int>> map) {
      final entries = map.entries.toList();

      // ✅ FIX: khusus metode pembayaran urutan tetap
      if (title == 'Metode') {
        const order = ['CASH', 'NON-TUNAI', 'MIDTRANS'];
        entries.sort((a, b) {
          final ia = order.indexOf(a.key);
          final ib = order.indexOf(b.key);
          if (ia == -1 && ib == -1) {
            return (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0);
          }
          if (ia == -1) return 1;
          if (ib == -1) return -1;
          return ia.compareTo(ib);
        });
      } else {
        entries.sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );
      }

      return pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1),
          2: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              cell(title, bold: true),
              cell('Jumlah', bold: true, align: pw.TextAlign.center),
              cell('Total', bold: true, align: pw.TextAlign.right),
            ],
          ),
          ...entries.map((e) {
            final count = e.value['count'] ?? 0;
            final amount = e.value['amount'] ?? 0;
            return pw.TableRow(
              children: [
                cell(e.key),
                cell('$count', align: pw.TextAlign.center),
                cell(_currency.format(amount), align: pw.TextAlign.right),
              ],
            );
          }),
        ],
      );
    }

    pw.Widget addonsTable(Map<String, Map<String, int>> map) {
      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      return pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1),
          2: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              cell('Add-on', bold: true),
              cell('Qty', bold: true, align: pw.TextAlign.center),
              cell('Total', bold: true, align: pw.TextAlign.right),
            ],
          ),
          ...entries.map((e) {
            final qty = e.value['qty'] ?? 0;
            final amount = e.value['amount'] ?? 0;
            return pw.TableRow(
              children: [
                cell(e.key),
                cell('$qty', align: pw.TextAlign.center),
                cell(_currency.format(amount), align: pw.TextAlign.right),
              ],
            );
          }),
        ],
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(30),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (ctx) => [
          pw.Center(
            child: pw.Text(
              'LAPORAN REKAP PENJUALAN',
              style: pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 16),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            _periodText(),
            style: pw.TextStyle(font: _getPdfFont(), fontSize: 10),
          ),
          pw.Text(
            'Export (WIB): ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow())}',
            style: pw.TextStyle(font: _getPdfFont(), fontSize: 10),
          ),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RINGKASAN',
                  style: pw.TextStyle(
                    font: _getPdfFont(bold: true),
                    fontSize: 11,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Transaksi',
                      style: pw.TextStyle(font: _getPdfFont(), fontSize: 9),
                    ),
                    pw.Text(
                      '$totalTransactions',
                      style: pw.TextStyle(
                        font: _getPdfFont(bold: true),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Add-ons',
                      style: pw.TextStyle(font: _getPdfFont(), fontSize: 9),
                    ),
                    pw.Text(
                      _currency.format(totalAddonsRevenue),
                      style: pw.TextStyle(
                        font: _getPdfFont(bold: true),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Pendapatan',
                      style: pw.TextStyle(font: _getPdfFont(), fontSize: 9),
                    ),
                    pw.Text(
                      _currency.format(totalRevenue),
                      style: pw.TextStyle(
                        font: _getPdfFont(bold: true),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          if (paymentBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN METODE PEMBAYARAN',
              style: pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 11),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Metode', paymentBreakdown),
            pw.SizedBox(height: 12),
          ],
          if (statusBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN STATUS PEMBAYARAN',
              style: pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 11),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Status', statusBreakdown),
            pw.SizedBox(height: 12),
          ],
          if (addonsBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN ADD-ONS',
              style: pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 11),
            ),
            pw.SizedBox(height: 6),
            addonsTable(addonsBreakdown),
            pw.SizedBox(height: 12),
          ],
          if (cashierBreakdown.isNotEmpty) ...[
            pw.Text(
              'BREAKDOWN KASIR',
              style: pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 11),
            ),
            pw.SizedBox(height: 6),
            breakdownTable('Kasir', cashierBreakdown),
          ],
        ],
      ),
    );

    final bytes = await pdf.save();
    final baseName =
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  // =========================
  // EXPORT EXCEL (.xlsx)
  // =========================
  Future<void> _exportExcel({
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddonsRevenue,
    required Map<String, Map<String, int>> paymentBreakdown,
    required Map<String, Map<String, int>> statusBreakdown,
    required Map<String, Map<String, int>> cashierBreakdown,
    required Map<String, Map<String, int>> addonsBreakdown,
  }) async {
    final excel = ex.Excel.createExcel();
    final sheet = excel['Rekap Penjualan'];

    sheet.appendRow([ex.TextCellValue('LAPORAN REKAP PENJUALAN')]);
    sheet.appendRow([ex.TextCellValue('Funderland Indonesia')]);
    sheet.appendRow([ex.TextCellValue('')]);

    sheet.appendRow([
      ex.TextCellValue('Periode'),
      ex.TextCellValue(_periodText()),
    ]);
    sheet.appendRow([
      ex.TextCellValue('Export (WIB)'),
      ex.TextCellValue(
        DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow()),
      ),
    ]);
    sheet.appendRow([ex.TextCellValue('')]);

    sheet.appendRow([ex.TextCellValue('RINGKASAN')]);
    sheet.appendRow([
      ex.TextCellValue('Total Transaksi'),
      ex.IntCellValue(totalTransactions),
    ]);
    sheet.appendRow([
      ex.TextCellValue('Total Add-ons'),
      ex.TextCellValue(_currency.format(totalAddonsRevenue)),
    ]);

    sheet.appendRow([
      ex.TextCellValue('Total Pendapatan'),
      ex.TextCellValue(_currency.format(totalRevenue)),
    ]);
    sheet.appendRow([ex.TextCellValue('')]);

    void writeBreakdown(
      String title,
      Map<String, Map<String, int>> map, {
      bool isPayment = false,
    }) {
      if (map.isEmpty) return;

      final entries = map.entries.toList();

      if (isPayment) {
        const order = ['CASH', 'NON-TUNAI', 'MIDTRANS'];
        entries.sort((a, b) {
          final ia = order.indexOf(a.key);
          final ib = order.indexOf(b.key);
          if (ia == -1 && ib == -1) {
            return (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0);
          }
          if (ia == -1) return 1;
          if (ib == -1) return -1;
          return ia.compareTo(ib);
        });
      } else {
        entries.sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );
      }

      sheet.appendRow([ex.TextCellValue(title)]);
      sheet.appendRow([
        ex.TextCellValue('Nama'),
        ex.TextCellValue('Jumlah'),
        ex.TextCellValue('Total'),
      ]);

      for (final e in entries) {
        sheet.appendRow([
          ex.TextCellValue(e.key),
          ex.IntCellValue(e.value['count'] ?? 0),
          ex.IntCellValue(e.value['amount'] ?? 0),
        ]);
      }
      sheet.appendRow([ex.TextCellValue('')]);
    }

    void writeAddons(String title, Map<String, Map<String, int>> map) {
      if (map.isEmpty) return;

      final entries = map.entries.toList()
        ..sort(
          (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
        );

      sheet.appendRow([ex.TextCellValue(title)]);
      sheet.appendRow([
        ex.TextCellValue('Nama'),
        ex.TextCellValue('Qty'),
        ex.TextCellValue('Total'),
      ]);

      for (final e in entries) {
        sheet.appendRow([
          ex.TextCellValue(e.key),
          ex.IntCellValue(e.value['qty'] ?? 0),
          ex.IntCellValue(e.value['amount'] ?? 0),
        ]);
      }
      sheet.appendRow([ex.TextCellValue('')]);
    }

    writeBreakdown(
      'BREAKDOWN METODE PEMBAYARAN',
      paymentBreakdown,
      isPayment: true,
    );
    writeBreakdown('BREAKDOWN STATUS PEMBAYARAN', statusBreakdown);
    writeAddons('BREAKDOWN ADD-ONS', addonsBreakdown);
    writeBreakdown('BREAKDOWN KASIR', cashierBreakdown);

    if (excel.sheets.keys.contains('Sheet1') && excel.sheets.keys.length > 1) {
      excel.delete('Sheet1');
    }

    final bytes = excel.encode();
    if (bytes == null) {
      if (!mounted) return;
      _showSnackSafe('❌ Gagal membuat file Excel');
      return;
    }

    final baseName =
        'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }
}
