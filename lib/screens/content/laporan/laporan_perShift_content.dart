// lib/screens/content/laporan/laporan_per_shift_content.dart
// ignore_for_file: file_names, deprecated_member_use

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:developer' as developer;

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class LaporanPerShiftContent extends StatefulWidget {
  const LaporanPerShiftContent({super.key});

  @override
  State<LaporanPerShiftContent> createState() => _LaporanPerShiftContentState();
}

class _LaporanPerShiftContentState extends State<LaporanPerShiftContent> {
  bool _includeKasir = true;
  bool _includeLokasi = false;

  // ✅ Simpan ID kasir & nama kasir terpisah
  String? _selectedKasirId;
  String? _selectedKasirName;
  String? _selectedLokasiId;

  // Event filter
  String? _selectedEventId;
  String? _selectedEventName;
  List<dynamic> _activeEvents = [];
  bool _loadingEvents = false;

  String _selectedFormat = 'PDF';
  DateTime? _startDate;
  DateTime? _endDate;

  List<dynamic> _users = [];
  List<dynamic> _locations = [];
  bool _isLoading = false;

  double _downloadProgress = 0.0;
  String _progressMessage = '';

  void _updateProgress(double progress, String message) {
    if (!mounted) return;
    setState(() {
      _downloadProgress = progress;
      _progressMessage = message;
    });
  }

  static bool _tzInited = false;

  tz.Location _jakarta() {
    if (!_tzInited) {
      tzdata.initializeTimeZones();
      _tzInited = true;
    }
    return tz.getLocation('Asia/Jakarta');
  }

  tz.TZDateTime _pickerToWib(DateTime dt) {
    return tz.TZDateTime(
      _jakarta(),
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
    );
  }

  String _fmtWibFromPicker(
    DateTime? dt, {
    String pattern = 'd MMM yyyy, HH:mm',
  }) {
    if (dt == null) return 'Belum dipilih';
    return DateFormat(pattern, 'id_ID').format(_pickerToWib(dt));
  }

