// lib/screens/content/laporan/laporan_per_kasir_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'dart:developer' as developer;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum KasirReportDateType { daily, range }

class LaporanPerKasirContent extends StatefulWidget {
  const LaporanPerKasirContent({super.key});

  @override
  State<LaporanPerKasirContent> createState() => _LaporanPerKasirContentState();
}

class _LaporanPerKasirContentState extends State<LaporanPerKasirContent> {
  // ── State ────────────────────────────────────────────────────────────────
  String _selectedFormat = 'PDF';
  KasirReportDateType _dateType = KasirReportDateType.daily;

  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  // Kasir list & selection
  List<Map<String, dynamic>> _kasirList = [];
  String? _selectedKasirId;
  String? _selectedKasirName;
  bool _kasirLoading = false;

  // Lokasi filter (sama seperti laporan_penjualan & laporan_per_shift)
  bool _includeLokasi = false;
  List<dynamic> _locations = [];
  String? _selectedLokasiId;

  // Event filter (sama seperti laporan_penjualan & laporan_per_shift)
  String? _selectedEventId;
  String? _selectedEventName;
  List<dynamic> _activeEvents = [];
  bool _loadingEvents = false;

  bool _isLoading = false;
  double _downloadProgress = 0.0;
  String _progressMessage = '';

  // ── Timezone ─────────────────────────────────────────────────────────────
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

  // ── Role helpers ─────────────────────────────────────────────────────────
  bool _isAdminOrSuperadmin() {
    try {
      final s = context.read<AuthBloc>().state;
      if (s is AuthAuthenticated) {
        final role = s.user.role.name.toLowerCase();
        return role == 'admin' ||
            role == 'superadmin' ||
            role == 'finance' ||
            role.contains('admin');
      }
    } catch (_) {}
    return false;
  }

