// lib/screens/content/laporan/laporan_per_kasir_content.dart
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
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';

// ✅ app_responsive
import 'package:funderland_indonesia/widgets/app_responsive.dart';

// ✅ timezone
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReportDateType { daily, range }

class LaporanPerKasirContent extends StatefulWidget {
  const LaporanPerKasirContent({super.key});

  @override
  State<LaporanPerKasirContent> createState() => _LaporanPerKasirContentState();
}

class _LaporanPerKasirContentState extends State<LaporanPerKasirContent> {
  final _formKey = GlobalKey<FormState>();

  // =========================
  // ✅ KASIR FILTER STATE
  // =========================
  bool _includeKasir = true;
  bool _includeCurrentUser =
      false; // ✅ Option to include current admin/superadmin in dropdown
  bool _loadingUsers = true;
  String? _selectedKasirName;
  List<dynamic> _users = [];

  // =========================
  // ✅ AUTH CONTEXT
  // =========================
  bool _isSuperAdminAccount = false;
  bool _isAdminAccount = false;
  bool _isKasirAccount = false;

  // Format laporan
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

  tz.TZDateTime _toWib(DateTime dt) {
    return tz.TZDateTime.from(dt.toUtc(), _jakarta());
  }

  tz.TZDateTime _wibNow() => _toWib(DateTime.now());

  /// ✅ Helper: cek apakah transaksi sudah paid (pakai model getter)
  bool _isPaid(Transaction t) => t.isPaid;

  // =========================
  // ✅ USER HELPERS
  // =========================

  /// Helper untuk generate key add-ons yang konsisten
  String _addonsKey(Transaction t) {
    final rawId = ((t as dynamic).id ?? t.id ?? '').toString().trim();
    if (rawId.isEmpty) return '';

    final lower = rawId.toLowerCase();
    if (lower.startsWith('booking-')) return lower; // ✅ normalize

    final type = ((t as dynamic).transactionType ?? t.transactionType ?? '')
        .toString()
        .toLowerCase()
        .trim();

    if (type.contains('booking')) return 'booking-$lower';

    return lower;
  }

  // =========================
  // ✅ TICKET HELPERS - Tiket Utama & Pendamping
  // =========================

  /// Extract main ticket (tiket utama) from transaction - uses Transaction model fields
  Map<String, dynamic>? _extractMainTicket(Transaction t) {
    // Priority 1: Use qty field directly from Transaction model
    if (t.qty != null && t.qty! > 0) {
      // Get ticket name from details if available
      String ticketName = 'Tiket Utama';
      int price = 0;

      if (t.details.isNotEmpty) {
        final detail = t.details.first;
        ticketName = detail.saleEvent?.name ?? 'Tiket Utama';
        price = detail.priceAtTransaction;
        if (price == 0 && detail.total > 0 && detail.qty > 0) {
          price = detail.total ~/ detail.qty;
        }
      }

      return {
        'name': ticketName,
        'qty': t.qty,
        'price': price,
        'total': (t.qty! * price),
      };
    }

    // Priority 2: Fallback to details - get from first detail with qty > 0
    if (t.details.isNotEmpty) {
      for (final detail in t.details) {
        if (detail.qty > 0) {
          return {
            'name': detail.saleEvent?.name ?? 'Tiket Utama',
            'qty': detail.qty,
            'price': detail.priceAtTransaction,
            'total': detail.total > 0
                ? detail.total
                : (detail.qty * detail.priceAtTransaction),
          };
        }
      }
    }

    // Priority 3: If no qty found but there are details, create entry from first detail
    if (t.details.isNotEmpty) {
      final detail = t.details.first;
      return {
        'name': detail.saleEvent?.name ?? 'Tiket Utama',
        'qty': 1,
        'price': detail.priceAtTransaction,
        'total': detail.priceAtTransaction,
      };
    }

    return null;
  }

  /// Extract companion tickets (tiket pendamping) from transaction
  List<Map<String, dynamic>> _extractCompanionTickets(Transaction t) {
    final out = <Map<String, dynamic>>[];

    // Priority 1: Use companionQty field directly from Transaction model
    if (t.companionQty != null && t.companionQty! > 0) {
      String ticketName = 'Tiket Pendamping';
      int price = 0;

      if (t.details.isNotEmpty) {
        final detail = t.details.first;
        ticketName = '${detail.saleEvent?.name ?? 'Tiket'} Pendamping';
        price = detail.companionPriceAtTransaction;
        if (price == 0 &&
            detail.total > 0 &&
            (detail.qty + detail.companionQty) > 0) {
          // Try to calculate from total
          final mainTotal = detail.qty * detail.priceAtTransaction;
          if (detail.total > mainTotal) {
            price = (detail.total - mainTotal) ~/ detail.companionQty;
          }
        }
      }

      out.add({
        'name': ticketName,
        'qty': t.companionQty,
        'price': price,
        'total': (t.companionQty! * price),
      });
    }

    // Priority 2: Fallback to details companionQty
    if (out.isEmpty && t.details.isNotEmpty) {
      for (final detail in t.details) {
        if (detail.companionQty > 0) {
          out.add({
            'name': '${detail.saleEvent?.name ?? 'Tiket'} Pendamping',
            'qty': detail.companionQty,
            'price': detail.companionPriceAtTransaction,
            'total': detail.total > 0
                ? detail.total
                : (detail.companionQty * detail.companionPriceAtTransaction),
          });
        }
      }
    }

    return out;
  }

  /// Get ticket name from ticket map
  String _ticketName(Map<String, dynamic>? ticket) {
    if (ticket == null) return '-';
    return _s(
      ticket['name'] ??
          ticket['ticket_name'] ??
          ticket['event_ticket_name'] ??
          '-',
    );
  }

  /// Get ticket quantity from ticket map
  int _ticketQty(Map<String, dynamic>? ticket) {
    if (ticket == null) return 0;
    return _i(ticket['qty'] ?? ticket['quantity'] ?? 1);
  }

  /// Get ticket price from ticket map
  int _ticketPrice(Map<String, dynamic>? ticket) {
    if (ticket == null) return 0;
    return _i(ticket['price'] ?? ticket['unit_price'] ?? 0);
  }

  /// Get ticket total from ticket map
  int _ticketTotal(Map<String, dynamic>? ticket) {
    if (ticket == null) return 0;
    return _i(
      ticket['total'] ??
          ticket['subtotal'] ??
          (_ticketQty(ticket) * _ticketPrice(ticket)),
    );
  }

  /// Format ticket info for display
  String _formatTicketInfo(Map<String, dynamic>? ticket) {
    if (ticket == null) return '-';
    final name = _ticketName(ticket);
    final qty = _ticketQty(ticket);
    final total = _ticketTotal(ticket);
    if (name == '-') return '-';
    return '$name (x$qty)';
  }

  Map<String, dynamic> _trxMap(Transaction t) {
    try {
      final d = t as dynamic;
      final m = d.toJson();
      if (m is Map<String, dynamic>) return m;
    } catch (_) {}
    return const {};
  }

  String _s(dynamic v) => (v ?? '').toString().trim();

  /// ✅ Ambil item add-ons dari payload transaksi (flexible) - fallback if API fails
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

