// lib/screens/content/laporan/laporan_penjualan_content.dart
// ignore_for_file: file_names, deprecated_member_use, unused_element

import 'dart:convert';

import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:funderland_indonesia/services/laporan_pdf_service.dart';
import 'package:funderland_indonesia/services/laporan_excel_service.dart';
import 'package:funderland_indonesia/models/laporan_penjualan_model.dart';

enum ReportDateType { daily, range }

class _AddOnInfo {
  final int total;
  final String detail;

  const _AddOnInfo({required this.total, required this.detail});
}

class _DetailRow {
  final String group;
  final DateTime wibDateTime;
  final String eventName;
  final int utamaQty;
  final int pendampingQty;
  final int total;
  final int scanQty;
  final bool printed;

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
  bool _includeKasir = true;
  bool _includeLokasi = false;

  String? _selectedKasirName;
  String? _selectedKasirId; // ✅ Store user ID directly
  String? _selectedLokasiId;

  // Event filter
  String? _selectedEventId;
  String? _selectedEventName;
  List<dynamic> _activeEvents = [];
  bool _loadingEvents = false;

  String _selectedFormat = 'PDF';

  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;
  TimeOfDay? _selectedStartTime; // Untuk jam di filter
  TimeOfDay? _selectedEndTime; // Untuk jam di filter

  bool _isLoading = false;
  double _downloadProgress = 0.0; // ✅ Progress indicator
  String _progressMessage = ''; // ✅ Message untuk progress

  // naik setiap klik download
  int? _activeReq; // request yang sedang aktif
  bool _exportOnceLock = false; // cegah export double pada Loaded ganda