  Map<String, String>? _currentUserInfo() {
    try {
      final s = context.read<AuthBloc>().state;
      if (s is AuthAuthenticated) {
        return {
          'id': s.user.id.toString(),
          'name': s.user.name.isNotEmpty ? s.user.name : s.user.username,
        };
      }
    } catch (_) {}
    return null;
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
                    'Verifikasi PIN Kasir',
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

  // ── Init ─────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _jakarta();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadKasirList();
      _loadLocations();
    });
  }

  // Role yang boleh tampil di dropdown kasir (exclude customer)
  static const _allowedRoles = {
    'kasir',
    'cashier',
    'admin',
    'administrator',
    'superadmin',
    'super_admin',
    'super admin',
  };

  bool _isAllowedRole(dynamic u) {
    String role = '';
    try {
      final r = u['role'];
      if (r is String) {
        role = r;
      } else if (r is Map) {
        role = (r['name'] ?? r['slug'] ?? r['code'] ?? '').toString();
      }
    } catch (_) {}

    if (role.isEmpty) {
      role = (u['role_name'] ?? u['user_role'] ?? u['type'] ?? '').toString();
    }

    role = role.trim().toLowerCase();
    if (role.isEmpty) return false;
    if (_allowedRoles.contains(role)) return true;
    if (role.contains('kasir') || role.contains('cashier')) return true;
    if (role.contains('admin')) return true;
    return false;
  }

  Future<void> _loadKasirList() async {
    setState(() => _kasirLoading = true);
    try {
      if (!_isAdminOrSuperadmin()) {
        final info = _currentUserInfo();
        if (info != null) {
          setState(() {
            _kasirList = [
              {'id': info['id'], 'name': info['name']},
            ];
            _selectedKasirId = info['id'];
            _selectedKasirName = info['name'];
            _kasirLoading = false;
          });
        } else {
          setState(() => _kasirLoading = false);
        }
        return;
      }

      final api = context.read<ApiClient>();
      final res = await api.get('/users?limit=200', useCustomerToken: false);

      final data = res['data'];
      List<dynamic> users = [];
      if (data is List) {
        users = data;
      } else if (data is Map) {
        users = (data['users'] ?? data['data'] ?? []) as List;
      }

      final allowed = users.where(_isAllowedRole).toList();

      developer.log(
        'Kasir list: ${allowed.length} allowed dari ${users.length} total',
        name: 'LaporanPerKasir',
      );

      setState(() {
        _kasirList =
            allowed
                .map<Map<String, dynamic>>((u) {
                  final id = (u['id'] ?? u['user_id'] ?? '').toString();
                  final name = (u['name'] ?? u['username'] ?? '-').toString();
                  return {'id': id, 'name': name};
                })
                .where((u) => u['id'].isNotEmpty)
                .toList()
              ..sort(
                (a, b) => (a['name'] as String).toLowerCase().compareTo(
                  (b['name'] as String).toLowerCase(),
                ),
              );
        _kasirLoading = false;
      });
    } catch (e) {
      developer.log('_loadKasirList error: $e', name: 'LaporanPerKasir');
      final info = _currentUserInfo();
      if (info != null && mounted) {
        setState(() {
          _kasirList = [
            {'id': info['id'], 'name': info['name']},
          ];
          _selectedKasirId = info['id'];
          _selectedKasirName = info['name'];
          _kasirLoading = false;
        });
      } else if (mounted) {
        setState(() => _kasirLoading = false);
      }
    }
  }

  // ── Load Locations (sama seperti laporan_per_shift) ──────────────────────
  Future<void> _loadLocations() async {
    try {
      final locationRepository = context.read<EventLocationRepository>();
      final locs = await locationRepository.getEventLocations();
      if (mounted) setState(() => _locations = locs);
    } catch (e) {
      developer.log('_loadLocations error: $e', name: 'LaporanPerKasir');
      if (mounted) setState(() => _locations = []);
    }
  }

  // ── Load Active Events (sama seperti laporan_per_shift & laporan_penjualan) ──
  Future<void> _loadActiveEvents() async {
    if (!_isDateSelected()) return;

    final startStr = _startDateStr();
    final endStr = _endDateStr();
    if (startStr.isEmpty || endStr.isEmpty) return;

    setState(() {
      _loadingEvents = true;
      _selectedEventId = null;
      _selectedEventName = null;
    });

    try {
      final api = context.read<ApiClient>();
      final params = <String, String>{
        'start_date': startStr,
        'end_date': endStr,
      };
      if (_includeLokasi && (_selectedLokasiId ?? '').isNotEmpty) {
        params['location_id'] = _selectedLokasiId!;
      }

      final res = await api.get(
        '/reports/events/active',
        queryParameters: params,
        useCustomerToken: false,
      );

      List<dynamic> events = [];
      if (res is Map) {
        final data = res['data'];
        if (data is Map) {
          final inner = data['data'];
          if (inner is Map) {
            final ev = inner['events'];
            if (ev is List) events = ev;
          }
        }
      }

      if (!mounted) return;
      setState(() => _activeEvents = events);
    } catch (e) {
      developer.log('Load active events error: $e', name: 'LaporanPerKasir');
      if (!mounted) return;
      setState(() => _activeEvents = []);
    } finally {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
    }
  }

  // ── Date helpers ─────────────────────────────────────────────────────────
  bool _isReady() => _isDateSelected() && _selectedKasirId != null;

  bool _isDateSelected() {
    if (_dateType == KasirReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  String _startDateStr() {
    if (_dateType == KasirReportDateType.daily && _selectedDate != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDate!);
    }
    if (_dateType == KasirReportDateType.range && _selectedDateRange != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDateRange!.start);
    }
    return '';
  }

  String _endDateStr() {
    if (_dateType == KasirReportDateType.daily && _selectedDate != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDate!);
    }
    if (_dateType == KasirReportDateType.range && _selectedDateRange != null) {
      return DateFormat('yyyy-MM-dd').format(_selectedDateRange!.end);
    }
    return '';
  }

  String _dateDisplayText() {
    if (_dateType == KasirReportDateType.daily) {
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
    if (_dateType == KasirReportDateType.daily) {
      final d = await showDatePicker(
        context: context,
        initialDate: _selectedDate ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
      );
      if (d != null) {
        setState(() => _selectedDate = d);
        _loadActiveEvents();
      }
    } else {
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        initialDateRange: _selectedDateRange,
      );
      if (r != null) {
        setState(() => _selectedDateRange = r);
        _loadActiveEvents();
      }
    }
  }

  // ── Download ─────────────────────────────────────────────────────────────
  Future<void> _generateReport() async {
    if (_isLoading || !_isReady()) return;

    final pinOk = await _ensureFinancePinVerified();
    if (!pinOk) return;

    if (_dateType == KasirReportDateType.range && _selectedDateRange != null) {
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

    setState(() {
      _isLoading = true;
      _downloadProgress = 0.0;
      _progressMessage = 'Menghubungi server...';
    });

    try {
      final api = context.read<ApiClient>();
      final fmt = _selectedFormat.toLowerCase();

      final qp = <String, String>{
        'start_date': _startDateStr(),
        'end_date': _endDateStr(),
        'format': fmt,
        'user_id': _selectedKasirId!,
      };

      // ── Filter Lokasi (sama seperti laporan_per_shift) ──
      if (_includeLokasi &&
          _selectedLokasiId != null &&
          _selectedLokasiId!.trim().isNotEmpty) {
        qp['location_id'] = _selectedLokasiId!.trim();
      }

      // ── Filter Event (sama seperti laporan_penjualan & laporan_per_shift) ──
      if ((_selectedEventId ?? '').trim().isNotEmpty) {
        qp['event_id'] = _selectedEventId!.trim();
      }

      developer.log('Kasir export: $qp', name: 'LaporanPerKasir');
      _updateProgress(0.2, 'Memuat data kasir...');

      final bytes = await api.downloadWithProgress(
        '/reports/kasir/export',
        queryParameters: qp,
        useCustomerToken: false,
        onProgress: (received, total, speed) {
          if (total > 0) {
            final pct = (received / total * 100).toInt();
            String spd;
            if (speed >= 1024 * 1024) {
              spd = '${(speed / (1024 * 1024)).toStringAsFixed(1)} MB/s';
            } else if (speed >= 1024) {
              spd = '${(speed / 1024).toStringAsFixed(1)} KB/s';
            } else {
              spd = '${speed.toStringAsFixed(0)} B/s';
            }
            setState(() {
              _downloadProgress = received / total;
              _progressMessage = 'Mengunduh: $pct% • $spd';
            });
          }
        },
      );

      if (bytes.isEmpty) throw Exception('File kosong — tidak ada data');
      _updateProgress(0.9, 'Menyimpan file...');

      final ext = fmt == 'excel' ? 'xlsx' : 'pdf';
      final mime = fmt == 'excel' ? MimeType.microsoftExcel : MimeType.pdf;
      final name =
          'laporan_kasir_${_selectedKasirName ?? "kasir"}_'
          '${DateFormat("yyyyMMdd_HHmm").format(_wibNow())}';

      await FileSaver.instance.saveFile(
        name: name,
        bytes: bytes,
        ext: ext,
        mimeType: mime,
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
            'Laporan Kasir ${_selectedKasirName ?? ""} berhasil diunduh!',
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
      developer.log('Kasir export error: $e\n$st', name: 'LaporanPerKasir');
      if (!mounted) return;
      String msg = 'Gagal mengunduh laporan';
      if (e.toString().contains('timeout')) {
        msg = 'Timeout — coba kurangi periode';
      } else if (e.toString().contains('kosong')) {
        msg = 'Tidak ada data untuk kasir/periode ini';
      } else {
        msg = 'Error: $e';
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ $msg')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _updateProgress(double p, String msg) {
    if (!mounted) return;
    setState(() {
      _downloadProgress = p;
      _progressMessage = msg;
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    final isMobileSmall = device == DeviceSize.mobileSmall;
    final isMobile = device == DeviceSize.mobile || isMobileSmall;
    final isTablet = device == DeviceSize.tablet;
    final isDesktop = device == DeviceSize.desktop;
    final hPad = isDesktop ? 40.0 : (isTablet ? 28.0 : 16.0);
    final vPad = isMobile ? 16.0 : 24.0;
    final accent = Colors.blue.shade700;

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

    Widget toggleRow({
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

    // ── Kasir dropdown ────────────────────────────────────────────────────
    Widget kasirDropdown() {
      if (_kasirLoading) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(14),
            color: Colors.grey.shade50,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: accent),
              ),
              const SizedBox(width: 12),
              Text(
                'Memuat daftar kasir...',
                style: GoogleFonts.poppins(fontSize: 13),
              ),
            ],
          ),
        );
      }
      if (_kasirList.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange.shade700,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tidak ada kasir tersedia.',
                  style: GoogleFonts.poppins(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: _loadKasirList,
                child: Text(
                  'Refresh',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return DropdownButtonFormField<String>(
        value: _selectedKasirId,
        isExpanded: true,
        hint: Text('Pilih Kasir', style: GoogleFonts.poppins(fontSize: 13)),
        items: _kasirList.map<DropdownMenuItem<String>>((k) {
          return DropdownMenuItem<String>(
            value: k['id'].toString(),
            child: Text(
              k['name'].toString(),
              style: GoogleFonts.poppins(fontSize: 13),
            ),
          );
        }).toList(),
        onChanged: (v) {
          setState(() {
            _selectedKasirId = v;
            _selectedKasirName = _kasirList
                .firstWhere(
                  (k) => k['id'].toString() == v,
                  orElse: () => {'name': '-'},
                )['name']
                .toString();
          });
        },
        decoration: inputDec(label: 'Kasir', prefix: Icons.person_rounded),
      );
    }

    // ── Lokasi dropdown (sama seperti laporan_per_shift) ──────────────────
    Widget lokasiDropdown() {
      if (_locations.isEmpty) {
        return Text(
          'Data lokasi belum tersedia',
          style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 12),
        );
      }
      String locId(dynamic l) =>
          (l?.id ?? (l is Map ? l['id'] : null) ?? '').toString().trim();
      String locName(dynamic l) =>
          (l?.name ?? (l is Map ? l['name'] : null) ?? '').toString().trim();
      final items = _locations
          .map((l) {
            final id = locId(l);
            if (id.isEmpty) return null;
            return DropdownMenuItem<String>(
              value: id,
              child: Text(
                locName(l).isEmpty ? '-' : locName(l),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            );
          })
          .whereType<DropdownMenuItem<String>>()
          .toList();
      return DropdownButtonFormField<String>(
        isExpanded: true,
        value: _selectedLokasiId,
        hint: const Text('Pilih lokasi (opsional)'),
        items: items,
        onChanged: (v) => setState(() {
          _selectedLokasiId = v;
          _selectedEventId = null;
          _selectedEventName = null;
          if (_isDateSelected()) _loadActiveEvents();
        }),
        decoration: inputDec(
          label: 'Lokasi',
          hint: 'Kosong = semua lokasi',
          prefix: Icons.location_on_rounded,
        ),
      );
    }

    // ── Event dropdown (sama seperti laporan_penjualan & laporan_per_shift) ─
    Widget eventDropdown() {
      if (_loadingEvents) {
        return Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              'Memuat event...',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        );
      }
      if (_activeEvents.isEmpty) {
        return Text(
          _isDateSelected()
              ? 'Tidak ada event pada periode ini'
              : 'Pilih tanggal dulu',
          style: GoogleFonts.poppins(color: Colors.grey.shade500, fontSize: 12),
        );
      }

      String evId(dynamic e) => (e is Map ? e['id'] : null)?.toString() ?? '';
      String evName(dynamic e) =>
          (e is Map ? e['name'] : null)?.toString() ?? '';

      final items = _activeEvents
          .where((e) => evId(e).isNotEmpty)
          .map(
            (e) => DropdownMenuItem<String>(
              value: evId(e),
              child: Text(
                evName(e).isEmpty ? '-' : evName(e),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          )
          .toList();

      return DropdownButtonFormField<String>(
        value: _selectedEventId,
        isExpanded: true,
        hint: const Text('Semua event (opsional)'),
        items: items,
        onChanged: (v) => setState(() {
          _selectedEventId = v;
          _selectedEventName = v != null
              ? evName(
                  _activeEvents.firstWhere(
                    (e) => evId(e) == v,
                    orElse: () => {},
                  ),
                )
              : null;
        }),
        decoration: inputDec(
          label: 'Filter Event',
          hint: 'Kosong = semua event',
          prefix: Icons.event_rounded,
        ),
      );
    }

    // ── Format dropdown ───────────────────────────────────────────────────
    Widget formatDropdown() => DropdownButtonFormField<String>(
      value: _selectedFormat,
      isExpanded: true,
      items: const [
        DropdownMenuItem(value: 'PDF', child: Text('PDF')),
        DropdownMenuItem(value: 'EXCEL', child: Text('Excel (.xlsx)')),
      ],
      onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
      decoration: inputDec(label: 'Format', prefix: Icons.description_rounded),
    );

    // ── Date section ──────────────────────────────────────────────────────
    Widget dateSection() {
      final seg = SegmentedButton<KasirReportDateType>(
        segments: const [
          ButtonSegment(
            value: KasirReportDateType.daily,
            label: Text('Harian'),
          ),
          ButtonSegment(
            value: KasirReportDateType.range,
            label: Text('Periode'),
          ),
        ],
        selected: {_dateType},
        onSelectionChanged: (s) => setState(() {
          _dateType = s.first;
          _selectedDate = null;
          _selectedDateRange = null;
          _activeEvents = [];
          _selectedEventId = null;
          _selectedEventName = null;
        }),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tipe Laporan',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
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
          if (_dateType == KasirReportDateType.range) ...[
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

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header ────────────────────────────────────────────────────────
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
                  color: accent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.badge_rounded,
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
                      'Laporan Penjualan Per Kasir',
                      style: GoogleFonts.poppins(
                        fontSize: isDesktop ? 28 : (isTablet ? 26 : 22),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Detail transaksi, rincian pembayaran, performa harian per kasir.',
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

        // ── Card: Filter (Lokasi + Event) — hanya admin/superadmin ────────
        if (_isAdminOrSuperadmin()) ...[
          card(
            title: 'Filter Data',
            subtitle: 'Filter lokasi dan event akan dikirim ke server.',
            icon: Icons.filter_alt_rounded,
            child: Column(
              children: [
                toggleRow(
                  title: 'Filter Lokasi',
                  value: _includeLokasi,
                  onChanged: (v) => setState(() {
                    _includeLokasi = v;
                    if (!v) {
                      _selectedLokasiId = null;
                    }
                    if (_isDateSelected()) _loadActiveEvents();
                  }),
                ),
                if (_includeLokasi) ...[
                  const SizedBox(height: 10),
                  lokasiDropdown(),
                ],
                const SizedBox(height: 14),
                if (_isDateSelected()) ...[
                  Text(
                    'Filter Event',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  eventDropdown(),
                  if (_selectedEventId != null) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() {
                          _selectedEventId = null;
                          _selectedEventName = null;
                        }),
                        icon: const Icon(Icons.clear, size: 14),
                        label: Text(
                          'Reset filter event',
                          style: GoogleFonts.poppins(fontSize: 11),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // ── Card: Kasir + Format + Tanggal ─────────────────────────────────
        card(
          title: 'Kasir, Format & Periode',
          subtitle: 'Pilih kasir, format file, dan periode laporan.',
          icon: Icons.tune_rounded,
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          kasirDropdown(),
                          const SizedBox(height: 14),
                          formatDropdown(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(flex: 4, child: dateSection()),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    kasirDropdown(),
                    const SizedBox(height: 14),
                    formatDropdown(),
                    const SizedBox(height: 16),
                    dateSection(),
                  ],
                ),
        ),

        const SizedBox(height: 18),

        // ── CTA ───────────────────────────────────────────────────────────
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
                      'Download laporan kasir',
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
                          : !_isReady()
                          ? 'Pilih kasir & tanggal agar tombol aktif.'
                          : 'Kasir: ${_selectedKasirName ?? "-"} | ${_dateDisplayText()}',
                      style: GoogleFonts.poppins(
                        fontSize: isMobileSmall ? 11 : 12,
                        color: _isLoading ? accent : Colors.grey.shade600,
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
                onPressed: (_isLoading || !_isReady()) ? null : _generateReport,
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

        // ── Progress bar ──────────────────────────────────────────────────
        if (_isLoading) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade100),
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
                    backgroundColor: Colors.blue.shade100,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _progressMessage,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.blue.shade700,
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
          colors: [Colors.blue.shade50.withOpacity(0.3), Colors.white],
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isDesktop ? 1180 : 980),
            child: body,
          ),
        ),
      ),
    );
  }
}