  /// ✅ Total add-ons per transaksi (fallback if API fails)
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

  String _userName(dynamic u) {
    try {
      if (u == null) return '';
      if (u is Map) {
        return (u['name'] ?? u['username'] ?? u['email'] ?? '').toString();
      }
      final name = (u.name ?? '').toString();
      if (name.isNotEmpty) return name;
      return (u.username ?? u.email ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  String _userRole(dynamic u) {
    try {
      if (u == null) return '';
      if (u is Map) {
        final role =
            (u['role'] ?? u['user_role'] ?? u['type'] ?? u['role_name'] ?? '')
                .toString();
        print('🔍 DEBUG KASIR: _userRole from Map: "$role"');
        return role;
      }
      final role = (u.role ?? '').toString();
      print('🔍 DEBUG KASIR: _userRole from object: "$role"');
      return role;
    } catch (e) {
      print('🔍 DEBUG KASIR: _userRole error: $e');
      return '';
    }
  }

  bool _isInternalUser(dynamic u) {
    final role = _userRole(u).trim().toLowerCase();
    print('🔍 DEBUG KASIR: _isInternalUser checking role: "$role"');

    const allowed = {
      'staff',
      'superadmin',
      'super_admin',
      'admin',
      'administrator',
      'owner',
      'manager',
      'kasir',
      'cashier',
    };
    const blocked = {
      'customer',
      'pelanggan',
      'pengunjung',
      'visitor',
      'user',
      'member',
      'guest',
    };
    if (role.isEmpty) {
      print('🔍 DEBUG KASIR:   -> Empty role, returning false');
      return false;
    }
    if (blocked.contains(role)) {
      print('🔍 DEBUG KASIR:   -> Role is blocked, returning false');
      return false;
    }
    if (allowed.contains(role)) {
      print('🔍 DEBUG KASIR:   -> Role is in allowed list, returning true');
      return true;
    }
    if (role.contains('super') && role.contains('admin')) {
      print('🔍 DEBUG KASIR:   -> Role contains super+admin, returning true');
      return true;
    }
    if (role.contains('staff')) {
      print('🔍 DEBUG KASIR:   -> Role contains staff, returning true');
      return true;
    }
    if (role.contains('kasir') || role.contains('cashier')) {
      print('🔍 DEBUG KASIR:   -> Role contains kasir/cashier, returning true');
      return true;
    }
    // ✅ Also check for admin-related keywords
    if (role.contains('admin') ||
        role.contains('manager') ||
        role.contains('owner') ||
        role.contains('administrator')) {
      print(
        '🔍 DEBUG KASIR:   -> Role contains admin/manager/owner, returning true',
      );
      return true;
    }
    print('🔍 DEBUG KASIR:   -> Role not matched, returning false');
    return false;
  }

  // =========================
  // ✅ AUTH HELPERS - Role Detection
  // =========================
  String _norm(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool _isRoleKasir(String? roleName) {
    final r = _norm(roleName ?? '');
    return r == 'kasir' || r.contains('kasir') || r == 'cashier';
  }

  bool _isRoleSuperAdmin(String? roleName) {
    final r = _norm(roleName ?? '');
    return r == 'superadmin' || r == 'super_admin' || r.contains('super admin');
  }

  bool _isRoleAdmin(String? roleName) {
    final r = _norm(roleName ?? '');
    print('🔍 DEBUG KASIR: _isRoleAdmin checking: "$r"');
    final result = r == 'admin' || r.contains('admin');
    print('🔍 DEBUG KASIR: _isRoleAdmin result: $result');
    return result;
  }

  void _initAuthContext() {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) {
      print('⚠️ DEBUG KASIR: Not authenticated, authState: $authState');
      return;
    }

    final user = authState.user;
    String roleName = '';
    try {
      final r = user.role;
      if (r == null) {
        roleName = '';
      } else {
        try {
          final asString = r as String;
          roleName = asString;
        } catch (_) {
          try {
            final asMap = r as Map;
            roleName = (asMap['name'] ?? asMap['role'] ?? '').toString();
          } catch (_) {
            try {
              roleName = (r.name ?? '').toString();
            } catch (_) {
              roleName = r.toString();
            }
          }
        }
      }
    } catch (_) {
      roleName = (user.role ?? '').toString();
    }

    print('🔍 DEBUG KASIR: User role detected: "$roleName"');
    print(
      '🔍 DEBUG KASIR: User details - name: ${user.name}, username: ${user.username}',
    );

    _isSuperAdminAccount = _isRoleSuperAdmin(roleName);
    _isAdminAccount = _isRoleAdmin(roleName);
    _isKasirAccount = _isRoleKasir(roleName);

    print(
      '🔍 DEBUG KASIR: Role flags - SuperAdmin: $_isSuperAdminAccount, Admin: $_isAdminAccount, Kasir: $_isKasirAccount',
    );

    if (_isKasirAccount) {
      // Kasir tidak boleh pilih filter kasir lain
      _includeKasir = false;
      _selectedKasirName = null;
    } else if (_isSuperAdminAccount || _isAdminAccount) {
      _includeKasir = true;
    } else {
      _includeKasir = false; // Non-admin tidak bisa pilih filter kasir
    }
  }

  // =========================
  // ✅ LOAD USERS
  // =========================
  Future<void> _loadUsers() async {
    if (mounted) setState(() => _loadingUsers = true);

    try {
      final userRepo = context.read<UserRepository>();
      final usersRaw = await userRepo.getUsers();
      final List<dynamic> allUsers = (usersRaw as List).toList();

      print('🔍 DEBUG KASIR: Loaded ${allUsers.length} users from API');

      // Debug: print first few users to check structure
      for (var i = 0; i < allUsers.length && i < 5; i++) {
        final u = allUsers[i];
        print(
          '🔍 DEBUG KASIR: User[$i] = ${_userName(u)}, role = ${_userRole(u)}',
        );
      }

      final currentUserName = _getCashierNameFromAuth(context).toLowerCase();
      print('🔍 DEBUG KASIR: Current logged in user: $currentUserName');
      print(
        '🔍 DEBUG KASIR: Include current user option: $_includeCurrentUser',
      );

      _users = allUsers.where((u) {
        final role = _userRole(u).toLowerCase();
        final isInternal = _isInternalUser(u);
        final name = _userName(u).toLowerCase();
        final isCurrentUser = name == currentUserName;

        print(
          '🔍 DEBUG KASIR: Checking user "$name", role="$role", isInternal=$isInternal, isCurrentUser=$isCurrentUser',
        );

        if (!isInternal) {
          print(
            '🔍 DEBUG KASIR:   -> Not internal user (role not recognized), excluded',
          );
          return false;
        }
        // ✅ Only exclude current user if _includeCurrentUser is false
        if (isCurrentUser && !_includeCurrentUser) {
          print(
            '🔍 DEBUG KASIR:   -> Current user excluded (includeCurrentUser=$_includeCurrentUser)',
          );
          return false;
        }
        print('🔍 DEBUG KASIR:   -> INCLUDED in dropdown');
        return true;
      }).toList();

      print('🔍 DEBUG KASIR: Final filtered users count: ${_users.length}');

      // Debug: print included users
      for (var i = 0; i < _users.length && i < 5; i++) {
        print('🔍 DEBUG KASIR: Included[$i] = ${_userName(_users[i])}');
      }

      _users.sort(
        (a, b) =>
            _userName(a).toLowerCase().compareTo(_userName(b).toLowerCase()),
      );
    } catch (e, st) {
      print('❌ DEBUG KASIR: Error loading users: $e');
      print('Stack trace: $st');
      _users = [];
    }

    if (mounted) setState(() => _loadingUsers = false);
  }

  String _fmtWib(DateTime dt, {String pattern = 'dd/MM/yyyy HH:mm'}) {
    return DateFormat(pattern, 'id_ID').format(_toWib(dt));
  }

  @override
  void initState() {
    super.initState();
    _jakarta();
    _initAuthContext();
    _loadUsers();
  }

  // =========================
  // ✅ AUTH HELPERS - Kasir dari AuthBloc
  // =========================
  String _getCashierNameFromAuth(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final user = authState.user;
      final name = (user.name ?? '').trim();
      if (name.isNotEmpty) return name;
      return (user.username ?? '').trim();
    }
    return '-';
  }

  String _getCashierShiftFromAuth(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final user = authState.user;
      return (user.shift ?? '').trim();
    }
    return '';
  }

  String _cashierDisplay(BuildContext context) {
    final name = _getCashierNameFromAuth(context);
    final shift = _getCashierShiftFromAuth(context);
    if (shift.isNotEmpty && name.isNotEmpty) return '$name - $shift';
    return name.isNotEmpty ? name : '-';
  }

  // =========================
  // FILTER DATE (WIB)
  // =========================
  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) return _selectedDate != null;
    return _selectedDateRange != null;
  }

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

  Map<String, tz.TZDateTime>? _reportRangeWib() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      final end = start.add(const Duration(days: 1));
      return {'start': start, 'end': end};
    }

    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      final start = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.start.year,
        _selectedDateRange!.start.month,
        _selectedDateRange!.start.day,
      );
      final end = tz.TZDateTime(
        _jakarta(),
        _selectedDateRange!.end.year,
        _selectedDateRange!.end.month,
        _selectedDateRange!.end.day,
      ).add(const Duration(days: 1)); // inclusive end
      return {'start': start, 'end': end};
    }

    return null;
  }

  List<Transaction> _filterByDate(List<Transaction> items) {
    final r = _reportRangeWib();
    if (r == null) return items;

    final startWib = r['start']!;
    final endWib = r['end']!;

    return items.where((t) {
      final dtWib = _toWib(t.transactionDate);
      return !dtWib.isBefore(startWib) && dtWib.isBefore(endWib);
    }).toList();
  }

  // =========================
  // ✅ FILTER BY KASIR
  // =========================
  String _txCashierName(Transaction t) {
    try {
      final d = t as dynamic;
      final v =
          (d.cashierName ?? d.cashier_name ?? d.kasirName ?? d.kasir_name ?? '')
              .toString()
              .trim();
      if (v.isNotEmpty) return v;
    } catch (_) {}
    return '';
  }

  List<Transaction> _filterByKasir(List<Transaction> items) {
    // Kasir account: filter by logged in cashier
    if (_isKasirAccount) {
      final targetCashier = _norm(_getCashierNameFromAuth(context));
      if (targetCashier.isEmpty) return items;

      return items.where((t) {
        final kasir = _norm(_effectiveCashierName(t));
        if (kasir.isEmpty) return false;
        return kasir == targetCashier;
      }).toList();
    }

    // Admin & Superadmin: filter by selected kasir if includeKasir is ON
    if ((_isSuperAdminAccount || _isAdminAccount) && _includeKasir) {
      final target = _norm(_selectedKasirName ?? '');
      if (target.isEmpty) return items;

      return items.where((t) {
        final kasir = _norm(_effectiveCashierName(t));
        if (kasir.isEmpty) return false;
        return kasir == target;
      }).toList();
    }

    // Other accounts: show all (no kasir filter)
    return items;
  }

  String _periodText() {
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      return 'Harian: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}';
    }
    if (_reportDateType == ReportDateType.range && _selectedDateRange != null) {
      return 'Periode: '
          '${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)}'
          ' - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}';
    }
    return '-';
  }

  // =========================================================
  // ✅ ADD-ONS & PAYMENT BUCKET
  // =========================================================
  bool _isCashPaymentTx(Transaction t) {
    try {
      final d = t as dynamic;

      final cr = d.cashReceived ?? d.cash_received;
      if (cr is num && cr > 0) return true;

      final type = (d.transactionType ?? '').toString().toLowerCase().trim();
      if (type == 'pos') return true;
    } catch (_) {}

    final raw = (t.paymentMethod ?? '').toString().toUpperCase().trim();
    if (raw == 'CASH' || raw == 'TUNAI' || raw == 'KAS' || raw == 'POS') {
      return true;
    }
    return false;
  }

  // =========================
  // ✅ PAYMENT BUCKET (CASH / NON-TUNAI / MIDTRANS) + LABEL DETAIL (seperti laporan_penjualan)
  // =========================

  static const String _midtransCashierFallback = 'Biantika';

  String _pmLower(Transaction t) =>
      (t.paymentMethod ?? '').toString().toLowerCase().trim();

  bool _containsAny(String s, List<String> keys) {
    for (final k in keys) {
      if (s.contains(k)) return true;
    }
    return false;
  }

  /// ✅ MIDTRANS: deteksi tidak hanya "midtrans/snap", tapi juga channel umum gateway
  bool _isMidtransTxSafe(Transaction t) {
    final pm = _pmLower(t);

    // 1) keyword langsung
    if (pm.contains('midtrans') || pm.contains('snap')) return true;

    // 2) channel umum lewat gateway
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

  /// ✅ NON-TUNAI manual: EDC/DEBIT/KREDIT/TRANSFER manual (bukan gateway)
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

      // penting biar NON-TUNAI keisi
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

    // kalau mirip midtrans, jangan masuk manual
    if (_containsAny(pm, midtransLike)) return false;

    // kalau keyword manual ada
    if (_containsAny(pm, manualKeywords)) return true;

    // fallback: paid tapi bukan cash => NON-TUNAI
    if (t.isPaid && !_isCashPaymentTx(t)) return true;

    return false;
  }

  String _midtransViaLabel(Transaction t) {
    final pm = _pmLower(t);

    // QRIS
    if (pm.contains('qris')) return 'QRIS';

    // e-wallet
    if (pm.contains('gopay')) return 'GOPAY';
    if (pm.contains('shopeepay')) return 'SHOPEEPAY';
    if (pm.contains('ovo')) return 'OVO';
    if (pm.contains('dana')) return 'DANA';
    if (pm.contains('linkaja')) return 'LINKAJA';

    // kartu gateway
    if (pm.contains('credit_card')) return 'CREDIT CARD';
    if (pm.contains('debit_online')) return 'DEBIT ONLINE';

    // VA / bank transfer
    if (pm.contains('bca_va')) return 'BCA VA';
    if (pm.contains('bni_va')) return 'BNI VA';
    if (pm.contains('bri_va')) return 'BRI VA';
    if (pm.contains('mandiri_va')) return 'MANDIRI VA';
    if (pm.contains('permata_va')) return 'PERMATA VA';
    if (pm.contains('va') || pm.contains('virtual_account')) return 'VA';
    if (pm.contains('bank_transfer')) return 'BANK TRANSFER';
    if (pm.contains('echannel')) return 'MANDIRI ECHANNEL';

    // retail
    if (pm.contains('indomaret')) return 'INDOMARET';
    if (pm.contains('alfamart')) return 'ALFAMART';

    // snap/midtrans generic
    if (pm.contains('snap')) return 'SNAP';
    if (pm.contains('midtrans')) return 'MIDTRANS';

    return 'LAINNYA';
  }

  String _payBucket(Transaction t) {
    // 1) CASH
    if (_isCashPaymentTx(t)) return 'CASH';

    // 2) MIDTRANS
    if (_isMidtransTxSafe(t)) return 'MIDTRANS';

    // 3) NON-TUNAI manual
    if (_isNonTunaiManualSafe(t)) return 'NON-TUNAI';

    // 4) fallback terakhir
    return 'NON-TUNAI';
  }

  String _payBucketDisplay(Transaction t) {
    final b = _payBucket(t);
    if (b == 'CASH') return 'CASH';
    if (b == 'MIDTRANS') return 'MIDTRANS';
    return 'NON-TUNAI';
  }

  /// ✅ INI YANG BIKIN DETAIL “MIDTRANS (QRIS/GOPAY/VA...)” MUNCUL (sama kayak laporan penjualan)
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

  /// ✅ Kasir MIDTRANS harus selalu "Biantika" (override).
  String _effectiveCashierName(Transaction t) {
    if (_isMidtransTxSafe(t)) return _midtransCashierFallback;

    final raw = _txCashierName(t).trim();
    if (raw.isNotEmpty) return raw;

    return '';
  }

  Future<Map<String, int>> _fetchAddOnsTotals(List<Transaction> data) async {
    final api = context.read<ApiClient>();
    final out = <String, int>{};

    int asInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is num) return v.toInt();
      return int.tryParse(v.toString()) ?? 0;
    }

    // ✅ Build unique keys to avoid duplicate API calls
    final uniqueKeys = <String>{};
    for (final t in data) {
      final key = _addonsKey(t);
      if (key.isEmpty) continue;
      uniqueKeys.add(key);
    }

    // ✅ First, try to extract add-ons directly from transaction data (like laporan_rekap)
    // This is a fallback in case the API doesn't return data properly
    for (final t in data) {
      final key = _addonsKey(t);
      if (key.isEmpty) continue;
      if (out.containsKey(key)) continue;

      // Try extracting from transaction data directly
      final directAddons = _addOnsAmount(t);
      if (directAddons > 0) {
        print(
          '🔍 DEBUG KASIR: Found add-ons from transaction data for $key: $directAddons',
        );
        out[key] = directAddons;
      }
    }

    // ✅ Fetch remaining add-ons from API in parallel
    final futures = <Future<void>>[];

    for (final key in uniqueKeys) {
      if (out.containsKey(key)) continue;

      futures.add(_fetchAddOnSingle(key, api, out, asInt));
    }

    // ✅ Execute all API calls in parallel
    if (futures.isNotEmpty) {
      print(
        '🔍 DEBUG KASIR: Executing ${futures.length} API calls in parallel for add-ons',
      );
      await Future.wait(futures);
    }

    print(
      '🔍 DEBUG KASIR: _fetchAddOnsTotals complete. Total keys: ${out.length}, values: $out',
    );
    return out;
  }

  // ✅ Helper: Fetch single transaction's add-ons
  Future<void> _fetchAddOnSingle(
    String key,
    ApiClient api,
    Map<String, int> out,
    int Function(dynamic) asInt,
  ) async {
    try {
      print('🔍 DEBUG KASIR: Fetching add-ons for key: $key');

      final res = await api.get(
        '/transactions/$key/add-ons',
        useCustomerToken: false,
      );

      print('🔍 DEBUG KASIR: Response for $key: $res');

      dynamic payload = res;
      if (res is Map && res['data'] != null) payload = res['data'];

      int total = 0;

      if (payload is Map) {
        total = asInt(payload['add_on_total']);
        print('🔍 DEBUG KASIR: add_on_total from API for $key: $total');

        if (total <= 0) {
          final list = payload['add_ons'];
          if (list is List) {
            print(
              '🔍 DEBUG KASIR: Found ${list.length} add-on items in add_ons list for $key',
            );
            for (final it in list) {
              if (it is Map) total += asInt(it['total']);
            }
          }
        }
      } else if (payload is List) {
        print(
          '🔍 DEBUG KASIR: Found ${payload.length} add-on items in list for $key',
        );
        for (final it in payload) {
          if (it is Map) total += asInt(it['total']);
        }
      }

      print('💰 DEBUG KASIR: Total add-ons for $key = $total');
      out[key] = total;
    } catch (e) {
      print('❌ DEBUG KASIR: Error fetching add-ons for $key: $e');
      out[key] = 0;
    }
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

  // =========================
  // KASIR FILTER UI
  // =========================
  Widget _buildKasirFilter({required bool isMobile}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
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
                child: Icon(
                  Icons.person_rounded,
                  color: Colors.orange.shade700,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Filter Kasir',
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
            'Pilih kasir untuk melihat laporan per kasir tertentu.',
            style: GoogleFonts.poppins(
              fontSize: 12.2,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tampilkan laporan untuk:',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
              ),
              Switch.adaptive(
                value: _includeKasir,
                onChanged: (v) {
                  setState(() {
                    _includeKasir = v;
                    if (!v) _selectedKasirName = null;
                  });
                },
              ),
            ],
          ),
          if (_includeKasir) ...[
            const SizedBox(height: 10),
            // ✅ Checkbox untuk include current user (admin/superadmin)
            if (_isSuperAdminAccount || _isAdminAccount)
              Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Transform.scale(
                      scale: 0.8,
                      child: Checkbox(
                        value: _includeCurrentUser,
                        onChanged: (v) {
                          setState(() {
                            _includeCurrentUser = v ?? false;
                            _selectedKasirName = null;
                          });
                          _loadUsers();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() {
                          _includeCurrentUser = !_includeCurrentUser;
                          _selectedKasirName = null;
                        });
                        _loadUsers();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Termasuk akun saya (${_getCashierNameFromAuth(context)})',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (_isSuperAdminAccount || _isAdminAccount)
              const SizedBox(height: 10),
            if (_loadingUsers)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Memuat daftar kasir...',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<String>(
                value:
                    (_selectedKasirName != null &&
                        _users.any((u) => _userName(u) == _selectedKasirName))
                    ? _selectedKasirName
                    : null,
                isExpanded: true,
                hint: Text(
                  _users.isEmpty ? 'Tidak ada user staff/admin' : 'Pilih Kasir',
                ),
                items: _users.map((u) {
                  final name = _userName(u);
                  return DropdownMenuItem(
                    value: name,
                    child: Text(
                      name.isEmpty ? '-' : name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  );
                }).toList(),
                onChanged: _users.isEmpty
                    ? null
                    : (v) => setState(() => _selectedKasirName = v),
                decoration: _inputDec(
                  label: 'Kasir',
                  hint: 'Pilih kasir',
                  prefixIcon: Icons.person_rounded,
                ),
              ),
          ],
        ],
      ),
    );
  }

  // =========================
  // DATE PICKER UI
  // =========================
  String _dateText() {
    if (_reportDateType == ReportDateType.daily) {
      return _selectedDate == null
          ? 'Belum dipilih'
          : DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate!);
    }

    return _selectedDateRange == null
        ? 'Belum dipilih'
        : '${DateFormat('d MMM', 'id_ID').format(_selectedDateRange!.start)}'
              ' - ${DateFormat('d MMM yyyy', 'id_ID').format(_selectedDateRange!.end)}';
  }

  Future<void> _pickDate() async {
    if (_reportDateType == ReportDateType.daily) {
      final date = await showDatePicker(
        context: context,
        initialDate: _selectedDate ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 3650)),
      );
      if (date != null) setState(() => _selectedDate = date);
    } else {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        initialDateRange: _selectedDateRange,
      );
      if (range != null) setState(() => _selectedDateRange = range);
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
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade600),
          ],
        ),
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
      onSelectionChanged: (newSelection) {
        setState(() {
          _reportDateType = newSelection.first;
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

  // =========================
  // UI BUILD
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

    final content = Form(
      key: _formKey,
      child: Column(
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
                    Icons.person_rounded,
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
                        'Kasir otomatis mengikuti akun yang sedang login. Pilih format dan tanggal/periode untuk generate laporan.',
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
                            icon: Icons.badge_rounded,
                            text: 'Kasir: ${_cashierDisplay(context)}',
                          ),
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

          // ===== Kasir Filter (KHUSUS ADMIN & SUPERADMIN)
          if (_isSuperAdminAccount || _isAdminAccount)
            _buildKasirFilter(isMobile: isMobile),
          if (_isSuperAdminAccount || _isAdminAccount)
            const SizedBox(height: 18),

          // ===== Card Filter
          LayoutBuilder(
            builder: (context, c) {
              final bool twoCol = !isMobile && c.maxWidth >= 900;

              final formatField = DropdownButtonFormField<String>(
                value: _selectedFormat,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'PDF', child: Text('PDF')),
                  DropdownMenuItem(
                    value: 'EXCEL',
                    child: Text('Excel (.xlsx)'),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedFormat = v ?? 'PDF'),
                decoration: _inputDec(
                  label: 'Format Laporan',
                  hint: 'Pilih format',
                  prefixIcon: Icons.description_rounded,
                ),
              );

              final dateBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tipe Laporan Tanggal',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _dateTypeSegment(isMobile: isMobile),
                  const SizedBox(height: 12),
                  _datePickerField(),
                  const SizedBox(height: 10),
                  Text(
                    'Catatan: tanggal yang dipilih dianggap WIB.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              );

              return _card(
                title: 'Pilih Tanggal & Format',
                subtitle:
                    'Lengkapi format laporan serta tanggal/periode sebelum download.',
                icon: Icons.tune_rounded,
                child: twoCol
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: formatField),
                          const SizedBox(width: 16),
                          Expanded(child: dateBlock),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          formatField,
                          const SizedBox(height: 14),
                          dateBlock,
                        ],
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
                        'Download laporan kasir',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          fontSize: isMobileSmall ? 12.5 : 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (!_isDateSelected())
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
                      : () => _generateReport(context),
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
      ),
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
  // GENERATE REPORT
  // =========================
  Future<void> _generateReport(BuildContext context) async {
    if (_isLoading) return;

    final formOk = _formKey.currentState?.validate() ?? false;
    if (!formOk) return;

    if (!_isDateSelected()) {
      _showSnackSafe('Silakan pilih tanggal / periode terlebih dahulu');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bookingRepository = context.read<BookingRepository>();

      // ✅ Use /transactions/paid endpoint with limit=10000 for fast download
      final range = _reportRangeWib();
      final transactions = range == null
          ? await bookingRepository.getPaidTransactions(limit: 10000)
          : await bookingRepository.getPaidTransactions(limit: 10000);

      if (transactions.isEmpty) {
        if (!mounted) return;
        _showSnackSafe('Tidak ada data penjualan untuk di-generate');
        return;
      }

      var filtered = List<Transaction>.from(transactions);
      filtered = filtered.where(_isPaid).toList(); // ✅ Hanya PAID
      filtered = _filterByDate(filtered);
      filtered = _filterByKasir(filtered); // ✅ Filter by kasir

      if (filtered.isEmpty) {
        if (!mounted) return;
        _showSnackSafe('Tidak ada data yang sesuai dengan filter');
        return;
      }

      // ✅ Ambil add-ons dari API
      final addOnsMap = await _fetchAddOnsTotals(filtered);

      final totalTransactions = filtered.length;

      // ✅ Total Add-ons
      final totalAddOns = filtered.fold<int>(0, (sum, t) {
        final add = addOnsMap[_addonsKey(t)] ?? 0;
        return sum + add;
      });

      // ✅ Total Pendapatan (Paid) sudah termasuk Add-ons
      final totalRevenue = filtered.fold<int>(0, (sum, t) {
        final base = t.grandTotal ?? 0;
        final add = addOnsMap[_addonsKey(t)] ?? 0;
        return sum + (base + add);
      });

      // summary per hari (WIB)
      final dateSummary = <String, Map<String, dynamic>>{};
      for (final t in filtered) {
        final wib = _toWib(t.transactionDate);
        final dayKey = DateFormat('yyyy-MM-dd').format(wib);

        dateSummary.putIfAbsent(dayKey, () {
          final d = tz.TZDateTime(_jakarta(), wib.year, wib.month, wib.day);
          return {'transactions': 0, 'revenue': 0, 'add_ons': 0, 'date': d};
        });

        final key = _addonsKey(t);
        final add = addOnsMap[key] ?? 0;
        final base = t.grandTotal ?? 0;
        final total = base + add;

        dateSummary[dayKey]!['transactions'] =
            (dateSummary[dayKey]!['transactions'] as int) + 1;

        dateSummary[dayKey]!['revenue'] =
            (dateSummary[dayKey]!['revenue'] as int) + total;

        dateSummary[dayKey]!['add_ons'] =
            (dateSummary[dayKey]!['add_ons'] as int) + add;
      }

      // ✅ payment breakdown (CASH / NON-TUNAI / MIDTRANS)
      final paymentBreakdown = <String, Map<String, int>>{};
      for (final t in filtered) {
        final bucket = _payBucket(t);

        paymentBreakdown.putIfAbsent(
          bucket,
          () => {'count': 0, 'amount': 0, 'add_ons': 0},
        );

        final key = _addonsKey(t);
        final add = addOnsMap[key] ?? 0;
        final base = t.grandTotal ?? 0;
        final total = base + add;

        paymentBreakdown[bucket]!['count'] =
            (paymentBreakdown[bucket]!['count'] ?? 0) + 1;

        paymentBreakdown[bucket]!['amount'] =
            (paymentBreakdown[bucket]!['amount'] ?? 0) + total;

        paymentBreakdown[bucket]!['add_ons'] =
            (paymentBreakdown[bucket]!['add_ons'] ?? 0) + add;
      }

      final cashierName = _cashierDisplay(context);

      if (_selectedFormat == 'PDF') {
        await _exportPdf(
          data: filtered,
          addOnsMap: addOnsMap,
          dateSummary: dateSummary,
          paymentBreakdown: paymentBreakdown,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          totalAddOns: totalAddOns,
          cashierName: cashierName,
        );
      } else {
        await _exportExcel(
          data: filtered,
          addOnsMap: addOnsMap,
          dateSummary: dateSummary,
          paymentBreakdown: paymentBreakdown,
          totalTransactions: totalTransactions,
          totalRevenue: totalRevenue,
          totalAddOns: totalAddOns,
          cashierName: cashierName,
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
  // =========================
  // ✅ PDF HELPERS (RAPI)
  // =========================
  // =========================

  // PDF FONT SUPPORT
  // Using Courier font which has better Unicode support than Helvetica
  // =========================================================
  pw.Font _getPdfFont({bool bold = false}) {
    // Helvetica font - same as other reports for consistency
    return bold ? pw.Font.helveticaBold() : pw.Font.helvetica();
  }

  pw.TextStyle get _pdfTitle =>
      pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 14);

  pw.TextStyle get _pdfSub =>
      pw.TextStyle(font: _getPdfFont(), fontSize: 9, color: PdfColors.grey700);

  pw.TextStyle get _pdfSection =>
      pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 10.5);

  pw.TextStyle get _pdfCell =>
      pw.TextStyle(font: _getPdfFont(), fontSize: 8.6, color: PdfColors.black);

  pw.TextStyle get _pdfCellBold =>
      pw.TextStyle(font: _getPdfFont(bold: true), fontSize: 8.6);

  pw.TextStyle get _pdfSmall =>
      pw.TextStyle(font: _getPdfFont(), fontSize: 8, color: PdfColors.grey800);

  pw.Widget _pdfKvpRow(String left, String right) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(child: pw.Text(left, style: _pdfCell)),
          pw.SizedBox(width: 10),
          pw.Text(right, style: _pdfCellBold),
        ],
      ),
    );
  }

  pw.Widget _pdfSectionTitle(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
      child: pw.Text(text, style: _pdfSection),
    );
  }

  pw.Widget _pdfCellText(
    String text, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
    int maxLines = 1,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        maxLines: maxLines,
        overflow: pw.TextOverflow.clip,
        style: bold ? _pdfCellBold : _pdfCell,
      ),
    );
  }

  pw.TableRow _pdfHeaderRow(List<String> headers) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey300),
      children: headers.map((h) => _pdfCellText(h, bold: true)).toList(),
    );
  }

  pw.Widget _pdfTable({
    required List<String> headers,
    required List<List<pw.Widget>> rows,
    required Map<int, pw.TableColumnWidth> columnWidths,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(width: 0.6, color: PdfColors.grey500),
      columnWidths: columnWidths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        _pdfHeaderRow(headers),
        ...rows.asMap().entries.map((e) {
          final i = e.key;
          final cells = e.value;
          return pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : PdfColors.grey50,
            ),
            children: cells,
          );
        }),
      ],
    );
  }

  // =========================
  // EXPORT PDF (WIB)
  // =========================
  Future<void> _exportPdf({
    required List<Transaction> data,
    required Map<String, int> addOnsMap,
    required Map<String, Map<String, dynamic>> dateSummary,
    required Map<String, Map<String, int>> paymentBreakdown,
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddOns,
    required String cashierName,
  }) async {
    final pdf = pw.Document();

    final kasirLabel =
        (_isSuperAdminAccount || _isAdminAccount) &&
            _includeKasir &&
            (_selectedKasirName ?? '').isNotEmpty
        ? (_selectedKasirName ?? cashierName)
        : cashierName;

    final exportedAt = DateFormat(
      'dd/MM/yyyy HH:mm:ss',
      'id_ID',
    ).format(_wibNow());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 28),
        header: (ctx) {
          // Only show header on first page
          if (ctx.pageNumber > 1) return pw.SizedBox();

          return pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.6),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('LAPORAN PENJUALAN PER KASIR', style: _pdfTitle),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        'Kasir: $kasirLabel • ${_periodText()}',
                        style: _pdfSub,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                      ),
                    ),
                    pw.Text('Export (WIB): $exportedAt', style: _pdfSub),
                  ],
                ),
              ],
            ),
          );
        },
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (ctx) => [
          // ===== RINGKASAN
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('RINGKASAN', style: _pdfSection),
                pw.SizedBox(height: 6),
                _pdfKvpRow('Total Transaksi', '$totalTransactions'),
                _pdfKvpRow('Total Add-ons', _currency.format(totalAddOns)),
                _pdfKvpRow('Total Pendapatan', _currency.format(totalRevenue)),
              ],
            ),
          ),

          // ===== PAYMENT BREAKDOWN - SEPARATED BY TYPE
          if (paymentBreakdown.isNotEmpty) ...[
            _pdfSectionTitle('RINCIAN PEMBAYARAN'),

            // TUNAI
            if (paymentBreakdown.containsKey('CASH'))
              _paymentTablePdfByType(paymentBreakdown, 'CASH', 'TUNAI'),

            // MIDTRANS
            if (paymentBreakdown.containsKey('MIDTRANS'))
              _paymentTablePdfByType(
                paymentBreakdown,
                'MIDTRANS',
                'MIDTRANS (E-Wallet/QRIS)',
              ),

            // NON-TUNAI
            if (paymentBreakdown.containsKey('NON-TUNAI'))
              _paymentTablePdfByType(
                paymentBreakdown,
                'NON-TUNAI',
                'NON-TUNAI (EDC/Transfer)',
              ),
          ],

          // ===== PERFORMA HARIAN
          _pdfSectionTitle('PERFORMA HARIAN (Paid)'),
          _dailyTablePdf(dateSummary),

          // ===== DETAIL
          _pdfSectionTitle('DETAIL TRANSAKSI'),
          _transactionTablePdf(data, addOnsMap),
        ],
      ),
    );

    final bytes = await pdf.save();

    final safeKasir = kasirLabel
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .replaceAll(' ', '_');
    final baseName =
        'laporan_kasir_${safeKasir}_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  pw.Widget _paymentTablePdf(Map<String, Map<String, int>> breakdown) {
    final entries = breakdown.entries.toList()
      ..sort(
        (a, b) => (b.value['amount'] ?? 0).compareTo(a.value['amount'] ?? 0),
      );

    final rows = <List<pw.Widget>>[];
    for (final e in entries) {
      final count = e.value['count'] ?? 0;
      final add = e.value['add_ons'] ?? 0;
      final amount = e.value['amount'] ?? 0;

      rows.add([
        _pdfCellText(e.key, maxLines: 1),
        _pdfCellText('$count', align: pw.TextAlign.center),
        _pdfCellText(_currency.format(add), align: pw.TextAlign.right),
        _pdfCellText(_currency.format(amount), align: pw.TextAlign.right),
      ]);
    }

    return _pdfTable(
      headers: const ['Metode', 'Jumlah', 'Add-ons', 'Total'],
      columnWidths: {
        0: const pw.FlexColumnWidth(3),
        1: const pw.FlexColumnWidth(1.2),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(2),
      },
      rows: rows,
    );
  }

  /// Separate payment table by type (Tunai, Non-Tunai, Midtrans)
  pw.Widget _paymentTablePdfByType(
    Map<String, Map<String, int>> breakdown,
    String typeKey,
    String displayName,
  ) {
    final data = breakdown[typeKey];
    if (data == null) return pw.SizedBox();

    final count = data['count'] ?? 0;
    final add = data['add_ons'] ?? 0;
    final amount = data['amount'] ?? 0;

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Table(
        border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey400),
        columnWidths: {
          0: const pw.FlexColumnWidth(2),
          1: const pw.FlexColumnWidth(1),
          2: const pw.FlexColumnWidth(2),
          3: const pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: [
              _pdfCellText(displayName, bold: true),
              _pdfCellText('Jml', bold: true, align: pw.TextAlign.center),
              _pdfCellText('Add-ons', bold: true, align: pw.TextAlign.right),
              _pdfCellText('Total', bold: true, align: pw.TextAlign.right),
            ],
          ),
          pw.TableRow(
            children: [
              _pdfCellText('$count transaksi'),
              _pdfCellText('$count', align: pw.TextAlign.center),
              _pdfCellText(_currency.format(add), align: pw.TextAlign.right),
              _pdfCellText(_currency.format(amount), align: pw.TextAlign.right),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _dailyTablePdf(Map<String, Map<String, dynamic>> summary) {
    final entries = summary.entries.toList()
      ..sort(
        (a, b) => (a.value['date'] as DateTime).compareTo(
          b.value['date'] as DateTime,
        ),
      );

    final rows = <List<pw.Widget>>[];
    for (final e in entries) {
      final d = e.value['date'] as DateTime;
      final trx = e.value['transactions'] as int;
      final add = (e.value['add_ons'] as int?) ?? 0;
      final rev = e.value['revenue'] as int;

      rows.add([
        _pdfCellText(DateFormat('dd/MM/yyyy', 'id_ID').format(d)),
        _pdfCellText('$trx', align: pw.TextAlign.center),
        _pdfCellText(_currency.format(add), align: pw.TextAlign.right),
        _pdfCellText(_currency.format(rev), align: pw.TextAlign.right),
      ]);
    }

    return _pdfTable(
      headers: const ['Tanggal', 'Transaksi', 'Add-ons', 'Total'],
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(1.2),
        2: const pw.FlexColumnWidth(2),
        3: const pw.FlexColumnWidth(2),
      },
      rows: rows,
    );
  }

  pw.Widget _transactionTablePdf(
    List<Transaction> data,
    Map<String, int> addOnsMap,
  ) {
    final headers = const [
      'No',
      'Tanggal\n(WIB)',
      'Tiket Utama',
      'Jml',
      'Tiket Pendamping',
      'Jml',
      'Event',
      'Add-on',
      'Total',
    ];

    final rows = <List<pw.Widget>>[];

    for (final entry in data.asMap().entries) {
      final i = entry.key + 1;
      final t = entry.value;

      final key = _addonsKey(t);
      final add = addOnsMap[key] ?? 0;
      final total = (t.grandTotal ?? 0) + add;

      // Extract tickets
      final mainTicket = _extractMainTicket(t);
      final companionTickets = _extractCompanionTickets(t);

      final mainTicketName = _ticketName(mainTicket);
      final mainTicketQty = _ticketQty(mainTicket);

      final companionTicketStr = companionTickets.isEmpty
          ? '-'
          : companionTickets.map((t) => _ticketName(t)).join(', ');

      final companionTicketQty = companionTickets.fold<int>(
        0,
        (sum, t) => sum + _ticketQty(t),
      );

      // Format date and time together
      final wibDate = _toWib(t.transactionDate);
      final dateTimeStr = DateFormat('dd/MM/yyyy\nHH:mm').format(wibDate);

      rows.add([
        _pdfCellText('$i', align: pw.TextAlign.center),
        _pdfCellText(dateTimeStr, maxLines: 2),
        _pdfCellText(mainTicketName == '-' ? '-' : mainTicketName, maxLines: 1),
        _pdfCellText('$mainTicketQty', align: pw.TextAlign.center),
        _pdfCellText(companionTicketStr, maxLines: 1),
        _pdfCellText('$companionTicketQty', align: pw.TextAlign.center),
        _pdfCellText(t.eventName ?? '-', maxLines: 1),
        _pdfCellText(_currency.format(add), align: pw.TextAlign.right),
        _pdfCellText(_currency.format(total), align: pw.TextAlign.right),
      ]);
    }

    // Column widths - widened No column
    return _pdfTable(
      headers: headers,
      columnWidths: {
        0: const pw.FixedColumnWidth(28), // No - widened for 100+ data
        1: const pw.FlexColumnWidth(1.2), // Tanggal
        2: const pw.FlexColumnWidth(2.0), // Tiket Utama
        3: const pw.FixedColumnWidth(25), // Jml
        4: const pw.FlexColumnWidth(2.0), // Tiket Pendamping
        5: const pw.FixedColumnWidth(28), // Jml
        6: const pw.FlexColumnWidth(1.8), // Event
        7: const pw.FixedColumnWidth(40), // Add-on
        8: const pw.FixedColumnWidth(45), // Total
      },
      rows: rows,
    );
  }

  // =========================
  // EXPORT EXCEL (.xlsx)
  // =========================
  Future<void> _exportExcel({
    required List<Transaction> data,
    required Map<String, int> addOnsMap,
    required Map<String, Map<String, dynamic>> dateSummary,
    required Map<String, Map<String, int>> paymentBreakdown,
    required int totalTransactions,
    required int totalRevenue,
    required int totalAddOns,
    required String cashierName,
  }) async {
    final excel = ex.Excel.createExcel();

    final sh = excel['Rekap Kasir'];

    sh.appendRow([ex.TextCellValue('LAPORAN PENJUALAN PER KASIR')]);

    final kasirLabel =
        (_isSuperAdminAccount || _isAdminAccount) &&
            _includeKasir &&
            (_selectedKasirName ?? '').isNotEmpty
        ? (_selectedKasirName ?? cashierName)
        : cashierName;

    sh.appendRow([ex.TextCellValue('Kasir'), ex.TextCellValue(kasirLabel)]);
    sh.appendRow([
      ex.TextCellValue('Periode'),
      ex.TextCellValue(_periodText()),
    ]);
    sh.appendRow([
      ex.TextCellValue('Export (WIB)'),
      ex.TextCellValue(
        DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(_wibNow()),
      ),
    ]);
    sh.appendRow([ex.TextCellValue('')]);

    sh.appendRow([ex.TextCellValue('RINGKASAN')]);
    sh.appendRow([
      ex.TextCellValue('Total Transaksi'),
      ex.IntCellValue(totalTransactions),
    ]);
    sh.appendRow([
      ex.TextCellValue('Total Add-ons'),
      ex.TextCellValue(_currency.format(totalAddOns)),
    ]);
    sh.appendRow([
      ex.TextCellValue('Total Pendapatan'),
      ex.TextCellValue(_currency.format(totalRevenue)),
    ]);
    sh.appendRow([ex.TextCellValue('')]);

    // ===== PAYMENT BREAKDOWN - SEPARATED BY TYPE (TUNAI / MIDTRANS / NON-TUNAI)
    if (paymentBreakdown.isNotEmpty) {
      sh.appendRow([ex.TextCellValue('RINCIAN PEMBAYARAN')]);
      sh.appendRow([ex.TextCellValue('')]);

      // TUNAI
      if (paymentBreakdown.containsKey('CASH')) {
        final cash = paymentBreakdown['CASH']!;
        sh.appendRow([ex.TextCellValue('TUNAI')]);
        sh.appendRow([
          ex.TextCellValue('Jumlah Transaksi'),
          ex.IntCellValue(cash['count'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total Add-ons'),
          ex.IntCellValue(cash['add_ons'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total'),
          ex.IntCellValue(cash['amount'] ?? 0),
        ]);
        sh.appendRow([ex.TextCellValue('')]);
      }

      // MIDTRANS
      if (paymentBreakdown.containsKey('MIDTRANS')) {
        final midtrans = paymentBreakdown['MIDTRANS']!;
        sh.appendRow([ex.TextCellValue('MIDTRANS (E-Wallet/QRIS)')]);
        sh.appendRow([
          ex.TextCellValue('Jumlah Transaksi'),
          ex.IntCellValue(midtrans['count'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total Add-ons'),
          ex.IntCellValue(midtrans['add_ons'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total'),
          ex.IntCellValue(midtrans['amount'] ?? 0),
        ]);
        sh.appendRow([ex.TextCellValue('')]);
      }

      // NON-TUNAI
      if (paymentBreakdown.containsKey('NON-TUNAI')) {
        final nonTunai = paymentBreakdown['NON-TUNAI']!;
        sh.appendRow([ex.TextCellValue('NON-TUNAI (EDC/Transfer)')]);
        sh.appendRow([
          ex.TextCellValue('Jumlah Transaksi'),
          ex.IntCellValue(nonTunai['count'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total Add-ons'),
          ex.IntCellValue(nonTunai['add_ons'] ?? 0),
        ]);
        sh.appendRow([
          ex.TextCellValue('Total'),
          ex.IntCellValue(nonTunai['amount'] ?? 0),
        ]);
        sh.appendRow([ex.TextCellValue('')]);
      }
    }

    if (dateSummary.isNotEmpty) {
      final entries = dateSummary.entries.toList()
        ..sort(
          (a, b) => (a.value['date'] as DateTime).compareTo(
            b.value['date'] as DateTime,
          ),
        );

      sh.appendRow([ex.TextCellValue('PERFORMA HARIAN (Paid)')]);
      sh.appendRow([
        ex.TextCellValue('Tanggal'),
        ex.TextCellValue('Transaksi'),
        ex.TextCellValue('Add-ons'),
        ex.TextCellValue('Total'),
      ]);
      for (final e in entries) {
        final d = e.value['date'] as DateTime;
        sh.appendRow([
          ex.TextCellValue(DateFormat('dd/MM/yyyy', 'id_ID').format(d)),
          ex.IntCellValue(e.value['transactions'] as int),
          ex.IntCellValue((e.value['add_ons'] as int?) ?? 0),
          ex.IntCellValue(e.value['revenue'] as int),
        ]);
      }
      sh.appendRow([ex.TextCellValue('')]);
    }

    final detail = excel['Detail Transaksi'];
    detail.appendRow([
      ex.TextCellValue('No'),
      ex.TextCellValue('Tanggal'),
      ex.TextCellValue('Tiket Utama'),
      ex.TextCellValue('Jml'),
      ex.TextCellValue('Tiket Pendamping'),
      ex.TextCellValue('Jml'),
      ex.TextCellValue('Event'),
      ex.TextCellValue('Add-on'),
      ex.TextCellValue('Total'),
    ]);

    for (var i = 0; i < data.length; i++) {
      final t = data[i];

      final key = _addonsKey(t);
      final add = addOnsMap[key] ?? 0;
      final total = (t.grandTotal ?? 0) + add;

      // ✅ Extract tickets - prioritize from Transaction model fields
      final mainTicket = _extractMainTicket(t);
      final companionTickets = _extractCompanionTickets(t);

      // ✅ Get ticket names - use saleEvent name from details if available
      String mainTicketName = '-';
      int mainTicketQty = 0;
      
      if (mainTicket != null) {
        mainTicketName = _ticketName(mainTicket);
        mainTicketQty = _ticketQty(mainTicket);
        
        // If name is still '-', try to get from transaction details
        if (mainTicketName == '-' && t.details.isNotEmpty) {
          mainTicketName = t.details.first.saleEvent?.name ?? '-';
          mainTicketQty = t.details.first.qty;
        }
      } else if (t.details.isNotEmpty) {
        // Fallback: extract from details directly
        for (final detail in t.details) {
          if (detail.qty > 0) {
            mainTicketName = detail.saleEvent?.name ?? 'Tiket Utama';
            mainTicketQty = detail.qty;
            break;
          }
        }
      }

      // ✅ Get companion ticket info
      String companionTicketStr = '-';
      int companionTicketQty = 0;
      
      if (companionTickets.isNotEmpty) {
        companionTicketStr = companionTickets.map((t) => _ticketName(t)).join(', ');
        companionTicketQty = companionTickets.fold<int>(0, (sum, t) => sum + _ticketQty(t));
      } else if (t.details.isNotEmpty) {
        // Fallback: extract companion from details
        for (final detail in t.details) {
          if (detail.companionQty > 0) {
            companionTicketStr = '${detail.saleEvent?.name ?? 'Tiket'} Pendamping';
            companionTicketQty += detail.companionQty;
          }
        }
      }

      // Format date and time together
      final wibDate = _toWib(t.transactionDate);
      final dateTimeStr = DateFormat('dd/MM/yyyy HH:mm').format(wibDate);

      detail.appendRow([
        ex.IntCellValue(i + 1),
        ex.TextCellValue(dateTimeStr),
        ex.TextCellValue(mainTicketName == '-' ? '-' : mainTicketName),
        ex.IntCellValue(mainTicketQty),
        ex.TextCellValue(companionTicketStr),
        ex.IntCellValue(companionTicketQty),
        ex.TextCellValue(t.eventName ?? '-'),
        ex.IntCellValue(add),
        ex.IntCellValue(total),
      ]);
    }

    if (excel.sheets.keys.contains('Sheet1') && excel.sheets.keys.length > 1) {
      excel.delete('Sheet1');
    }

    final bytes = excel.encode();
    if (bytes == null) {
      if (!mounted) return;
      _showSnackSafe('❌ Gagal membuat file Excel');
      return;
    }

    final safeKasir = kasirLabel
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '')
        .replaceAll(' ', '_');
    final baseName =
        'laporan_kasir_${safeKasir}_${DateFormat('yyyyMMdd_HHmm').format(_wibNow())}';

    await FileSaver.instance.saveFile(
      name: baseName,
      bytes: Uint8List.fromList(bytes),
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }
}
