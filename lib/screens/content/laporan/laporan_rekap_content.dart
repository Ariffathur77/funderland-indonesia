// lib/screens/content/laporan/laporan_rekap_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:developer' as developer;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReportDateType { daily, range }

class LaporanRekapContent extends StatefulWidget {
  const LaporanRekapContent({super.key});

  @override
  State<LaporanRekapContent> createState() => _LaporanRekapContentState();
}

class _LaporanRekapContentState extends State<LaporanRekapContent> {
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  bool _isLoading = false;
  double _downloadProgress = 0.0;
  String _progressMessage = '';

  static bool _tzInited = false;
  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  tz.TZDateTime _wibNow() =>
      tz.TZDateTime.from(DateTime.now().toUtc(), _jakarta());

  void _updateProgress(double p, String msg) {
    if (!mounted) return;
    setState(() {
      _downloadProgress = p;
      _progressMessage = msg;
    });
  }

  /// Role yang WAJIB verifikasi PIN sebelum download (backend menuntut PIN
  /// untuk semua role selain admin/superadmin)
  bool _requiresFinancePin() {
    try {
      final s = context.read<AuthBloc>().state;
      if (s is! AuthAuthenticated) return false;
      final roleLower = s.user.role.name.toLowerCase().trim();
      const kasirRoles = {'kasir', 'cashier', 'karyawan kasir', 'staff kasir'};
      return kasirRoles.contains(roleLower);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _ensureFinancePinVerified() async {
    if (!_requiresFinancePin()) return true;

    final controller = TextEditingController();
    final api = context.read<ApiClient>();
    bool submitting = false;

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Icon(Icons.lock_outline, color: Colors.blue.shade700),
                  const SizedBox(width: 10),
                  Text(
                    'Verifikasi PIN kasir',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Masukkan PIN otorisasi yang diberikan admin untuk mengunduh laporan ini.',
                    style: GoogleFonts.poppins(fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.robotoMono(
                      fontSize: 22,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      hintText: '••••••',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final pin = controller.text.trim();
                          if (pin.length != 6) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text('PIN harus 6 digit'),
                              ),
                            );
                            return;
                          }
                          setDialogState(() => submitting = true);
                          try {
                            final res = await api.verifyFinancePin(pin);
                            if (res['valid'] == true) {
                              Navigator.pop(dialogContext, true);
                            } else {
                              setDialogState(() => submitting = false);
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(content: Text('PIN salah')),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => submitting = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(content: Text('Gagal verifikasi: $e')),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Verifikasi'),
                ),
              ],
            );
          },
        );
      },
    );

    return ok ?? false;
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  String _startDateStr() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDate!);
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDateRange!.start);
    }
    return '';
  }

  String _endDateStr() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDate!);
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDateRange!.end);
    }
    return '';
  }

  String _dateDisplayText() {
    if (_reportDateType == ReportDateType.daily) {
      return _selectedDate == null
          ? 'Pilih Tanggal'
          : DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!);
    }
    return _selectedDateRange == null
        ? 'Pilih Range Tanggal'
        : '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
              ' – ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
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

  Future<void> _generateReport() async {
    if (_isLoading || !_isDateSelected()) return;

    // Validasi range (max 90 hari)
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final diff = _selectedDateRange!.end
          .difference(_selectedDateRange!.start)
          .inDays;
      if (diff > 90) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('❌ Maksimal range 90 hari')),
        );
        return;
      }
    }

    final pinOk = await _ensureFinancePinVerified();
    if (!pinOk) return;

    setState(() {
      _isLoading = true;
      _downloadProgress = 0.0;
      _progressMessage = 'Menghubungi server...';
    });

    try {
      final api = context.read<ApiClient>();
      final format = _selectedFormat.toLowerCase();

      final queryParams = <String, String>{
        'start_date': _startDateStr(),
        'end_date': _endDateStr(),
        'format': format,
      };

      developer.log('Rekap export: $queryParams', name: 'LaporanRekap');
      _updateProgress(0.2, 'Mengunduh laporan...');

      final bytes = await api.downloadWithProgress(
        '/reports/rekap/export',
        queryParameters: queryParams,
        useCustomerToken: false,
        onProgress: (received, total, speed) {
          if (total > 0) {
            final pct = (received / total * 100).toInt();
            String speedText;
            if (speed >= 1024 * 1024)
              speedText = '${(speed / (1024 * 1024)).toStringAsFixed(1)} MB/s';
            else if (speed >= 1024)
              speedText = '${(speed / 1024).toStringAsFixed(1)} KB/s';
            else
              speedText = '${speed.toStringAsFixed(0)} B/s';
            setState(() {
              _downloadProgress = received / total;
              _progressMessage = 'Mengunduh: $pct% • $speedText';
            });
          }
        },
      );

      if (bytes.isEmpty) throw Exception('File kosong — tidak ada data');

      _updateProgress(0.85, 'Menyimpan file...');

      final fileExt = format == 'excel' ? 'xlsx' : 'pdf';
      final mimeType = format == 'excel'
          ? MimeType.microsoftExcel
          : MimeType.pdf;
      final baseName =
          'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: bytes,
        ext: fileExt,
        mimeType: mimeType,
      );

      _updateProgress(1.0, 'Berhasil diunduh');

      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade600, size: 28),
              const SizedBox(width: 12),
              Text(
                'Berhasil',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          content: Text(
            'Laporan Rekap ${_selectedFormat.toUpperCase()} berhasil diunduh!',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } catch (e, st) {
      developer.log('Rekap error: $e\n$st', name: 'LaporanRekap');
      if (!mounted) return;
      String msg = 'Gagal mengunduh laporan';
      if (e.toString().contains('timeout'))
        msg = 'Timeout — coba kurangi periode';
      else if (e.toString().contains('kosong'))
        msg = 'Tidak ada data untuk periode ini';
      else
        msg = 'Error: $e';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ $msg')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── UI ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    final isMobileSmall = device == DeviceSize.mobileSmall;
    final isMobile = device == DeviceSize.mobile || isMobileSmall;
    final isTablet = device == DeviceSize.tablet;
    final isDesktop = device == DeviceSize.desktop;
    final hPad = isDesktop ? 40.0 : (isTablet ? 28.0 : 16.0);
    final vPad = isMobile ? 16.0 : 24.0;

    final accent = Colors.orange.shade700;

    Widget card({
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

    InputDecoration inputDec({String? label, String? hint, IconData? prefix}) =>
        InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: Colors.grey.shade50,
          isDense: true,
          prefixIcon: prefix == null
              ? null
              : Icon(prefix, size: 18, color: Colors.grey.shade700),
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
            borderSide: BorderSide(color: accent, width: 1.4),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
        );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header ─────────────────────────────────────────────────────────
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
                  color: accent,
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
                      'Rekap ringkasan transaksi: metode bayar, kasir, lokasi, event & add-ons.',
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

        // ── Format & Tanggal ───────────────────────────────────────────────
        card(
          title: 'Format & Periode',
          subtitle: 'Pilih format file dan tentukan periode laporan.',
          icon: Icons.event_available_rounded,
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildFormatField(inputDec)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildDateSection(inputDec, isMobile)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFormatField(inputDec),
                    const SizedBox(height: 16),
                    _buildDateSection(inputDec, isMobile),
                  ],
                ),
        ),

        const SizedBox(height: 18),

        // ── Download CTA ───────────────────────────────────────────────────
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
                      _isLoading
                          ? (_progressMessage.isNotEmpty
                                ? _progressMessage
                                : 'Memuat...')
                          : (_isDateSelected()
                                ? 'Siap download laporan'
                                : 'Pilih tanggal/periode agar tombol aktif.'),
                      style: GoogleFonts.poppins(
                        fontSize: isMobileSmall ? 11 : 12,
                        color: _isLoading
                            ? Colors.orange.shade700
                            : Colors.grey.shade600,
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
                  backgroundColor: accent,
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

        // ── Progress ───────────────────────────────────────────────────────
        if (_isLoading) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Proses Download',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                    Text(
                      '${(_downloadProgress * 100).toInt()}%',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _downloadProgress,
                    backgroundColor: Colors.orange.shade100,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _progressMessage,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.orange.shade700,
                  ),
                ),
              ],
            ),
          ),
        ],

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

  Widget _buildFormatField(
    InputDecoration Function({String? label, String? hint, IconData? prefix})
    inputDec,
  ) {
    return DropdownButtonFormField<String>(
      value: _selectedFormat,
      isExpanded: true,
      items: const [
        DropdownMenuItem(value: 'PDF', child: Text('PDF')),
        DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
      ],
      onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
      decoration: inputDec(
        label: 'Format Laporan',
        hint: 'Pilih format',
        prefix: Icons.description_rounded,
      ),
    );
  }

  Widget _buildDateSection(
    InputDecoration Function({String? label, String? hint, IconData? prefix})
    inputDec,
    bool isMobile,
  ) {
    final seg = SegmentedButton<ReportDateType>(
      segments: const [
        ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
        ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
      ],
      selected: {_reportDateType},
      onSelectionChanged: (s) => setState(() {
        _reportDateType = s.first;
        _selectedDate = null;
        _selectedDateRange = null;
      }),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tipe Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        isMobile
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 280),
                  child: seg,
                ),
              )
            : seg,
        const SizedBox(height: 12),
        InkWell(
          onTap: _pickDate,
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
                    _dateDisplayText(),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: GoogleFonts.poppins(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_reportDateType == ReportDateType.range) ...[
          const SizedBox(height: 6),
          Text(
            'Maksimal 90 hari',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ],
    );
  }
}