  bool _isAdminOrSuperadmin() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        final roleName = authState.user.role.name.toLowerCase();
        return roleName.contains('admin') ||
            roleName.contains('superadmin') ||
            roleName == 'finance';
      }
    } catch (_) {}
    return false;
  }

  String _getUserRole(dynamic user) {
    if (user == null) return '';
    if (user is Map) {
      final role = user['role'];
      if (role is Map)
        return (role['name'] ?? '').toString().toLowerCase().trim();
      return (user['role_name'] ?? user['roleName'] ?? '')
          .toString()
          .toLowerCase()
          .trim();
    }
    try {
      return (user.role?.name ?? '').toString().toLowerCase().trim();
    } catch (_) {}
    return '';
  }

  String _getUserId(dynamic u) {
    if (u == null) return '';
    if (u is Map) {
      for (final key in ['id', 'ID', 'user_id', 'userId']) {
        if (u[key] != null && u[key].toString().trim().isNotEmpty) {
          return u[key].toString().trim();
        }
      }
      return '';
    }
    try {
      final id = (u as dynamic).id;
      return (id ?? '').toString().trim();
    } catch (_) {}
    return '';
  }

  String _getUserName(dynamic u) {
    if (u == null) return '';
    if (u is Map) return (u['name'] ?? '').toString().trim();
    try {
      return ((u as dynamic).name ?? '').toString().trim();
    } catch (_) {}
    return '';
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

  @override
  void initState() {
    super.initState();
    _jakarta();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    try {
      final userRepository = context.read<UserRepository>();
      final allUsers = await userRepository.getUsers();
      _users = allUsers.where((user) {
        final role = _getUserRole(user);
        if (role == 'customer' || role == 'customer_auth') return false;
        if (role.isEmpty) return false;
        return true;
      }).toList();
      final locationRepository = context.read<EventLocationRepository>();
      _locations = await locationRepository.getEventLocations();
    } catch (_) {
      _users = [];
      _locations = [];
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadActiveEvents() async {
    if (_startDate == null || _endDate == null) return;

    final startStr = DateFormat('yyyy-MM-dd').format(_pickerToWib(_startDate!));
    final endStr = DateFormat('yyyy-MM-dd').format(_pickerToWib(_endDate!));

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
      developer.log('Load active events error: $e', name: 'LaporanShift');
      if (!mounted) return;
      setState(() => _activeEvents = []);
    } finally {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
    }
  }

  bool _isShiftValid() {
    if (_startDate == null || _endDate == null) return false;
    if (!_endDate!.isAfter(_startDate!)) return false;
    final diff = _endDate!.difference(_startDate!).inDays;
    if (diff > 31) return false;
    return true;
  }

  String _getPeriodValidationMessage() {
    if (_startDate == null || _endDate == null) return '';
    final diff = _endDate!.difference(_startDate!).inDays;
    if (diff > 31) return '❌ Periode maksimal 31 hari (saat ini $diff hari)';
    return '';
  }

  // =========================
  // ✅ EXPORT VIA API — kirim user_id dan location_id ke backend
  // =========================
  Future<void> _generateReport() async {
    if (_isLoading) return;

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih waktu mulai dan selesai shift dulu.'),
        ),
      );
      return;
    }

    if (!_isShiftValid()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Periode tidak valid. Cek tanggal mulai/selesai.'),
        ),
      );
      return;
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

      // Format tanggal & jam WIB untuk dikirim ke API
      final wibStart = _pickerToWib(_startDate!);
      final wibEnd = _pickerToWib(_endDate!);

      final startDateStr = DateFormat('yyyy-MM-dd').format(wibStart);
      final endDateStr = DateFormat('yyyy-MM-dd').format(wibEnd);
      final startTimeStr = DateFormat('HH:mm').format(wibStart);
      final endTimeStr = DateFormat('HH:mm').format(wibEnd);

      // ✅ Build query params — kirim user_id jika filter kasir aktif
      final queryParams = <String, String>{
        'start_date': startDateStr,
        'end_date': endDateStr,
        'start_time': startTimeStr,
        'end_time': endTimeStr,
        'format': _selectedFormat.toLowerCase(),
      };

      // ✅ Filter kasir: kirim user_id bukan nama
      if (_includeKasir &&
          _selectedKasirId != null &&
          _selectedKasirId!.trim().isNotEmpty) {
        queryParams['user_id'] = _selectedKasirId!.trim();
        developer.log(
          'Filter kasir: id=$_selectedKasirId, name=$_selectedKasirName',
          name: 'LaporanShift',
        );
      }

      // ✅ Filter lokasi: kirim location_id
      if (_includeLokasi &&
          _selectedLokasiId != null &&
          _selectedLokasiId!.trim().isNotEmpty) {
        queryParams['location_id'] = _selectedLokasiId!.trim();
      }

      // Event filter
      if ((_selectedEventId ?? '').trim().isNotEmpty) {
        queryParams['event_id'] = _selectedEventId!.trim();
      }

      developer.log('Shift export params: $queryParams', name: 'LaporanShift');

      _updateProgress(0.2, 'Mengunduh laporan...');

      final bytes = await api.downloadWithProgress(
        '/reports/shift/export',
        queryParameters: queryParams,
        useCustomerToken: false,
        onProgress: (received, total, speedBytesPerSec) {
          if (total > 0) {
            final progress = received / total;
            String speedText;
            if (speedBytesPerSec >= 1024 * 1024) {
              speedText =
                  '${(speedBytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s';
            } else if (speedBytesPerSec >= 1024) {
              speedText =
                  '${(speedBytesPerSec / 1024).toStringAsFixed(1)} KB/s';
            } else {
              speedText = '${speedBytesPerSec.toStringAsFixed(0)} B/s';
            }
            final percent = (progress * 100).toInt();
            setState(() {
              _downloadProgress = progress;
              _progressMessage = 'Mengunduh: $percent% • $speedText';
            });
          }
        },
      );

      if (bytes.isEmpty) {
        throw Exception('File kosong — tidak ada data untuk periode ini');
      }

      _updateProgress(0.85, 'Menyimpan file...');

      final formatLower = _selectedFormat.toLowerCase();
      String fileExt;
      MimeType mimeType;
      switch (formatLower) {
        case 'excel':
          fileExt = 'xlsx';
          mimeType = MimeType.microsoftExcel;
          break;
        case 'pdf':
          fileExt = 'pdf';
          mimeType = MimeType.pdf;
          break;
        default:
          fileExt = 'pdf';
          mimeType = MimeType.pdf;
      }

      final baseName =
          'laporan_shift_${DateFormat('yyyyMMdd_HHmm').format(tz.TZDateTime.now(_jakarta()))}';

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
            'Laporan ${_selectedFormat.toUpperCase()} berhasil diunduh!',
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
      developer.log('Shift export error: $e\n$stack', name: 'LaporanShift');
      if (!mounted) return;

      String msg = 'Gagal mengunduh laporan';
      if (e.toString().contains('timeout'))
        msg = 'Timeout — coba kurangi periode';
      else if (e.toString().contains('kosong'))
        msg = 'Tidak ada data untuk periode ini';
      else
        msg = 'Error: ${e.toString()}';

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ $msg')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  InputDecoration _inputDecShift({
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
        _isShiftValid()
            ? 'Tidak ada event pada periode ini'
            : 'Pilih periode shift dulu',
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
      decoration: _inputDecShift(
        label: 'Filter Event',
        hint: 'Kosong = semua event',
        prefixIcon: Icons.event_rounded,
      ),
    );
  }

  // =========================
  // MAIN BUILD
  // =========================
  @override
  Widget build(BuildContext context) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;
    final bool isTablet = device == DeviceSize.tablet;
    final bool isDesktop = device == DeviceSize.desktop;
    final double hPad = isDesktop ? 40 : (isTablet ? 28 : 16);
    final double vPad = isMobile ? 16 : 24;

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

    InputDecoration inputDec({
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

    // ✅ Kasir dropdown — value = user ID
    Widget kasirDropdown() {
      if (_users.isEmpty) {
        return Text(
          'Data kasir belum tersedia',
          style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 12),
        );
      }
      final items = _users
          .map((u) {
            final id = _getUserId(u);
            final name = _getUserName(u);
            if (id.isEmpty || name.isEmpty) return null;
            return DropdownMenuItem<String>(
              value: id,
              child: Text(name, overflow: TextOverflow.ellipsis, maxLines: 1),
            );
          })
          .whereType<DropdownMenuItem<String>>()
          .toList();

      if (items.isEmpty) {
        return Text(
          'Belum ada data staff',
          style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 12),
        );
      }

      return DropdownButtonFormField<String>(
        isExpanded: true,
        value: _selectedKasirId,
        hint: const Text('Pilih kasir (opsional)'),
        items: items,
        onChanged: (id) {
          setState(() {
            _selectedKasirId = id;
            if (id != null) {
              final u = _users.firstWhere(
                (u) => _getUserId(u) == id,
                orElse: () => null,
              );
              _selectedKasirName = u != null ? _getUserName(u) : null;
            } else {
              _selectedKasirName = null;
            }
          });
        },
        decoration: inputDec(
          label: 'Kasir',
          hint: 'Kosong = semua kasir',
          prefixIcon: Icons.person_rounded,
        ),
      );
    }

    // ✅ Lokasi dropdown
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
          if (_isShiftValid()) _loadActiveEvents();
        }),
        decoration: inputDec(
          label: 'Lokasi',
          hint: 'Kosong = semua lokasi',
          prefixIcon: Icons.location_on_rounded,
        ),
      );
    }

    Widget dateTimeField({required String label, required bool isStart}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pickDateTime(isStart: isStart),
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
                      _fmtWibFromPicker(isStart ? _startDate : _endDate),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: GoogleFonts.poppins(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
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
                  Icons.schedule_rounded,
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
                      'Laporan Penjualan Per Shift',
                      style: GoogleFonts.poppins(
                        fontSize: isDesktop ? 28 : (isTablet ? 26 : 22),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Generate laporan transaksi berdasarkan periode shift.',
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

        // Filter (admin only)
        if (_isAdminOrSuperadmin()) ...[
          card(
            title: 'Filter Data',
            subtitle: 'Filter kasir/lokasi akan dikirim ke server.',
            icon: Icons.filter_alt_rounded,
            accent: Colors.blue,
            child: Column(
              children: [
                toggleRow(
                  title: 'Filter Kasir',
                  value: _includeKasir,
                  onChanged: (v) => setState(() {
                    _includeKasir = v;
                    if (!v) {
                      _selectedKasirId = null;
                      _selectedKasirName = null;
                    }
                  }),
                ),
                if (_includeKasir) ...[
                  const SizedBox(height: 10),
                  kasirDropdown(),
                ],
                const SizedBox(height: 14),
                toggleRow(
                  title: 'Filter Lokasi',
                  value: _includeLokasi,
                  onChanged: (v) => setState(() {
                    _includeLokasi = v;
                    if (!v) _selectedLokasiId = null;
                  }),
                ),
                if (_includeLokasi) ...[
                  const SizedBox(height: 10),
                  lokasiDropdown(),
                ],
                const SizedBox(height: 14),
                if (_isShiftValid()) ...[
                  Text(
                    'Filter Event',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _eventDropdownWidget(),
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

        // Format & Periode
        card(
          title: 'Format & Periode',
          subtitle: 'Pilih format file dan periode waktu shift.',
          icon: Icons.calendar_month_rounded,
          accent: Colors.blue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Format Laporan',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: _selectedFormat,
                items: const [
                  DropdownMenuItem(value: 'PDF', child: Text('PDF')),
                  DropdownMenuItem(
                    value: 'EXCEL',
                    child: Text('Excel (.xlsx)'),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
                decoration: inputDec(
                  label: 'Format',
                  hint: 'Pilih format',
                  prefixIcon: Icons.description_rounded,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Periode Shift (WIB)',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              if (isDesktop)
                Row(
                  children: [
                    Expanded(
                      child: dateTimeField(label: 'Mulai', isStart: true),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: dateTimeField(label: 'Selesai', isStart: false),
                    ),
                  ],
                )
              else ...[
                dateTimeField(label: 'Mulai', isStart: true),
                const SizedBox(height: 16),
                dateTimeField(label: 'Selesai', isStart: false),
              ],
              if (_startDate != null && _endDate != null && !_isShiftValid())
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _getPeriodValidationMessage().isNotEmpty
                        ? _getPeriodValidationMessage()
                        : 'Waktu selesai harus >= waktu mulai.',
                    style: GoogleFonts.poppins(
                      color: Colors.red.shade700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Download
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
                          : (_isShiftValid()
                                ? 'Siap download laporan'
                                : 'Pilih periode shift agar tombol aktif.'),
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
                onPressed: (_isLoading || !_isShiftValid())
                    ? null
                    : _generateReport,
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

        // Progress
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
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = (isStart ? _startDate : _endDate) ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return;
    final newDt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart)
        _startDate = newDt;
      else
        _endDate = newDt;
    });
    if (_startDate != null && _endDate != null && _isShiftValid()) {
      _loadActiveEvents();
    }
  }
}