  List<dynamic> _users = [];
  List<dynamic> _locations = [];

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
    return _payBucket(t) == 'MIDTRANS';
  }

  bool _isKasir() {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'kasir' ||
        roleLower == 'cashier' ||
        roleLower == 'karyawan kasir' ||
        roleLower == 'staff kasir';
  }

  /// Check if user is Admin or Super Admin - untuk menampilkan filter kasir
  bool _isAdminOrSuperAdmin() {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return false;
    final roleLower = authState.user.role.name.toLowerCase().trim();
    return roleLower == 'admin' ||
        roleLower == 'administrator' ||
        roleLower == 'super admin' ||
        roleLower == 'superadmin' ||
        roleLower == 'super-admin' ||
        roleLower == 'finance';
  }

  /// Role yang WAJIB verifikasi PIN sebelum download (backend menuntut PIN
  /// untuk semua role selain admin/superadmin)
  bool _requiresFinancePin() {
    return _isKasir();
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

  @override
  void initState() {
    super.initState();
    _jakarta();
    _loadUsersAndLocations();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isKasir()) {
        setState(() {
          _includeKasir = true;
          _includeLokasi = true;
        });
      }
    });
  }

  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepo = context.read<UserRepository>();
      final locRepo = context.read<EventLocationRepository>();
      final api = context.read<ApiClient>();

      List<dynamic>? staff;
      try {
        final dynamic dynRepo = userRepo;
        final dynamic res = await dynRepo.getStaffOptionsForReport();
        if (res is List) staff = res;
      } catch (_) {
        staff = null;
      }

      staff ??= await userRepo.getCashierOptionsForReport();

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
        } catch (_) {}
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

  Future<void> _loadActiveEvents() async {
    final startDate = _eventStartDate();
    final endDate = _eventEndDate();
    if (startDate == null || endDate == null) return;

    final startStr = DateFormat('yyyy-MM-dd').format(startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(endDate);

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
          final innerData = data['data']; // ← tambah ini
          if (innerData is Map) {
            final ev = innerData['events'];
            if (ev is List) events = ev;
          }
        }
      }

      if (!mounted) return;
      setState(() => _activeEvents = events);
    } catch (e) {
      developer.log('Load active events error: $e', name: 'LaporanPenjualan');
      if (!mounted) return;
      setState(() => _activeEvents = []);
    } finally {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
    }
  }

  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

  // =========================
  // ✅ NEW: Export using API (simpler - server generates file)
  // =========================
  Future<void> _exportViaApi({required String format}) async {
    try {
      // Validate date range (max 90 days for API)
      final startDate = _eventStartDate();
      final endDate = _eventEndDate();

      if (startDate == null || endDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih tanggal / periode terlebih dahulu'),
          ),
        );
        return;
      }

      final diff = endDate.difference(startDate).inDays;
      if (diff > 90) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('❌ Export maksimal 90 hari')),
        );
        return;
      }

      setState(() {
        _isLoading = true;
        _downloadProgress = 0.1;
        _progressMessage = 'Menghubungi server...';
      });

      // Build URL with query parameters
      final api = context.read<ApiClient>();
      final baseUrl = api.baseUrl;

      // Format dates for API (YYYY-MM-DD)
      final startDateStr = DateFormat('yyyy-MM-dd').format(startDate);
      final endDateStr = DateFormat('yyyy-MM-dd').format(endDate);

      // Build query parameters
      final queryParams = <String, String>{
        'start_date': startDateStr,
        'end_date': endDateStr,
        'format': format.toLowerCase(),
      };

      // Add optional filters
      if (_includeLokasi && (_selectedLokasiId ?? '').trim().isNotEmpty) {
        queryParams['location_id'] = _selectedLokasiId!.trim();
      }

      // For user_id, use the directly stored ID
      if (_includeKasir &&
          _selectedKasirId != null &&
          _selectedKasirId!.trim().isNotEmpty) {
        queryParams['user_id'] = _selectedKasirId!.trim();
      }

      // Event filter
      if ((_selectedEventId ?? '').trim().isNotEmpty) {
        queryParams['event_id'] = _selectedEventId!.trim();
      }

      // Build the full URL
      final uri = Uri.parse(
        '$baseUrl/reports/transactions/export',
      ).replace(queryParameters: queryParams);

      developer.log('Export API URL: $uri', name: 'LaporanPenjualan');

      setState(() {
        _downloadProgress = 0.2;
        _progressMessage = 'Mengunduh laporan...';
      });

      // Make the API request - using downloadWithProgress for real speed tracking
      final bytes = await api.downloadWithProgress(
        '/reports/transactions/export',
        queryParameters: queryParams.map((k, v) => MapEntry(k, v)),
        useCustomerToken: false,
        onProgress: (received, total, speedBytesPerSec) {
          if (total > 0) {
            final progress = received / total;

            // Format speed
            String speedText;
            if (speedBytesPerSec >= 1024 * 1024) {
              speedText =
                  '${(speedBytesPerSec / (1024 * 1024)).toStringAsFixed(2)} MB/s';
            } else if (speedBytesPerSec >= 1024) {
              speedText =
                  '${(speedBytesPerSec / 1024).toStringAsFixed(2)} KB/s';
            } else {
              speedText = '${speedBytesPerSec.toStringAsFixed(0)} B/s';
            }

            // Calculate ETA
            String etaText = '';
            if (speedBytesPerSec > 0) {
              final remainingBytes = total - received;
              final etaSeconds = remainingBytes / speedBytesPerSec;
              if (etaSeconds < 60) {
                etaText = ' (${etaSeconds.toStringAsFixed(0)}s tersisa)';
              } else {
                etaText =
                    ' (${(etaSeconds / 60).toStringAsFixed(1)} menit tersisa)';
              }
            }

            final percent = (progress * 100).toInt();
            setState(() {
              _downloadProgress = progress;
              _progressMessage = 'Mengunduh: $percent% • $speedText$etaText';
            });
          }
        },
      );

      setState(() {
        _downloadProgress = 0.8;
        _progressMessage = 'Menyimpan file...';
      });

      // Check if we got valid bytes (non-empty)
      if (bytes.isEmpty) {
        throw Exception('File kosong - tidak ada data untuk periode ini');
      }

      // Determine file extension and mime type
      final formatLower = format.toLowerCase();
      String fileExt; // Actual file extension
      String fileName;

      switch (formatLower) {
        case 'excel':
          fileExt = 'xlsx'; // Actual file extension
          fileName =
              'laporan_penjualan_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.$fileExt';
          break;
        case 'pdf':
          fileExt = 'pdf';
          fileName =
              'laporan_penjualan_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.$fileExt';
          break;
        case 'csv':
          fileExt = 'csv';
          fileName =
              'laporan_penjualan_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.$fileExt';
          break;
        default:
          fileExt = formatLower;
          fileName =
              'laporan_penjualan_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.$fileExt';
      }

      // Save the file
      await FileSaver.instance.saveFile(
        name: fileName.replaceAll('.$fileExt', ''),
        bytes: bytes,
        ext: fileExt, // Use actual file extension: 'xlsx', 'pdf', 'csv'
        mimeType: fileExt == 'xlsx'
            ? MimeType.microsoftExcel
            : fileExt == 'pdf'
            ? MimeType.pdf
            : MimeType.other,
      );

      setState(() {
        _downloadProgress = 1.0;
        _progressMessage = 'Berhasil diunduh';
      });

      if (!mounted) return;

      // Show success dialog
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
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
            'Laporan ${format.toUpperCase()} berhasil diunduh!',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } catch (e, stack) {
      developer.log('Export API Error: $e', name: 'LaporanPenjualan');
      developer.log('Stack: $stack', name: 'LaporanPenjualan');

      if (!mounted) return;

      String errorMsg = 'Gagal mengunduh laporan';

      // Handle specific errors
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Connection')) {
        errorMsg = 'Tidak ada koneksi internet';
      } else if (e.toString().contains('timeout')) {
        errorMsg = 'Permintaan timeout - coba lagi';
      } else if (e.toString().contains('10000')) {
        errorMsg =
            'Data terlalu banyak (max 10.000 baris) - coba kurangi periode';
      } else {
        errorMsg = 'Error: ${e.toString()}';
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ $errorMsg')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _activeReq = null;
        });
      }
    }
  }

  // Helper to get user ID from name (fallback)
  String? _getUserIdFromName(String? name) {
    if (name == null || name.trim().isEmpty) return null;

    final n = name.trim();

    try {
      final user = _users.firstWhere((u) {
        final un = (u?.name ?? (u is Map ? u['name'] : null) ?? '')
            .toString()
            .trim();
        return _norm(un) == _norm(n);
      });

      if (user is Map) {
        return _getUserId(user);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ✅ Get user ID from user object (handles both Map and Object types)
  String _getUserId(dynamic u) {
    if (u == null) return '';

    // Handle Map type (from JSON API response like _JsonMap)
    if (u is Map) {
      // Try different ID field names commonly used in APIs
      final candidates = <dynamic>[
        u['id'],
        u['ID'],
        u['user_id'],
        u['userId'],
        u['userID'],
        u['staff_id'],
        u['staffId'],
      ];
      for (final c in candidates) {
        if (c != null && c.toString().trim().isNotEmpty) {
          return c.toString().trim();
        }
      }
      return '';
    }

    // Handle object type (with properties)
    try {
      final dynU = u as dynamic;
      final candidates = <dynamic>[
        dynU.id,
        dynU.userId,
        dynU.user_id,
        dynU.staffId,
        dynU.staff_id,
      ];
      for (final c in candidates) {
        if (c != null && c.toString().trim().isNotEmpty) {
          return c.toString().trim();
        }
      }
    } catch (_) {
      // Ignore errors for object access
    }

    return '';
  }

  // ✅ Find user by ID
  Map<String, dynamic>? _findUserById(String id) {
    if (id.trim().isEmpty) return null;

    try {
      final user = _users.firstWhere((u) {
        return _getUserId(u) == id.trim();
      });

      if (user is Map) {
        return Map<String, dynamic>.from(user);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ✅ Get user name by ID
  String _getUserNameById(String id) {
    final user = _findUserById(id);
    if (user == null) return '';
    return user['name']?.toString() ?? '';
  }

  // =========================
  // ✅ GENERATE - Uses API export (with await)
  // =========================
  Future<void> _startGenerate() async {
    if (_isLoading) return;

    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih tanggal / periode terlebih dahulu'),
        ),
      );
      return;
    }

    final pinOk = await _ensureFinancePinVerified();
    if (!pinOk) return;

    // Use the new API approach - much simpler!
    final format = _selectedFormat.toLowerCase();

    if (format == 'pdf') {
      await _exportViaApi(format: 'pdf');
    } else if (format == 'excel' || format == 'xlsx') {
      await _exportViaApi(format: 'excel');
    } else {
      await _exportViaApi(format: 'csv');
    }
  }

  String _loggedInCashierName() {
    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final n = (st.user.name).toString().trim();
      if (n.isNotEmpty) return n;
      final u = (st.user.username).toString().trim();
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
        final n = (acc.first.name).toString().trim();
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

  /// Export Excel menggunakan FULL isolate - SEMUA proses di background thread
  /// Tidak akan lag karena TIDAK ada processing di main thread
  Future<void> _exportToExcelDetail3TableIsolate({
    required List<Transaction> transactions,
  }) async {
    try {
      developer.log(
        'Excel Export FULL ISOLATE: ${transactions.length} transactions',
        name: 'LaporanPenjualan',
      );

      if (transactions.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Tidak ada data untuk di-export ke Excel'),
          ),
        );
        return;
      }

      _updateProgress(0.1, 'Mengambil data transaksi...');

      // ✅ Fetch add-ons data FIRST (before creating rawTransactions)
      final addOnsListMapExcel = await _fetchAddOnsList(transactions);

      // Konversi Transaction ke Map untuk isolate
      // INCLUDE add-ons in each transaction's total
      final rawTransactions = transactions.map((tx) {
        // Use ticket_quantity (tx.qty) for Utama, companion_quantity (tx.companionQty) for Pendamping
        // Use grand_total for Total
        int utamaQty = tx.qty ?? 0; // ticket_quantity
        int companionQty = tx.companionQty ?? 0; // companion_quantity

        final isPrinted = tx.isPaid;

        final detailsList = tx.details
            .map(
              (detail) => {
                'qty': detail.qty,
                'companionQty': detail.companionQty,
              },
            )
            .toList();

        // Calculate add-ons total for this transaction
        final txId = _txIdInt(tx) ?? -1;
        final addItems = addOnsListMapExcel[txId] ?? const [];
        final addOnsTotal = _addonTotalFromList(addItems);

        return {
          'transactionDate': tx.transactionDate.toIso8601String(),
          'event_name': tx.eventName, // sesuai key API
          'customerName': tx.customerName ?? '-',
          'customerPhone': tx.customerPhone ?? '',
          'cashierDisplay': tx.cashierDisplay,
          'lokasiName': tx.lokasiName,
          'paymentMethod': tx.paymentMethod ?? '',
          'paymentStatus': tx.paymentStatus,
          'grandTotal': tx.grandTotal ?? 0,
          'isPrinted': isPrinted,
          'items': detailsList,
          'utama_qty': utamaQty, // ticket_quantity
          'companion_qty': companionQty, // companion_quantity
          'total':
              (tx.grandTotal ?? 0) + addOnsTotal, // INCLUDE add-ons in total
          'addOnsTotal': addOnsTotal, // Add-ons amount for this transaction
          'scan':
              tx.usedTicketCount, // total scanned tickets (utama + pendamping)
          'cashReceived':
              tx.cashReceived ?? 0, // cash received for payment categorization
          'isPaid': tx.isPaid, // payment status for payment categorization
        };
      }).toList();

      _updateProgress(0.2, 'Memproses data di background...');

      // Filter dates
      String startDateIso = '';
      String endDateIso = '';
      bool filterByDate = false;

      if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
        final start = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          _selectedStartTime?.hour ?? 0,
          _selectedStartTime?.minute ?? 0,
        );
        final end = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          (_selectedEndTime ?? _selectedStartTime)?.hour ?? 23,
          (_selectedEndTime ?? _selectedStartTime)?.minute ?? 59,
        );
        startDateIso = start.toIso8601String();
        endDateIso = end.toIso8601String();
        filterByDate = true;
      } else if (_reportDateType == ReportDateType.range &&
          _selectedDateRange != null) {
        final start = DateTime(
          _selectedDateRange!.start.year,
          _selectedDateRange!.start.month,
          _selectedDateRange!.start.day,
          _selectedStartTime?.hour ?? 0,
          _selectedStartTime?.minute ?? 0,
        );
        final end = DateTime(
          _selectedDateRange!.end.year,
          _selectedDateRange!.end.month,
          _selectedDateRange!.end.day,
          _selectedEndTime?.hour ?? 23,
          _selectedEndTime?.minute ?? 59,
        );
        startDateIso = start.toIso8601String();
        endDateIso = end.toIso8601String();
        filterByDate = true;
      }

      final cashierName = _loggedInCashierName();
      final periodeText = _periodeWibTextForDisplay();

      final uniqueEvents = transactions
          .map((t) => t.eventName)
          .toSet()
          .toList();
      final eventText = uniqueEvents.isEmpty ? '-' : uniqueEvents.join(', ');

      final exportDate = DateFormat(
        'dd/MM/yyyy HH:mm:ss',
        'id_ID',
      ).format(tz.TZDateTime.now(_jakarta()));

      _updateProgress(0.3, 'Generate Excel di background thread...');

      // ✅ Calculate totals for Excel
      int totalRevenueExcel = 0;
      int totalAddonsRevenueExcel = 0;

      for (final t in transactions) {
        final id = _txIdInt(t) ?? -1;
        final addItems = addOnsListMapExcel[id] ?? const [];
        final addAmount = _addonTotalFromList(addItems);
        totalAddonsRevenueExcel += addAmount;
        totalRevenueExcel += (t.grandTotal ?? 0) + addAmount;
      }

      // ✅ Calculate breakdowns for Excel
      final paymentBreakdownExcel = _calculatePaymentBreakdown(
        transactions,
        addOnsListMapExcel,
      );
      final statusBreakdownExcel = _calculateStatusBreakdown(transactions);
      final addonsBreakdownExcel = _calculateAddonsBreakdown(
        transactions,
        addOnsListMapExcel,
      );
      final cashierBreakdownExcel = _calculateCashierBreakdown(
        transactions,
        addOnsListMapExcel,
      );

      final params = ExcelParams(
        rawTransactions: rawTransactions,
        cashierName: cashierName,
        periodeText: periodeText,
        eventText: eventText,
        exportDate: exportDate,
        filterByDate: filterByDate,
        startDateIso: startDateIso,
        endDateIso: endDateIso,
        filterByCashier: _includeKasir,
        cashierFilter: _selectedKasirName ?? '',
        filterByLocation: _includeLokasi,
        locationFilter: _selectedLokasiId ?? '',
        totalTransactions: transactions.length,
        totalRevenue: totalRevenueExcel,
        totalAddonsRevenue: totalAddonsRevenueExcel,
        paymentBreakdown: paymentBreakdownExcel,
        statusBreakdown: statusBreakdownExcel,
        addonsBreakdown: addonsBreakdownExcel,
        cashierBreakdown: cashierBreakdownExcel,
      );

      // Jalankan Excel generation LENGKAP di isolate (filter + proses + generate)
      final bytes = await compute(generateExcelInIsolate, params);

      _updateProgress(0.8, 'Menyimpan file Excel...');

      final baseName =
          'laporan_detail_penjualan_${DateFormat('yyyyMMdd_HHmm').format(tz.TZDateTime.now(_jakarta()))}';

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: bytes,
        ext: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );

      _updateProgress(1.0, 'Excel berhasil diunduh');

      if (!mounted) return;

      // Tampilkan dialog sukses
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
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
            'Laporan Excel berhasil diunduh!',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } catch (e, stack) {
      developer.log('Excel Export Error: $e', name: 'LaporanPenjualan');
      developer.log('Stack: $stack', name: 'LaporanPenjualan');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat Excel: $e')));
    }
  }

  /// Helper untuk update progress
  void _updateProgress(double progress, String message) {
    if (!mounted) return;
    setState(() {
      _downloadProgress = progress;
      _progressMessage = message;
    });
  }

  Future<void> _exportToPDFDetail3TableFullIsolate({
    required List<Transaction> transactions,
    required String cashierName,
    required String periodeText,
    required String eventText,
  }) async {
    try {
      developer.log(
        'PDF Export FULL ISOLATE: ${transactions.length} transactions',
        name: 'LaporanPenjualan',
      );

      _updateProgress(0.1, 'Mengambil data transaksi...');

      // STEP 1: Batasi jumlah transaksi (maksimal 10000)
      final limitedTransactions = transactions.length > 10000
          ? transactions.sublist(0, 10000)
          : transactions;

      print(
        '🔍 UI DEBUG - Processing ${limitedTransactions.length} transactions (limited from ${transactions.length})',
      );

      // ✅ Fetch add-ons data FIRST (before creating rawTransactions)
      final addOnsListMap = await _fetchAddOnsList(limitedTransactions);

      // Konversi Transaction ke Map untuk isolate - OPTIMASI: tanpa detailsList
      // INCLUDE add-ons in each transaction's total
      final rawTransactions = limitedTransactions.map((tx) {
        // Use ticket_quantity (tx.qty) for Utama, companion_quantity (tx.companionQty) for Pendamping
        // Use grand_total for Total
        int utamaQty = tx.qty ?? 0; // ticket_quantity
        int companionQty = tx.companionQty ?? 0; // companion_quantity

        final isPrinted = tx.isPaid;

        // Calculate add-ons total for this transaction
        final txId = _txIdInt(tx) ?? -1;
        final addItems = addOnsListMap[txId] ?? const [];
        final addOnsTotal = _addonTotalFromList(addItems);

        return {
          'transactionDate': tx.transactionDate.toIso8601String(),
          'event_name': tx.eventName, // sesuai key API
          'customerName': tx.customerName ?? '-',
          'customerPhone': tx.customerPhone ?? '',
          'cashierDisplay': tx.cashierDisplay,
          'lokasiName': tx.lokasiName,
          'paymentMethod': tx.paymentMethod ?? '',
          'paymentStatus': tx.paymentStatus,
          'grandTotal': tx.grandTotal ?? 0,
          'isPrinted': isPrinted,
          'utama_qty': utamaQty, // ticket_quantity
          'companion_qty': companionQty, // companion_quantity
          'total':
              (tx.grandTotal ?? 0) + addOnsTotal, // INCLUDE add-ons in total
          'addOnsTotal': addOnsTotal, // Add-ons amount for this transaction
          'scan':
              tx.usedTicketCount, // total scanned tickets (utama + pendamping)
          'cashReceived':
              tx.cashReceived ?? 0, // cash received for payment categorization
          'isPaid': tx.isPaid, // payment status for payment categorization
        };
      }).toList();

      _updateProgress(0.2, 'Memproses data di background...');

      String startDateIso = '';
      String endDateIso = '';
      bool filterByDate = false;

      if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
        final start = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          _selectedStartTime?.hour ?? 0,
          _selectedStartTime?.minute ?? 0,
        );
        final end = DateTime(
          _selectedDate!.year,
          _selectedDate!.month,
          _selectedDate!.day,
          (_selectedEndTime ?? _selectedStartTime)?.hour ?? 23,
          (_selectedEndTime ?? _selectedStartTime)?.minute ?? 59,
        );
        startDateIso = start.toIso8601String();
        endDateIso = end.toIso8601String();
        filterByDate = true;
      } else if (_reportDateType == ReportDateType.range &&
          _selectedDateRange != null) {
        final start = DateTime(
          _selectedDateRange!.start.year,
          _selectedDateRange!.start.month,
          _selectedDateRange!.start.day,
          _selectedStartTime?.hour ?? 0,
          _selectedStartTime?.minute ?? 0,
        );
        final end = DateTime(
          _selectedDateRange!.end.year,
          _selectedDateRange!.end.month,
          _selectedDateRange!.end.day,
          _selectedEndTime?.hour ?? 23,
          _selectedEndTime?.minute ?? 59,
        );
        startDateIso = start.toIso8601String();
        endDateIso = end.toIso8601String();
        filterByDate = true;
      }

      final exportDate = DateFormat(
        'dd/MM/yyyy HH:mm:ss',
        'id_ID',
      ).format(tz.TZDateTime.now(_jakarta()));

      // ✅ Calculate totals
      int totalRevenue = 0;
      int totalAddonsRevenue = 0;

      for (final t in limitedTransactions) {
        final id = _txIdInt(t) ?? -1;
        final addItems = addOnsListMap[id] ?? const [];
        final addAmount = _addonTotalFromList(addItems);
        totalAddonsRevenue += addAmount;
        totalRevenue += (t.grandTotal ?? 0) + addAmount;
      }

      // ✅ Calculate breakdowns
      final paymentBreakdown = _calculatePaymentBreakdown(
        limitedTransactions,
        addOnsListMap,
      );
      final statusBreakdown = _calculateStatusBreakdown(limitedTransactions);
      final addonsBreakdown = _calculateAddonsBreakdown(
        limitedTransactions,
        addOnsListMap,
      );
      final cashierBreakdown = _calculateCashierBreakdown(
        limitedTransactions,
        addOnsListMap,
      );

      final params = LaporanPdfParams(
        rawTransactions: rawTransactions,
        cashierName: cashierName,
        periodeText: periodeText,
        eventText: eventText,
        exportDate: exportDate,
        currencySymbol: 'Rp ',
        currencyLocale: 'id_ID',
        filterByDate: filterByDate,
        startDateIso: startDateIso,
        endDateIso: endDateIso,
        filterByCashier: _includeKasir,
        cashierFilter: _selectedKasirName ?? '',
        filterByLocation: _includeLokasi,
        locationFilter: _selectedLokasiId ?? '',
        isKasirLogin: _isKasir(),
        kasirName: _loggedInCashierName(),
        locationName: _loggedInLocationName(),
        totalTransactions: transactions.length,
        totalRevenue: totalRevenue,
        totalAddonsRevenue: totalAddonsRevenue,
        paymentBreakdown: paymentBreakdown,
        statusBreakdown: statusBreakdown,
        addonsBreakdown: addonsBreakdown,
        cashierBreakdown: cashierBreakdown,
      );

      _updateProgress(0.3, 'Generate PDF...');

      Uint8List bytes;
      try {
        // Generate PDF dengan compute() agar berjalan di isolate terpisah (background thread)
        bytes = await compute(generateLaporanPdfInIsolate, params).timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            throw Exception(
              'PDF generation timed out - data terlalu besar atau ada masalah',
            );
          },
        );
      } catch (e) {
        if (!mounted) return;

        // Tampilkan error message yang lebih informatif
        String errorMsg = 'Gagal membuat PDF';
        if (e.toString().contains('timeout')) {
          errorMsg = 'Proses PDF terlalu lama - coba kurangi jumlah data';
        } else {
          errorMsg = 'Error membuat PDF: ${e.toString()}';
        }

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ $errorMsg')));

        setState(() {
          _isLoading = false;
          _activeReq = null;
          _exportOnceLock = false;
        });
        return;
      }

      _updateProgress(0.8, 'Menyimpan file PDF...');

      final baseName =
          'laporan_detail_penjualan_${DateFormat('yyyyMMdd_HHmm').format(tz.TZDateTime.now(_jakarta()))}';

      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: bytes,
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );

      _updateProgress(1.0, 'PDF berhasil diunduh');

      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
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
            'Laporan PDF berhasil diunduh!',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    } catch (e, stack) {
      developer.log('PDF Export Error: $e', name: 'LaporanPenjualan');
      developer.log('Stack: $stack', name: 'LaporanPenjualan');

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal membuat PDF: $e')));
    }
  }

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
          if (_activeReq == null) {
            return;
          }
          if (_exportOnceLock) {
            return;
          }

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

            developer.log(
              'Raw data: ${data.length} transactions',
              name: 'LaporanPenjualan',
            );

            developer.log(
              'Format selected: $_selectedFormat',
              name: 'LaporanPenjualan',
            );

            if (_selectedFormat == 'PDF') {
              final uniqueEventNames = data
                  .map((t) => t.eventName)
                  .toSet()
                  .toList();
              await _exportToPDFDetail3TableFullIsolate(
                transactions: data,
                cashierName: _loggedInCashierName(),
                periodeText: _periodeWibTextForDisplay(),
                eventText: uniqueEventNames.isEmpty
                    ? '-'
                    : uniqueEventNames.join(', '),
              );
            } else {
              // Langsung panggil isolate - SEMUA proses (filter + group + generate) dilakukan di background thread
              // Tidak perlu _buildDetailRows atau _onlyGroup di main thread karena isolate sudah melakukannya
              developer.log(
                'Calling Excel export with ${data.length} transactions - FULL ISOLATE',
                name: 'LaporanPenjualan',
              );
              await _exportToExcelDetail3TableIsolate(transactions: data);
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

          final staffUsers = _users.where((u) {
            final role = userRole(u);
            if (role == 'customer' || role == 'customer_auth') return false;
            if (role.isEmpty) return false;
            return true;
          }).toList();

          // ✅ Build dropdown items with user ID as value
          final items = staffUsers
              .map((u) {
                final id = _getUserId(u);
                final name = userName(u);
                if (name.isEmpty || id.isEmpty) return null;
                return DropdownMenuItem<String>(
                  value: id, // ✅ Use ID as value, not name
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                );
              })
              .whereType<DropdownMenuItem<String>>()
              .toList();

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
            value: _selectedKasirId, // ✅ Use ID as value
            isExpanded: true,
            hint: const Text('Pilih staff (opsional)'),
            items: items,
            onChanged: (v) {
              // ✅ Store both name and ID when selection changes
              setState(() {
                _selectedKasirId = v; // v is now the user ID
                _selectedKasirName = v != null ? _getUserNameById(v) : null;
              });

              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _autoPickLokasiFromSelectedKasir(_selectedKasirName);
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
            onChanged: (v) => setState(() {
              _selectedLokasiId = v;
              _selectedEventId = null; // reset event saat lokasi ganti
              _selectedEventName = null;
              if (_isDateSelected()) _loadActiveEvents();
            }),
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
                  _loadActiveEvents();
                }
              } else {
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (r != null) {
                  setState(() => _selectedDateRange = r);
                  _loadActiveEvents();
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

            // Tampilkan filter untuk Admin & Super Admin (bukan untuk Kasir)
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
                            _selectedKasirName = null;
                            _selectedKasirId = null; // ✅ Also clear ID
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
                            _selectedLokasiId = null;
                          }
                        });
                      },
                    ),
                    if (_includeLokasi) ...[
                      const SizedBox(height: 10),
                      lokasiDropdownBlue(),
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
                      _eventDropdownWidget(), // ← panggil method class, bukan local function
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
                          _isLoading
                              ? (_progressMessage.isNotEmpty
                                    ? _progressMessage
                                    : 'Memuat...')
                              : (_isDateSelected()
                                    ? 'Siap download laporan'
                                    : 'Pilih tanggal / periode agar tombol aktif.'),
                          style: GoogleFonts.poppins(
                            fontSize: isMobileSmall ? 11 : 12,
                            color: _isLoading
                                ? Colors.blue.shade700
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
                            color: Colors.blue.shade700,
                          ),
                        ),
                        Text(
                          '${(_downloadProgress * 100).toInt()}%',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade700,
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
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.blue.shade700,
                        ),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _progressMessage,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.blue.shade600,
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

  List<Transaction> _filterKasirLokasiSafe(List<Transaction> items) {
    var out = items;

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

    if (_includeKasir && (_selectedKasirName ?? '').trim().isNotEmpty) {
      final target = _norm(_selectedKasirName!);
      out = out.where((t) => _norm(_pdfCashier(t)).contains(target)).toList();
    }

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

  String _pdfCashier(Transaction t) {
    if (_isMidtransOnly(t)) return _midtransCashierName;

    final s = (t.cashierDisplay).trim();
    if (s.isNotEmpty && s != '-') return s;

    final st = context.read<AuthBloc>().state;
    if (st is AuthAuthenticated) {
      final name = (st.user.name).toString().trim();
      if (name.isNotEmpty) return name;
    }
    return '-';
  }

  String pickEventName(Transaction t) {
    final a = (t.eventName).trim();
    if (a.isNotEmpty && a != '-') return a;

    final b = (t.details.isNotEmpty)
        ? (t.details.first.saleEvent.name).trim()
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

    if (cr != null && cr > 0) return 'CASH';
    if (type == 'pos') return 'CASH';

    if (t.isPaid) return 'NON-CASH';
    return '-';
  }

  bool _isCashPaymentTx(Transaction t) {
    final m = _pdfPayMethod(t).toUpperCase().trim();

    if (m == 'CASH' || m == 'TUNAI' || m == 'KAS' || m == 'POS') return true;

    final cr = t.cashReceived;
    if (cr != null && cr > 0) return true;

    if (m.isEmpty || m == '-' || m == 'NON-CASH') return false;

    return false;
  }

  String _pmLower(Transaction t) =>
      (t.paymentMethod ?? '').toString().toLowerCase().trim();

  bool _containsAny(String s, List<String> keys) {
    for (final k in keys) {
      if (s.contains(k)) return true;
    }
    return false;
  }

  bool _isMidtransTxSafe(Transaction t) {
    final pm = _pmLower(t);

    if (pm.contains('midtrans') || pm.contains('snap')) return true;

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

  String _payBucket(Transaction t) {
    if (_isCashPaymentTx(t)) return 'CASH';
    if (_isMidtransTxSafe(t)) return 'MIDTRANS';
    if (_isNonTunaiManualSafe(t)) return 'NON-TUNAI';
    return 'NON-TUNAI';
  }

  int _safeInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  bool _isPrinted(Transaction t) {
    if (t.isPaid == true) return true;
    final st = (t.paymentStatus).toString().toLowerCase().trim();
    return st == 'paid' || st == 'settlement' || st == 'success';
  }

  String _reportGroup(Transaction t) {
    final b = _payBucket(t);

    if (b == 'CASH') return 'TUNAI';
    if (b == 'MIDTRANS') return 'MIDTRANS';
    return 'NON TUNAI';
  }

  List<_DetailRow> _buildDetailRows(List<Transaction> txs) {
    final rows = <_DetailRow>[];

    for (final t in txs) {
      final wib = _toWib(t.transactionDate);
      final printed = _isPrinted(t);
      final group = _reportGroup(t);
      final eventName = pickEventName(t);

      int mainQty = t.qty ?? 0;
      int companionQty = t.companionQty ?? 0;

      if (mainQty == 0 && companionQty == 0 && t.details.isNotEmpty) {
        final detail = t.details.first;
        mainQty = _safeInt(detail.qty);
        companionQty = _safeInt(detail.companionQty);
      }

      if (mainQty == 0 && companionQty == 0) {
        final totalTickets = t.totalTicketCount;
        if (totalTickets > 0) {
          mainQty = totalTickets;
        }
      }

      final total = _safeInt(t.grandTotal);

      int scanQty = 0;
      final totalTickets = mainQty + companionQty;
      if (t.usedTicketCount > 0 && totalTickets > 0) {
        scanQty = (t.usedTicketCount * mainQty ~/ totalTickets);
      }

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
    return all
        .where(
          (r) =>
              r.group == g ||
              r.group.replaceAll('-', ' ') == g.replaceAll('-', ' '),
        )
        .toList();
  }

  int _sumTotal(List<_DetailRow> rows) => rows.fold(0, (a, r) => a + r.total);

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

  // =========================
  // ✅ Fetch add-ons list for each transaction (OPTIMIZED - uses existing data first)
  // Priority: 1) addOnsJson from transaction  2) addOnsTotalFromApi  3) API call as fallback
  // =========================
  Future<Map<int, List<Map<String, dynamic>>>> _fetchAddOnsList(
    List<Transaction> data,
  ) async {
    final api = context.read<ApiClient>();
    final out = <int, List<Map<String, dynamic>>>{};

    print(
      '🔍 DEBUG PENJUALAN: Starting _fetchAddOnsList for ${data.length} transactions (OPTIMIZED)',
    );

    // First pass: collect data from existing transaction fields (no API calls needed!)
    final txIdsNeedingApiCall = <String, int>{}; // key -> txId
    int fromExistingData = 0;
    int fromApiFallback = 0;

    for (final t in data) {
      final txId = _txIdInt(t);
      if (txId == null) continue;

      // Try to get add-ons from existing transaction data first
      final addOnsList = _getAddOnsFromTransaction(t);
      if (addOnsList != null) {
        // We have data from existing fields
        out[txId] = addOnsList;
        fromExistingData++;
        continue;
      }

      // Need to fetch from API
      final key = _addonsKey(t);
      if (key.isEmpty) continue;

      // Only add if not already processed
      if (!out.containsKey(txId) && !txIdsNeedingApiCall.containsKey(key)) {
        txIdsNeedingApiCall[key] = txId;
        fromApiFallback++;
      }
    }

    print(
      '🔍 DEBUG PENJUALAN: Using existing data: $fromExistingData, Need API calls: $fromApiFallback',
    );

    // Second pass: only make API calls for transactions that don't have existing data
    if (txIdsNeedingApiCall.isNotEmpty) {
      print(
        '🔍 DEBUG PENJUALAN: Making ${txIdsNeedingApiCall.length} API calls for add-ons (fallback)',
      );

      // Create futures for API calls - run in parallel
      final futures = <Future<void>>[];

      for (final entry in txIdsNeedingApiCall.entries) {
        final key = entry.key;
        final txId = entry.value;

        if (out.containsKey(txId)) continue;

        futures.add(_fetchAddOnSingle(txId, key, api, out));
      }

      // Execute all API calls in parallel
      if (futures.isNotEmpty) {
        await Future.wait(futures);
        print('🔍 DEBUG PENJUALAN: All fallback API calls completed');
      }
    }

    print(
      '✅ DEBUG PENJUALAN: _fetchAddOnsList complete. Total keys: ${out.length}',
    );
    return out;
  }

  // ✅ Get add-ons from existing transaction data (no API call needed!)
  List<Map<String, dynamic>>? _getAddOnsFromTransaction(Transaction t) {
    // Method 1: Try addOnsJson (JSON string from API)
    final addOnsJson = t.addOnsJson;
    if (addOnsJson != null && addOnsJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(addOnsJson);
        if (decoded is List) {
          return decoded
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      } catch (e) {
        // Failed to parse, continue to next method
      }
    }

    // Method 2: Try addOnsTotalFromApi (just the total, create minimal entry)
    final addOnsTotal = t.addOnsTotalFromApi;
    if (addOnsTotal != null && addOnsTotal > 0) {
      // Return a minimal add-on entry with just the total
      return [
        {
          'name': 'Add-ons Total',
          'total': addOnsTotal,
          'qty': 1,
          'price': addOnsTotal,
        },
      ];
    }

    // Method 3: Check if details contain addon items
    if (t.details.isNotEmpty) {
      final addonDetails = <Map<String, dynamic>>[];
      for (final detail in t.details) {
        // Check if this detail looks like an addon
        final isAddon = _detailIsAddon(detail);
        if (isAddon) {
          final name = detail.saleEvent.name;
          final qty = detail.qty + detail.companionQty;
          final price = detail.priceAtTransaction;
          final total = detail.total;

          addonDetails.add({
            'name': name,
            'qty': qty,
            'price': price,
            'total': total,
          });
        }
      }

      if (addonDetails.isNotEmpty) {
        return addonDetails;
      }
    }

    // No add-ons data available
    return null;
  }

  // ✅ Check if a detail is an addon
  bool _detailIsAddon(dynamic detail) {
    // Check type field
    final type = (detail.type ?? '').toString().toLowerCase();
    if (type.contains('addon') || type.contains('add_on')) {
      return true;
    }

    // Check name for common addon patterns
    final name = (detail.saleEvent?.name ?? '').toString().toLowerCase();
    const addonNames = ['gelang', 'sewa', '额外', 'addon', 'add-on', 'topping'];
    for (final pattern in addonNames) {
      if (name.contains(pattern)) {
        return true;
      }
    }

    return false;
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
              list.add(Map<String, dynamic>.from(it));
            }
          }
        }
      } else if (payload is List) {
        for (final it in payload) {
          if (it is Map) {
            list.add(Map<String, dynamic>.from(it));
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
      final qty = _safeInt(it['qty'] ?? it['quantity'] ?? 1);
      final price = _safeInt(it['price'] ?? it['unit_price'] ?? 0);
      final itemTotal = _safeInt(it['total'] ?? it['subtotal'] ?? 0);
      total += itemTotal > 0 ? itemTotal : (qty * price);
    }
    return total;
  }

  // =========================
  // ✅ Cashier for Penjualan (MIDTRANS + UNKNOWN -> Biantika)
  // =========================
  String _cashierForPenjualan(Transaction t) {
    final bucket = _payBucket(t);

    if (bucket == 'MIDTRANS') {
      final c = _pdfCashier(t).trim();
      if (c.isEmpty || c == '-' || c.toUpperCase() == 'UNKNOWN') {
        return _midtransCashierName;
      }
      return c;
    }

    final c = _pdfCashier(t).trim();
    if (c.isEmpty) return 'UNKNOWN';
    return c;
  }

  // =========================
  // ✅ Calculate status breakdown (all PAID)
  // =========================
  Map<String, Map<String, int>> _calculateStatusBreakdown(
    List<Transaction> transactions,
  ) {
    final Map<String, Map<String, int>> statusBreakdown = {};

    int paidCount = 0;
    int paidAmount = 0;

    for (final t in transactions) {
      if (t.isPaid) {
        paidCount++;
        paidAmount += t.grandTotal ?? 0;
      }
    }

    if (paidCount > 0) {
      statusBreakdown['PAID'] = {'count': paidCount, 'amount': paidAmount};
    }

    return statusBreakdown;
  }

  // =========================
  // ✅ Calculate add-ons breakdown by item name with qty and total
  // =========================
  Map<String, Map<String, int>> _calculateAddonsBreakdown(
    List<Transaction> transactions,
    Map<int, List<Map<String, dynamic>>> addOnsListMap,
  ) {
    final Map<String, Map<String, int>> addonsBreakdown = {};

    for (final t in transactions) {
      final id = _txIdInt(t) ?? -1;
      final addItems = addOnsListMap[id] ?? const [];

      for (final item in addItems) {
        final name = _safeString(
          item['add_on_name'] ??
              item['name'] ??
              item['addon_name'] ??
              'Unknown',
        );
        if (name.isEmpty || name == 'Unknown') continue;

        final qty = _safeInt(item['qty'] ?? item['quantity'] ?? 1);
        final price = _safeInt(item['price'] ?? item['unit_price'] ?? 0);
        final itemTotal = _safeInt(item['total'] ?? item['subtotal'] ?? 0);
        final total = itemTotal > 0 ? itemTotal : (qty * price);

        if (!addonsBreakdown.containsKey(name)) {
          addonsBreakdown[name] = {'qty': 0, 'amount': 0};
        }
        addonsBreakdown[name]!['qty'] =
            (addonsBreakdown[name]!['qty'] ?? 0) + qty;
        addonsBreakdown[name]!['amount'] =
            (addonsBreakdown[name]!['amount'] ?? 0) + total;
      }
    }

    return addonsBreakdown;
  }

  // =========================
  // ✅ Calculate cashier breakdown
  // =========================
  Map<String, Map<String, int>> _calculateCashierBreakdown(
    List<Transaction> transactions,
    Map<int, List<Map<String, dynamic>>> addOnsListMap,
  ) {
    final Map<String, Map<String, int>> cashierBreakdown = {};

    for (final t in transactions) {
      final cashierName = _cashierForPenjualan(t);
      final id = _txIdInt(t) ?? -1;
      final addItems = addOnsListMap[id] ?? const [];
      final addAmount = _addonTotalFromList(addItems);
      final amount = (t.grandTotal ?? 0) + addAmount;

      if (!cashierBreakdown.containsKey(cashierName)) {
        cashierBreakdown[cashierName] = {'count': 0, 'amount': 0};
      }
      cashierBreakdown[cashierName]!['count'] =
          (cashierBreakdown[cashierName]!['count'] ?? 0) + 1;
      cashierBreakdown[cashierName]!['amount'] =
          (cashierBreakdown[cashierName]!['amount'] ?? 0) + amount;
    }

    return cashierBreakdown;
  }

  // =========================
  // ✅ Calculate payment breakdown (TUNAI/NON-TUNAI/MIDTRANS)
  // =========================
  Map<String, Map<String, int>> _calculatePaymentBreakdown(
    List<Transaction> transactions,
    Map<int, List<Map<String, dynamic>>> addOnsListMap,
  ) {
    final Map<String, Map<String, int>> paymentBreakdown = {};

    for (final t in transactions) {
      final bucket = _payBucket(t);
      final id = _txIdInt(t) ?? -1;
      final addItems = addOnsListMap[id] ?? const [];
      final addAmount = _addonTotalFromList(addItems);
      final amount = (t.grandTotal ?? 0) + addAmount;

      if (!paymentBreakdown.containsKey(bucket)) {
        paymentBreakdown[bucket] = {'count': 0, 'amount': 0};
      }
      paymentBreakdown[bucket]!['count'] =
          (paymentBreakdown[bucket]!['count'] ?? 0) + 1;
      paymentBreakdown[bucket]!['amount'] =
          (paymentBreakdown[bucket]!['amount'] ?? 0) + amount;
    }

    // Ensure 3 buckets always appear
    paymentBreakdown.putIfAbsent('CASH', () => {'count': 0, 'amount': 0});
    paymentBreakdown.putIfAbsent('NON-TUNAI', () => {'count': 0, 'amount': 0});
    paymentBreakdown.putIfAbsent('MIDTRANS', () => {'count': 0, 'amount': 0});

    return paymentBreakdown;
  }

  // =========================
  // ✅ Safe string helper
  // =========================
  String _safeString(dynamic v) {
    if (v == null) return '';
    return v.toString().trim();
  }

  InputDecoration _inputDecBlue({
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  // ✅ Event dropdown widget
  Widget _eventDropdownWidget() {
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
    String evName(dynamic e) => (e is Map ? e['name'] : null)?.toString() ?? '';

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
                _activeEvents.firstWhere((e) => evId(e) == v, orElse: () => {}),
              )
            : null;
      }),
      decoration: _inputDecBlue(
        label: 'Filter Event',
        hint: 'Kosong = semua event',
        prefixIcon: Icons.event_rounded,
      ),
    );
  }
}
