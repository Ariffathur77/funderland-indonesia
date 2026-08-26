import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, debugPrint, debugPrintStack;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/device.dart' as model;
import 'package:funderland_indonesia/models/event_add_on.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/models/event_package.dart';
import 'package:funderland_indonesia/models/event_price_schedule.dart';
import 'package:funderland_indonesia/repositories/event_addon_repository.dart';
import 'package:funderland_indonesia/repositories/event_package_repository.dart';
import 'package:funderland_indonesia/repositories/event_price_schedule_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

/// Result object returned by EventForm after submission
class EventFormResult {
  final EventManagement event;
  final List<EventAddOn> addOns;
  final List<EventPackage> packages;
  final List<EventPriceSchedule> priceSchedules;

  EventFormResult({
    required this.event,
    required this.addOns,
    required this.packages,
    required this.priceSchedules,
  });
}

class HolidayCheckResult {
  final bool hasWeekend;
  final bool hasHoliday;
  final bool isPremium; // weekend ATAU hari libur
  final List<String> weekendDays;
  final List<Map<String, String>> holidayDays; // [{date, name}]
  final List<String> allPremiumDates;

  const HolidayCheckResult({
    required this.hasWeekend,
    required this.hasHoliday,
    required this.isPremium,
    required this.weekendDays,
    required this.holidayDays,
    required this.allPremiumDates,
  });

  factory HolidayCheckResult.empty() => const HolidayCheckResult(
    hasWeekend: false,
    hasHoliday: false,
    isPremium: false,
    weekendDays: [],
    holidayDays: [],
    allPremiumDates: [],
  );

  factory HolidayCheckResult.fromJson(Map<String, dynamic> json) {
    return HolidayCheckResult(
      hasWeekend: json['has_weekend'] as bool? ?? false,
      hasHoliday: json['has_holiday'] as bool? ?? false,
      isPremium: json['is_premium'] as bool? ?? false,
      weekendDays: List<String>.from(json['weekend_days'] ?? []),
      holidayDays: (json['holiday_days'] as List<dynamic>? ?? [])
          .map((e) => Map<String, String>.from(e as Map))
          .toList(),
      allPremiumDates: List<String>.from(json['all_premium_dates'] ?? []),
    );
  }
}

class EventForm extends StatefulWidget {
  final EventManagement? event;
  final Future<bool> Function(EventFormResult result)? onSubmit;
  const EventForm({super.key, this.event, this.onSubmit});

  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  final _formKey = GlobalKey<FormState>();

  // =========================
  // Controllers
  // =========================
  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _ticketPriceController;
  late TextEditingController _weekendPriceController;
  late TextEditingController _companionPriceController;
  late TextEditingController _companionWeekendPriceController;
  late TextEditingController _promoPriceController;
  late TextEditingController _promoWeekendPriceController;
  late TextEditingController _percentController;

  // =========================
  // Focus nodes (ENTER fix)
  // =========================
  final FocusNode _fnName = FocusNode(debugLabel: 'fnName');
  final FocusNode _fnDesc = FocusNode(debugLabel: 'fnDesc');
  final FocusNode _fnTicket = FocusNode(debugLabel: 'fnTicket');
  final FocusNode _fnWeekend = FocusNode(debugLabel: 'fnWeekend');
  final FocusNode _fnCompanion = FocusNode(debugLabel: 'fnCompanion');
  final FocusNode _fnCompanionWeekend = FocusNode(
    debugLabel: 'fnCompanionWeekend',
  );
  final FocusNode _fnPromoPrice = FocusNode(debugLabel: 'fnPromoPrice');
  final FocusNode _fnPromoWeekend = FocusNode(debugLabel: 'fnPromoWeekend');

  bool _promoEnabled = false;
  DateTime? _promoStartDate;
  DateTime? _promoEndDate;

  bool _freeCompanion = false;
  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedCategoryId;
  int? _selectedLocationId;
  List<int> _selectedDeviceIds = [];

  bool _payCash = true;
  bool _payMidtrans = true;
  bool _payNonTunai = true;

  Uint8List? _bannerBytes;
  String? _bannerFileName;
  String? _existingBannerUrl;

  // ✅ Add-Ons
  late final EventAddOnRepository _addOnRepo;
  bool _loadingAddOns = false;
  bool _submitting = false;
  List<EventAddOn> _addOns = [];
  List<EventAddOn> _draftAddOns = [];

  // ✅ [NEW] Packages
  late final EventPackageRepository _packageRepo;
  bool _loadingPackages = false;
  List<EventPackage> _packages = [];
  List<EventPackage> _draftPackages = [];

  // ✅ [NEW] Price Schedules
  late final EventPriceScheduleRepository _scheduleRepo;
  bool _loadingSchedules = false;
  List<EventPriceSchedule> _schedules = [];
  List<EventPriceSchedule> _draftSchedules = [];

  bool get _isEditMode => widget.event != null;
  bool _priceTouched = false;
  HolidayCheckResult? _holidayResult;
  bool _checkingHolidays = false;

  bool? _lastSubmitSuccess;
  String? _lastSubmitMessage;
  // ✅ Cegah double-submit: begitu CREATE sukses, kunci form supaya
  // klik "Simpan" lagi tidak bikin event duplikat.
  bool _createLocked = false;

  List<FocusNode> get _focusOrder {
    if (_promoEnabled) {
      return [
        _fnName,
        _fnDesc,
        _fnTicket,
        _fnWeekend,
        _fnCompanion,
        _fnCompanionWeekend,
        _fnPromoPrice,
        _fnPromoWeekend,
      ];
    }
    return [
      _fnName,
      _fnDesc,
      _fnTicket,
      _fnWeekend,
      _fnCompanion,
      _fnCompanionWeekend,
    ];
  }

  FocusNode get _lastSubmitFocus =>
      _promoEnabled ? _fnPromoWeekend : _fnCompanionWeekend;

  String _fmtIntToId(int? v) {
    if (v == null) return '';
    return NumberFormat.decimalPattern('id_ID').format(v);
  }

  int _parseCurrency(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(cleaned) ?? 0;
  }

  int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.round();
    return _parseCurrency(v.toString());
  }

  @override
  void initState() {
    super.initState();
    final event = widget.event;

    _nameController = TextEditingController(text: event?.name ?? '');
    _descController = TextEditingController(text: event?.description ?? '');

    _ticketPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.ticketPrice)),
    );
    _weekendPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.weekendPrice)),
    );
    _companionPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.companionTicketPrice)),
    );
    _companionWeekendPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.companionWeekendPrice)),
    );
    _promoPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.promoPrice)),
    );
    _promoWeekendPriceController = TextEditingController(
      text: _fmtIntToId(_toInt(event?.promoWeekendPrice)),
    );
    _percentController = TextEditingController(
      text: (event?.percent != null && event!.percent! > 0)
          ? event.percent!.toStringAsFixed(
              event.percent! == event.percent!.truncateToDouble() ? 0 : 1,
            )
          : '',
    );

    _promoStartDate = event?.promoStartDate;
    _promoEndDate = event?.promoEndDate;
    _promoEnabled = event?.promoEnabled ?? false;
    if (_promoEnabled) {
      final p1 = _toInt(event?.promoPrice);
      final p2 = _toInt(event?.promoWeekendPrice);
      if ((p1 <= 0 && p2 <= 0) ||
          _promoStartDate == null ||
          _promoEndDate == null) {
        _promoEnabled = false;
        _promoPriceController.clear();
        _promoWeekendPriceController.clear();
        _promoStartDate = null;
        _promoEndDate = null;
      }
    }

    _freeCompanion = event?.freeCompanion ?? false;
    _startDate = event?.startDate;
    _endDate = event?.endDate;
    _selectedCategoryId = event?.category.id;
    _selectedLocationId = event?.location.id;
    _selectedDeviceIds = event?.devices.map((d) => d.id).toList() ?? [];

    _payCash = event?.cashEnabled ?? true;
    _payMidtrans = event?.midtransEnabled ?? true;
    _payNonTunai = event?.nonTunaiEnabled ?? true;

    _existingBannerUrl = _normalizeBannerUrl(event?.bannerImage);

    final api = context.read<ApiClient>();
    _addOnRepo = EventAddOnRepository(api);
    _packageRepo = EventPackageRepository(api);
    _scheduleRepo = EventPriceScheduleRepository(api);

    if (_isEditMode && (event?.id ?? 0) > 0) {
      _loadAddOns();
      _loadPackages();
      _loadSchedules();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _ticketPriceController.dispose();
    _weekendPriceController.dispose();
    _companionPriceController.dispose();
    _companionWeekendPriceController.dispose();
    _promoPriceController.dispose();
    _promoWeekendPriceController.dispose();
    _percentController.dispose();

    _fnName.dispose();
    _fnDesc.dispose();
    _fnTicket.dispose();
    _fnWeekend.dispose();
    _fnCompanion.dispose();
    _fnCompanionWeekend.dispose();
    _fnPromoPrice.dispose();
    _fnPromoWeekend.dispose();
    super.dispose();
  }

  // =========================
  // ENTER handling
  // =========================
  bool _isEnterKey(KeyEvent e) =>
      e.logicalKey == LogicalKeyboardKey.enter ||
      e.logicalKey == LogicalKeyboardKey.numpadEnter;

  void _focusNextFrom(FocusNode current) {
    final order = _focusOrder;
    final idx = order.indexOf(current);
    if (idx < 0) return;
    if (current == _lastSubmitFocus || idx == order.length - 1) {
      _submitForm();
      return;
    }
    FocusScope.of(context).requestFocus(order[idx + 1]);
  }

  KeyEventResult _onRootKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!_isEnterKey(event)) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus;
    if (HardwareKeyboard.instance.isControlPressed) {
      _submitForm();
      return KeyEventResult.handled;
    }
    if (focused == _fnDesc) return KeyEventResult.ignored;
    if (focused is FocusNode && _focusOrder.contains(focused)) {
      _focusNextFrom(focused);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // =========================
  // Data loaders
  // =========================
  Future<void> _loadAddOns() async {
    final eventId = widget.event?.id ?? 0;
    if (eventId <= 0) return;
    setState(() {
      _loadingAddOns = true;
      _addOns = [];
    });
    try {
      final list = await _addOnRepo.listAddOns(eventId);
      if (!mounted) return;
      setState(() => _addOns = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal load add-ons: $e')));
    } finally {
      if (mounted) setState(() => _loadingAddOns = false);
    }
  }

  Future<void> _loadPackages() async {
    final eventId = widget.event?.id ?? 0;
    if (eventId <= 0) return;
    setState(() {
      _loadingPackages = true;
      _packages = [];
    });
    try {
      final list = await _packageRepo.listPackages(eventId);
      if (!mounted) return;
      setState(() => _packages = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal load paketan: $e')));
    } finally {
      if (mounted) setState(() => _loadingPackages = false);
    }
  }

  Future<void> _loadSchedules() async {
    final eventId = widget.event?.id ?? 0;
    if (eventId <= 0) return;
    setState(() {
      _loadingSchedules = true;
      _schedules = [];
    });
    try {
      final list = await _scheduleRepo.list(eventId);
      if (!mounted) return;
      setState(() => _schedules = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal load jadwal harga: $e')));
    } finally {
      if (mounted) setState(() => _loadingSchedules = false);
    }
  }

  // =========================
  // Pickers
  // =========================
  Future<DateTime?> _pickDateTimeDialog(
    BuildContext context,
    DateTime? current,
  ) async {
    final initial = current ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null) return null;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null) return null;
    return DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
  }

  String? _normalizeBannerUrl(String? url) {
    if (url == null) return null;
    var u = url.trim();
    if (u.isEmpty) return null;
    if (u.startsWith('blob:')) return null;
    if (u.startsWith('//')) u = 'https:$u';
    if (u.startsWith('http://')) u = 'https://${u.substring(7)}';
    u = u.replaceFirst('/uploads/uploads/', '/uploads/');
    if (u.startsWith('/uploads/')) u = 'https://funderlandindonesia.com$u';
    return u;
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;
      final bytes = await pickedFile.readAsBytes();
      final name = pickedFile.name.trim().isNotEmpty
          ? pickedFile.name.trim()
          : 'banner.jpg';
      if (!mounted) return;
      setState(() {
        _bannerBytes = bytes;
        _bannerFileName = name;
        _existingBannerUrl = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error memilih gambar: $e')));
    }
  }

  Future<void> _pickDate(bool isStartDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStartDate ? _startDate : _endDate) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStartDate) {
        _startDate = picked;
        if (_endDate == null || _endDate!.isBefore(picked)) {
          _endDate = picked.add(const Duration(days: 1));
        }
      } else {
        _endDate = picked;
        if (_startDate != null && picked.isBefore(_startDate!)) {
          _startDate = picked;
        }
      }
      // reset hasil lama supaya info text tidak stale
      _holidayResult = null;
    });
    // panggil cek hari libur ke backend
    await _fetchAndUpdatePrices();
  }

  Future<void> _pickPromoDateTime({required bool isStart}) async {
    final current = isStart ? _promoStartDate : _promoEndDate;
    final initial = current ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null) return;
    final dt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    setState(() {
      if (isStart) {
        _promoStartDate = dt;
        if (_promoEndDate == null || _promoEndDate!.isBefore(dt)) {
          _promoEndDate = dt.add(const Duration(hours: 1));
        }
      } else {
        _promoEndDate = dt;
        if (_promoStartDate != null && dt.isBefore(_promoStartDate!)) {
          _promoStartDate = dt;
        }
      }
    });
  }

  /// Panggil endpoint backend, lalu update harga otomatis.
  Future<void> _fetchAndUpdatePrices() async {
    if (_startDate == null || _endDate == null) return;
    if (_isEditMode) return; // edit mode: jangan override harga yg sudah ada
    if (_priceTouched) return; // user sudah isi manual: jangan override

    setState(() => _checkingHolidays = true);
    try {
      final api = context.read<ApiClient>();
      final startStr = DateFormat('yyyy-MM-dd').format(_startDate!);
      final endStr = DateFormat('yyyy-MM-dd').format(_endDate!);

      // Sesuaikan path dengan base URL ApiClient-mu
      final response = await api.get(
        '/events/check-holidays',
        queryParameters: {'start_date': startStr, 'end_date': endStr},
      );

      // response.data adalah Map dari success_response backend
      final data = response['data'] as Map<String, dynamic>? ?? {};
      final result = HolidayCheckResult.fromJson(data);

      if (!mounted) return;
      setState(() => _holidayResult = result);
      _applyAutoPrices(result);
    } catch (e) {
      // fallback ke logika lokal (offline-safe)
      debugPrint('⚠️ Gagal cek hari libur dari server: $e');
      if (!mounted) return;
      _applyAutoPricesLocal();
    } finally {
      if (mounted) setState(() => _checkingHolidays = false);
    }
  }

  /// Terapkan harga berdasarkan hasil dari backend.
  void _applyAutoPrices(HolidayCheckResult result) {
    if (result.isPremium) {
      // Ada weekend DAN/ATAU hari libur → pakai tarif premium/weekend
      _ticketPriceController.text = '500.000';
      _weekendPriceController.text = '500.000';
      _companionPriceController.text = '250.000';
      _companionWeekendPriceController.text = '250.000';
    } else {
      // Murni hari kerja biasa
      _ticketPriceController.text = '300.000';
      _weekendPriceController.text = '500.000';
      _companionPriceController.text = '150.000';
      _companionWeekendPriceController.text = '250.000';
    }
  }

  /// Fallback offline: cek weekend saja (tanpa hari libur).
  void _applyAutoPricesLocal() {
    if (_startDate == null || _endDate == null) return;
    bool hasWeekend = false;
    DateTime cur = _startDate!;
    while (cur.isBefore(_endDate!.add(const Duration(days: 1)))) {
      if (cur.weekday == DateTime.saturday || cur.weekday == DateTime.sunday) {
        hasWeekend = true;
        break;
      }
      cur = cur.add(const Duration(days: 1));
    }
    if (hasWeekend) {
      _ticketPriceController.text = '500.000';
      _weekendPriceController.text = '500.000';
      _companionPriceController.text = '250.000';
      _companionWeekendPriceController.text = '250.000';
    } else {
      _ticketPriceController.text = '300.000';
      _weekendPriceController.text = '500.000';
      _companionPriceController.text = '150.000';
      _companionWeekendPriceController.text = '250.000';
    }
  }

  String _getPriceInfoText() {
    if (_startDate == null || _endDate == null) return '';
    if (_checkingHolidays) return 'Memeriksa hari libur…';

    final result = _holidayResult;
    if (result == null) {
      // belum ada hasil server → fallback lokal
      bool hasWeekend = false;
      DateTime cur = _startDate!;
      while (cur.isBefore(_endDate!.add(const Duration(days: 1)))) {
        if (cur.weekday == DateTime.saturday ||
            cur.weekday == DateTime.sunday) {
          hasWeekend = true;
          break;
        }
        cur = cur.add(const Duration(days: 1));
      }
      return hasWeekend
          ? 'Event mencakup hari weekend. Harga disesuaikan ke tarif weekend.'
          : 'Event hanya di hari kerja. Harga menggunakan tarif weekday.';
    }

    if (!result.isPremium) {
      return 'Event hanya di hari kerja biasa. Harga menggunakan tarif weekday.';
    }

    final parts = <String>[];
    if (result.hasWeekend) {
      parts.add('${result.weekendDays.length} hari weekend (Sabtu/Minggu)');
    }
    if (result.hasHoliday) {
      final names = result.holidayDays.map((h) => h['name'] ?? '').join(', ');
      parts.add('hari libur nasional: $names');
    }
    return 'Event mencakup ${parts.join(' dan ')}. Harga disesuaikan ke tarif premium/weekend.';
  }

  // =========================
  // Submit
  // =========================
  void _submitForm() async {
    // ✅ Kalau sudah create sukses sekali (mode tambah, bukan edit),
    // jangan izinkan submit lagi — mencegah event duplikat.
    if (_submitting || (_createLocked && !_isEditMode)) return;
    setState(() => _submitting = true);
    try {
      final ok = _formKey.currentState?.validate() ?? false;
      if (!ok) return;

      if (!_payCash && !_payMidtrans && !_payNonTunai) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '❌ Pilih minimal 1 metode pembayaran (Cash/Midtrans).',
            ),
          ),
        );
        return;
      }

      final categoryState = context.read<CategoryBloc>().state;
      final locationState = context.read<EventLocationBloc>().state;
      final deviceState = context.read<DeviceBloc>().state;

      EventCategory? selectedCategory;
      EventLocation? selectedLocation;
      List<model.Device> selectedDevices = [];

      if (categoryState is CategoryLoaded && _selectedCategoryId != null) {
        selectedCategory = categoryState.categories.firstWhereOrNull(
          (c) => c.id == _selectedCategoryId,
        );
      }
      if (locationState is LocationLoaded && _selectedLocationId != null) {
        selectedLocation = locationState.locations.firstWhereOrNull(
          (l) => l.id == _selectedLocationId,
        );
      }
      if (deviceState is DeviceLoaded) {
        selectedDevices = deviceState.devices
            .where((d) => _selectedDeviceIds.contains(d.id))
            .toList();
      }

      if (selectedCategory == null || selectedLocation == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("❌ Kategori dan Lokasi harus dipilih!")),
        );
        return;
      }

      if (_promoEnabled) {
        final p1 = _parseCurrency(_promoPriceController.text);
        final p2 = _parseCurrency(_promoWeekendPriceController.text);
        if (p1 <= 0 && p2 <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("❌ Harga promo wajib diisi (weekday/weekend)."),
            ),
          );
          return;
        }
        if (_promoStartDate == null || _promoEndDate == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("❌ Periode promo wajib diisi (mulai & berakhir)!"),
            ),
          );
          return;
        }
        if (_promoEndDate!.isBefore(_promoStartDate!)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "❌ Promo berakhir tidak boleh sebelum promo mulai!",
              ),
            ),
          );
          return;
        }
      }

      final bannerImageToKeep = _existingBannerUrl ?? widget.event?.bannerImage;
      final promoPriceValue = _parseCurrency(_promoPriceController.text);
      final promoWeekendValue = _parseCurrency(
        _promoWeekendPriceController.text,
      );
      final percentValue = double.tryParse(_percentController.text.trim());

      final eventToSubmit = EventManagement(
        id: widget.event?.id ?? 0,
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        ticketPrice: _parseCurrency(_ticketPriceController.text),
        weekendPrice: _parseCurrency(_weekendPriceController.text),
        companionTicketPrice: _parseCurrency(_companionPriceController.text),
        companionWeekendPrice: _parseCurrency(
          _companionWeekendPriceController.text,
        ),
        freeCompanion: _freeCompanion,
        cashEnabled: _payCash,
        midtransEnabled: _payMidtrans,
        nonTunaiEnabled: _payNonTunai,
        promoEnabled: _promoEnabled,
        promoPrice: (_promoEnabled && promoPriceValue > 0)
            ? promoPriceValue
            : null,
        promoWeekendPrice: (_promoEnabled && promoWeekendValue > 0)
            ? promoWeekendValue
            : null,
        promoStartDate: _promoEnabled ? _promoStartDate : null,
        promoEndDate: _promoEnabled ? _promoEndDate : null,
        percent: (percentValue != null && percentValue > 0)
            ? percentValue
            : null,
        startDate: _startDate ?? DateTime.now(),
        endDate: _endDate ?? DateTime.now().add(const Duration(days: 1)),
        bannerImage: bannerImageToKeep,
        createdAt: widget.event?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        category: selectedCategory,
        location: selectedLocation,
        devices: selectedDevices,
        bannerBytes: _bannerBytes,
        bannerFileName:
            _bannerFileName ?? (kIsWeb ? 'banner.webp' : 'banner.jpg'),
      );

      if (!mounted) return;

      final result = EventFormResult(
        event: eventToSubmit,
        addOns: _isEditMode ? _addOns : _draftAddOns,
        packages: _isEditMode ? _packages : _draftPackages,
        priceSchedules: _isEditMode ? _schedules : _draftSchedules,
      );

      if (!mounted) return;

      if (widget.onSubmit != null) {
        // ⬅️ Tunggu konfirmasi sukses/gagal dari pemanggil, JANGAN pop otomatis
        final success = await widget.onSubmit!(result);
        if (!mounted) return;
        setState(() {
          _lastSubmitSuccess = success;
          _lastSubmitMessage = success
              ? (_isEditMode
                    ? '✅ Event berhasil diupdate.'
                    : '✅ Event berhasil disimpan.')
              : '❌ Gagal menyimpan event. Coba lagi.';
          // ✅ Kunci form kalau create (bukan edit) berhasil,
          // supaya tidak bisa submit ulang jadi duplikat.
          if (success && !_isEditMode) {
            _createLocked = true;
          }
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_lastSubmitMessage!)));
        // Tetap di form. User keluar manual via tombol Batal/Tutup.
      } else {
        // Fallback lama: kalau tidak ada onSubmit, langsung pop seperti sebelumnya.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pop(result);
        });
      }
    } catch (e, st) {
      debugPrint("❌ SUBMIT ERROR: $e");
      debugPrintStack(stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("❌ Error saat submit: $e")));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // =========================
  // UI
  // =========================
  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final isMobileSmall = device == DeviceSize.mobileSmall;
    final isMobile = device == DeviceSize.mobile || isMobileSmall;
    final isTablet = device == DeviceSize.tablet;

    double dialogWidth;
    if (isMobileSmall) {
      dialogWidth = MediaQuery.of(context).size.width * 0.96;
    } else if (isMobile) {
      dialogWidth = MediaQuery.of(context).size.width * 0.92;
    } else if (isTablet) {
      dialogWidth = 640;
    } else {
      dialogWidth = 760;
    }

    final maxContentHeight = MediaQuery.of(context).size.height * 0.72;

    return Focus(
      autofocus: true,
      onKeyEvent: _onRootKey,
      child: MultiBlocListener(
        listeners: [
          BlocListener<CategoryBloc, EventCategoryState>(
            listener: (context, state) {
              if (state is CategoryInitial) {
                context.read<CategoryBloc>().add(FetchCategories());
              }
              if (!_isEditMode &&
                  _selectedCategoryId == null &&
                  state is CategoryLoaded &&
                  state.categories.isNotEmpty) {
                setState(() => _selectedCategoryId = state.categories.first.id);
              }
            },
          ),
          BlocListener<EventLocationBloc, EventLocationState>(
            listener: (context, state) {
              if (state is LocationInitial) {
                context.read<EventLocationBloc>().add(FetchLocations());
              }
              if (!_isEditMode &&
                  _selectedLocationId == null &&
                  state is LocationLoaded &&
                  state.locations.isNotEmpty) {
                setState(() => _selectedLocationId = state.locations.first.id);
              }
            },
          ),
          BlocListener<DeviceBloc, DeviceState>(
            listener: (context, state) {
              if (state is DeviceInitial) {
                context.read<DeviceBloc>().add(FetchDevices());
              }
            },
          ),
        ],
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(sizes.radius),
          ),
          titlePadding: EdgeInsets.only(
            top: sizes.gapMd,
            left: sizes.gapMd,
            right: sizes.gapMd,
            bottom: 0,
          ),
          title: Center(
            child: Text(
              _isEditMode ? "Edit Event" : "Tambah Event",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: sizes.h3),
            ),
          ),
          content: SizedBox(
            width: dialogWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxContentHeight),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTextField(
                        sizes: sizes,
                        controller: _nameController,
                        focusNode: _fnName,
                        label: "Nama Event",
                        icon: Icons.event_note,
                        textInputAction: TextInputAction.next,
                      ),
                      _buildTextField(
                        sizes: sizes,
                        controller: _descController,
                        focusNode: _fnDesc,
                        label: "Deskripsi",
                        icon: Icons.description,
                        maxLines: isMobile ? 3 : 2,
                        textInputAction: TextInputAction.newline,
                      ),
                      _buildPaymentMethodPicker(sizes),
                      _buildTextField(
                        sizes: sizes,
                        controller: _ticketPriceController,
                        focusNode: _fnTicket,
                        label: "Harga Tiket",
                        icon: Icons.local_activity,
                        isNumber: true,
                        onChanged: (_) => _priceTouched = true,
                        textInputAction: TextInputAction.next,
                      ),
                      _buildTextField(
                        sizes: sizes,
                        controller: _weekendPriceController,
                        focusNode: _fnWeekend,
                        label: "Harga Weekend",
                        icon: Icons.wb_sunny,
                        isNumber: true,
                        onChanged: (_) => _priceTouched = true,
                        textInputAction: TextInputAction.next,
                      ),
                      _buildTextField(
                        sizes: sizes,
                        controller: _companionPriceController,
                        focusNode: _fnCompanion,
                        label: "Harga Tiket Pendamping",
                        icon: Icons.people_outline,
                        isNumber: true,
                        onChanged: (_) => _priceTouched = true,
                        textInputAction: TextInputAction.next,
                      ),
                      _buildTextField(
                        sizes: sizes,
                        controller: _companionWeekendPriceController,
                        focusNode: _fnCompanionWeekend,
                        label: "Harga Weekend Pendamping",
                        icon: Icons.people,
                        isNumber: true,
                        onChanged: (_) => _priceTouched = true,
                        textInputAction: _promoEnabled
                            ? TextInputAction.next
                            : TextInputAction.done,
                      ),

                      Padding(
                        padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
                        child: TextFormField(
                          controller: _percentController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: "Persen (%) — opsional",
                            prefixIcon: Icon(
                              Icons.percent,
                              color: Colors.grey.shade600,
                            ),
                            suffixText: "%",
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 16.0,
                              horizontal: 12.0,
                            ),
                          ),
                          style: TextStyle(fontSize: sizes.body),
                          // ✅ Tidak wajib diisi — validator hanya cek format kalau diisi
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            final val = double.tryParse(v);
                            if (val == null) return 'Harus angka';
                            if (val < 0 || val > 100) return 'Harus 0–100';
                            return null;
                          },
                        ),
                      ),

                      Padding(
                        padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
                        child: SwitchListTile(
                          title: Text(
                            "Gratis Pendamping",
                            style: TextStyle(fontSize: sizes.body),
                          ),
                          value: _freeCompanion,
                          onChanged: (val) =>
                              setState(() => _freeCompanion = val),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: Colors.grey.shade100,
                          dense: isMobileSmall,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                        ),
                      ),

                      // PROMO
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
                        child: SwitchListTile(
                          title: Text(
                            "Aktifkan Promo",
                            style: TextStyle(fontSize: sizes.body),
                          ),
                          subtitle: Text(
                            "Jika aktif, harga promo akan override harga ticket.",
                            style: TextStyle(fontSize: sizes.caption),
                          ),
                          value: _promoEnabled,
                          onChanged: (val) {
                            setState(() {
                              _promoEnabled = val;
                              _priceTouched = true;
                              if (!_promoEnabled) {
                                _promoPriceController.clear();
                                _promoWeekendPriceController.clear();
                                _promoStartDate = null;
                                _promoEndDate = null;
                              }
                            });
                            if (!val) {
                              FocusScope.of(
                                context,
                              ).requestFocus(_fnCompanionWeekend);
                            } else {
                              FocusScope.of(
                                context,
                              ).requestFocus(_fnPromoPrice);
                            }
                          },
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: Colors.orange.shade50,
                          dense: isMobileSmall,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                        ),
                      ),

                      if (_promoEnabled) ...[
                        _buildTextField(
                          sizes: sizes,
                          controller: _promoPriceController,
                          focusNode: _fnPromoPrice,
                          label: "Harga Promo (Rp)",
                          icon: Icons.local_offer,
                          isNumber: true,
                          textInputAction: TextInputAction.next,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, left: 12),
                          child: Text(
                            'Masukkan HARGA JADI promo (bukan potongan).',
                            style: TextStyle(
                              fontSize: sizes.caption - 1,
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        _buildTextField(
                          sizes: sizes,
                          controller: _promoWeekendPriceController,
                          focusNode: _fnPromoWeekend,
                          label: "Harga Promo Weekend (Opsional)",
                          icon: Icons.local_offer_outlined,
                          isNumber: true,
                          requiredField: false,
                          textInputAction: TextInputAction.done,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, left: 12),
                          child: Text(
                            'Masukkan HARGA JADI untuk hari weekend (bukan potongan).',
                            style: TextStyle(
                              fontSize: sizes.caption - 1,
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        _buildDateTimePicker(
                          sizes: sizes,
                          label: "Promo Mulai",
                          date: _promoStartDate,
                          onTap: () => _pickPromoDateTime(isStart: true),
                        ),
                        _buildDateTimePicker(
                          sizes: sizes,
                          label: "Promo Berakhir",
                          date: _promoEndDate,
                          onTap: () => _pickPromoDateTime(isStart: false),
                        ),
                      ],

                      _buildDatePicker(
                        sizes: sizes,
                        label: "Tanggal Mulai",
                        date: _startDate,
                        onTap: () => _pickDate(true),
                      ),
                      _buildDatePicker(
                        sizes: sizes,
                        label: "Tanggal Selesai",
                        date: _endDate,
                        onTap: () => _pickDate(false),
                      ),

                      if (_startDate != null && _endDate != null)
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: _checkingHolidays
                              ? Padding(
                                  key: const ValueKey('loading'),
                                  padding: EdgeInsets.symmetric(
                                    vertical: sizes.gapSm,
                                  ),
                                  child: const Row(
                                    children: [
                                      SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text('Memeriksa hari libur nasional…'),
                                    ],
                                  ),
                                )
                              : Container(
                                  key: ValueKey(
                                    _holidayResult?.isPremium ?? false,
                                  ),
                                  padding: EdgeInsets.all(sizes.cardPadding),
                                  margin: EdgeInsets.symmetric(
                                    vertical: sizes.gapSm,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (_holidayResult?.isPremium ?? false)
                                        ? Colors.orange.shade50
                                        : Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color:
                                          (_holidayResult?.isPremium ?? false)
                                          ? Colors.orange.shade300
                                          : Colors.blue.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            (_holidayResult?.isPremium ?? false)
                                                ? Icons.event_busy
                                                : Icons.info_outline,
                                            color:
                                                (_holidayResult?.isPremium ??
                                                    false)
                                                ? Colors.orange.shade700
                                                : Colors.blue.shade600,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _getPriceInfoText(),
                                              style: TextStyle(
                                                color:
                                                    (_holidayResult
                                                            ?.isPremium ??
                                                        false)
                                                    ? Colors.orange.shade900
                                                    : Colors.blue.shade800,
                                                fontSize: sizes.caption,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      // Detail hari libur (jika ada)
                                      if (_holidayResult != null &&
                                          _holidayResult!
                                              .holidayDays
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: _holidayResult!.holidayDays
                                              .map((h) {
                                                final dateStr = h['date'] ?? '';
                                                final name = h['name'] ?? '';
                                                // format tanggal: parse lalu tampilkan
                                                String label = dateStr;
                                                try {
                                                  final d = DateTime.parse(
                                                    dateStr,
                                                  );
                                                  label = DateFormat(
                                                    'd MMM',
                                                    'id_ID',
                                                  ).format(d);
                                                } catch (_) {}
                                                return Chip(
                                                  avatar: const Icon(
                                                    Icons.celebration,
                                                    size: 14,
                                                    color: Colors.white,
                                                  ),
                                                  label: Text(
                                                    '$label – $name',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  backgroundColor:
                                                      Colors.orange.shade600,
                                                  padding: EdgeInsets.zero,
                                                  materialTapTargetSize:
                                                      MaterialTapTargetSize
                                                          .shrinkWrap,
                                                );
                                              })
                                              .toList(),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                        ),

                      SizedBox(height: sizes.gapSm),
                      _buildCategoryDropdown(sizes),
                      SizedBox(height: sizes.gapMd),
                      _buildLocationDropdown(sizes),
                      SizedBox(height: sizes.gapMd),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Pilih Devices",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: sizes.body,
                          ),
                        ),
                      ),
                      SizedBox(height: sizes.gapSm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: isMobileSmall ? 180 : 220,
                        ),
                        child: SingleChildScrollView(
                          child: _buildDevicesMultiSelect(sizes),
                        ),
                      ),
                      SizedBox(height: sizes.gapMd),

                      _buildAddOnsSection(sizes),
                      SizedBox(height: sizes.gapMd),

                      // ✅ [NEW] Paketan section
                      _buildPackagesSection(sizes),
                      SizedBox(height: sizes.gapMd),

                      // ✅ [NEW] Price Schedules section
                      _buildPriceScheduleSection(sizes),
                      SizedBox(height: sizes.gapMd),

                      // Banner preview
                      if (_bannerBytes != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            _bannerBytes!,
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (_bannerFileName != null) ...[
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'File: $_bannerFileName',
                              style: TextStyle(
                                fontSize: sizes.caption,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ] else if (_existingBannerUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            _existingBannerUrl!,
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              height: 140,
                              color: Colors.grey.shade300,
                              alignment: Alignment.center,
                              child: const Text('Banner lama gagal dimuat'),
                            ),
                          ),
                        ),
                      ],

                      SizedBox(height: sizes.gapSm),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.image),
                        label: Text(
                          _isEditMode ? "Ganti Banner" : "Pilih Banner",
                        ),
                        onPressed: _pickImage,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: Theme.of(context).primaryColor,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: sizes.buttonPadding,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: EdgeInsets.only(
            bottom: sizes.gapMd,
            left: sizes.gapMd,
            right: sizes.gapMd,
            top: 0,
          ),
          actions: [
            Wrap(
              spacing: sizes.gapSm,
              runSpacing: sizes.gapSm,
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                  ),
                  child: const Text("Batal"),
                ),
                ElevatedButton(
                  onPressed: (_submitting || (_createLocked && !_isEditMode))
                      ? null
                      : _submitForm,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: sizes.buttonPadding,
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _createLocked && !_isEditMode
                        ? "Tersimpan ✓"
                        : (_isEditMode ? "Update" : "Simpan"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================
  // PAYMENT METHOD PICKER
  // ============================
  Widget _buildPaymentMethodPicker(AppSizes sizes) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: sizes.gapSm),
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.indigo.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Metode Pembayaran',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: sizes.body),
          ),
          const SizedBox(height: 6),
          Text(
            'Pilih metode pembayaran yang diizinkan untuk event ini.',
            style: TextStyle(
              fontSize: sizes.caption,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _payCash,
            onChanged: (v) {
              setState(() {
                _payCash = v ?? false;
                if (!_payCash && !_payMidtrans && !_payNonTunai) {
                  _payCash = true;
                }
              });
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Cash', style: TextStyle(fontSize: sizes.body)),
            subtitle: Text(
              'Pembayaran tunai/POS.',
              style: TextStyle(fontSize: sizes.caption),
            ),
          ),
          CheckboxListTile(
            value: _payMidtrans,
            onChanged: (v) {
              setState(() {
                _payMidtrans = v ?? false;
                if (!_payCash && !_payMidtrans && !_payNonTunai) {
                  _payMidtrans = true;
                }
              });
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Midtrans', style: TextStyle(fontSize: sizes.body)),
            subtitle: Text(
              'Pembayaran online via Midtrans.',
              style: TextStyle(fontSize: sizes.caption),
            ),
          ),
          CheckboxListTile(
            value: _payNonTunai,
            onChanged: (v) {
              setState(() {
                _payNonTunai = v ?? false;
                if (!_payCash && !_payMidtrans && !_payNonTunai) {
                  _payNonTunai = true;
                }
              });
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Non Tunai', style: TextStyle(fontSize: sizes.body)),
            subtitle: Text(
              'Pembayaran non-tunai (QRIS, transfer, EDC, dll).',
              style: TextStyle(fontSize: sizes.caption),
            ),
          ),
        ],
      ),
    );
  }

  // ============================
  // ✅ [NEW] PACKAGES SECTION
  // ============================
  Widget _buildPackagesSection(AppSizes sizes) {
    final canManageOnline = _isEditMode && (widget.event?.id ?? 0) > 0;
    final list = canManageOnline ? _packages : _draftPackages;

    // Kumpulkan add-ons yang tersedia untuk dipilih dalam paket
    final availableAddOns = canManageOnline ? _addOns : _draftAddOns;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.purple.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Paketan (Khusus CASH)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: sizes.body,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Bundling tiket + add-ons tertentu dengan diskon khusus.',
                      style: TextStyle(
                        fontSize: sizes.caption,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: availableAddOns.isEmpty
                    ? null
                    : () => _openPackageDialog(
                        availableAddOns: availableAddOns,
                        canManageOnline: canManageOnline,
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.purple.shade700,
                  side: BorderSide(color: Colors.purple.shade300),
                ),
              ),
            ],
          ),

          if (availableAddOns.isEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.amber.shade700,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tambahkan Add-Ons terlebih dahulu sebelum membuat paket.',
                      style: TextStyle(
                        fontSize: sizes.caption,
                        color: Colors.amber.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (canManageOnline && _loadingPackages)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (list.isNotEmpty) ...[
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final pkg = list[i];
                return _buildPackageTile(
                  sizes: sizes,
                  pkg: pkg,
                  canManageOnline: canManageOnline,
                  availableAddOns: availableAddOns,
                );
              },
            ),
          ] else if (availableAddOns.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                canManageOnline
                    ? 'Belum ada paketan untuk event ini.'
                    : 'Paketan akan tersimpan setelah event disimpan.',
                style: TextStyle(fontSize: sizes.caption),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPackageTile({
    required AppSizes sizes,
    required EventPackage pkg,
    required bool canManageOnline,
    required List<EventAddOn> availableAddOns,
  }) {
    // Buat map addOnId -> harga efektif saat ini
    final addOnPrices = {
      for (final a in availableAddOns) a.id: a.effectivePrice,
    };

    final normalTotal = pkg.computeAddOnsTotal(addOnPrices);
    final finalPrice = pkg.computeFinalAddOnsPrice(addOnPrices);
    final savings = pkg.computeSavings(addOnPrices);

    final fmt = NumberFormat.decimalPattern('id_ID');

    String pricingLabel;
    if (pkg.pricingMode == PackagePricingMode.manual) {
      pricingLabel =
          'Harga paket: Rp ${fmt.format(pkg.fixedPrice ?? 0)} (manual)';
    } else {
      final pct = pkg.discountPercent ?? 0;
      pricingLabel =
          'Diskon ${pct.toStringAsFixed(pct.truncateToDouble() == pct ? 0 : 1)}% '
          '• Normal: Rp ${fmt.format(normalTotal)} → Rp ${fmt.format(finalPrice)}';
    }

    final itemNames = pkg.items
        .map((it) {
          final qty = it.quantity > 1 ? ' ×${it.quantity}' : '';
          return '${it.addOnName}$qty';
        })
        .join(', ');

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openPackageDialog(
          editing: pkg,
          availableAddOns: availableAddOns,
          canManageOnline: canManageOnline,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (canManageOnline) ...[
                Switch(
                  value: pkg.isActive,
                  onChanged: (v) => _togglePackageActive(pkg, v),
                  activeColor: Colors.purple,
                ),
                const SizedBox(width: 8),
              ] else
                const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pkg.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: sizes.body,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (savings > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.purple.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Hemat Rp ${fmt.format(savings)}',
                              style: TextStyle(
                                fontSize: sizes.caption - 1,
                                color: Colors.purple.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      itemNames.isNotEmpty
                          ? 'Isi: $itemNames'
                          : 'Belum ada add-on',
                      style: TextStyle(
                        fontSize: sizes.caption,
                        color: Colors.grey.shade600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pricingLabel,
                      style: TextStyle(
                        fontSize: sizes.caption,
                        color: Colors.grey.shade700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (pkg.description != null && pkg.description!.isNotEmpty)
                      Text(
                        pkg.description!,
                        style: TextStyle(
                          fontSize: sizes.caption - 1,
                          color: Colors.grey.shade500,
                          fontStyle: FontStyle.italic,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openPackageDialog(
                  editing: pkg,
                  availableAddOns: availableAddOns,
                  canManageOnline: canManageOnline,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.edit),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    _deletePackage(pkg, canManageOnline: canManageOnline),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.delete_outline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================
  // Package CRUD dialogs
  // ============================

  Future<void> _openPackageDialog({
    EventPackage? editing,
    required List<EventAddOn> availableAddOns,
    required bool canManageOnline,
  }) async {
    if (availableAddOns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '❌ Tambahkan Add-On terlebih dahulu untuk membuat paket.',
          ),
        ),
      );
      return;
    }

    final isEditing = editing != null;
    final eventId = widget.event?.id ?? 0;

    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');
    final discountCtrl = TextEditingController(
      text: editing?.discountPercent != null
          ? editing!.discountPercent!.toStringAsFixed(
              editing.discountPercent!.truncateToDouble() ==
                      editing.discountPercent!
                  ? 0
                  : 1,
            )
          : '',
    );
    final fixedPriceCtrl = TextEditingController(
      text: editing?.fixedPrice != null
          ? NumberFormat.decimalPattern('id_ID').format(editing!.fixedPrice)
          : '',
    );

    // Mode harga
    PackagePricingMode pricingMode =
        editing?.pricingMode ?? PackagePricingMode.automatic;

    bool isActive = editing?.isActive ?? true;

    // Items yang dipilih: Map addOnId -> quantity
    // Pre-populate dari editing
    final Map<int, int> selectedItems = {
      if (editing != null)
        for (final item in editing.items) item.addOnId: item.quantity,
    };

    int parseMoney(String s) => _parseCurrency(s);

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        bool saving = false;

        return StatefulBuilder(
          builder: (ctx, setD) {
            final fmt = NumberFormat.decimalPattern('id_ID');

            // Preview harga
            final addOnPrices = {
              for (final a in availableAddOns) a.id: a.effectivePrice,
            };
            int normalTotal = 0;
            for (final entry in selectedItems.entries) {
              final price = addOnPrices[entry.key] ?? 0;
              normalTotal += price * entry.value;
            }

            int previewFinal;
            int previewSavings;
            if (pricingMode == PackagePricingMode.manual) {
              previewFinal = parseMoney(fixedPriceCtrl.text);
              previewSavings = (normalTotal - previewFinal).clamp(
                0,
                normalTotal,
              );
            } else {
              final pct =
                  double.tryParse(discountCtrl.text.replaceAll(',', '.')) ??
                  0.0;
              previewFinal = (normalTotal * (1 - pct / 100)).round();
              previewSavings = normalTotal - previewFinal;
            }

            Future<void> onSave() async {
              if (saving) return;
              setD(() => saving = true);
              try {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('❌ Nama paket wajib diisi')),
                  );
                  return;
                }
                if (selectedItems.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('❌ Pilih minimal 1 add-on untuk paket'),
                    ),
                  );
                  return;
                }

                double? discountPercent;
                int? fixedPrice;
                if (pricingMode == PackagePricingMode.automatic) {
                  discountPercent = double.tryParse(
                    discountCtrl.text.replaceAll(',', '.'),
                  );
                  if (discountPercent == null ||
                      discountPercent <= 0 ||
                      discountPercent >= 100) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('❌ Diskon harus antara 1–99%'),
                      ),
                    );
                    return;
                  }
                } else {
                  fixedPrice = parseMoney(fixedPriceCtrl.text);
                  if (fixedPrice <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('❌ Harga paket wajib > 0')),
                    );
                    return;
                  }
                }

                final items = selectedItems.entries.map((e) {
                  final addOn = availableAddOns.firstWhere(
                    (a) => a.id == e.key,
                  );
                  return EventPackageItem(
                    addOnId: e.key,
                    addOnName: addOn.name,
                    quantity: e.value,
                  );
                }).toList();

                final newPkg = EventPackage(
                  id: editing?.id ?? 0,
                  eventId: canManageOnline ? eventId : (editing?.eventId ?? 0),
                  name: name,
                  description: descCtrl.text.trim().isEmpty
                      ? null
                      : descCtrl.text.trim(),
                  pricingMode: pricingMode,
                  discountPercent: discountPercent,
                  fixedPrice: fixedPrice,
                  isActive: canManageOnline
                      ? isActive
                      : (editing?.isActive ?? true),
                  items: items,
                );

                if (canManageOnline) {
                  if (isEditing) {
                    final updated = await _packageRepo.updatePackage(
                      eventId,
                      newPkg.id,
                      newPkg,
                    );
                    if (!mounted) return;
                    setState(() {
                      final idx = _packages.indexWhere(
                        (x) => x.id == updated.id,
                      );
                      if (idx >= 0) {
                        _packages[idx] = updated;
                      } else {
                        _packages.add(updated);
                      }
                    });
                  } else {
                    final created = await _packageRepo.createPackage(
                      eventId,
                      newPkg,
                    );
                    if (!mounted) return;
                    setState(() => _packages.add(created));
                  }
                } else {
                  setState(() {
                    if (isEditing) {
                      final idx = _draftPackages.indexWhere(
                        (x) => x.id == newPkg.id,
                      );
                      if (idx >= 0) {
                        _draftPackages[idx] = newPkg;
                      } else {
                        _draftPackages.add(newPkg);
                      }
                    } else {
                      _draftPackages.add(newPkg);
                    }
                  });
                }

                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Gagal simpan paket: $e')),
                );
              } finally {
                setD(() => saving = false);
              }
            }

            return AlertDialog(
              title: Text(isEditing ? "Edit Paket" : "Tambah Paket"),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Nama
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama Paket',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // ── Deskripsi (opsional)
                      TextField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Deskripsi (opsional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // ── Pilih Add-Ons
                      const Text(
                        'Pilih Add-Ons untuk Paket ini:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      ...availableAddOns.map((a) {
                        final qty = selectedItems[a.id] ?? 0;
                        final isSelected = qty > 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.purple.shade50
                                : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.purple.shade300
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isSelected,
                                activeColor: Colors.purple,
                                onChanged: (v) {
                                  setD(() {
                                    if (v == true) {
                                      selectedItems[a.id] = 1;
                                    } else {
                                      selectedItems.remove(a.id);
                                    }
                                  });
                                },
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      a.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      'Rp ${fmt.format(a.effectivePrice)}'
                                      '${a.isInPromoPeriod ? ' (promo)' : ''}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Quantity picker (muncul kalau dipilih)
                              if (isSelected) ...[
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 18),
                                  onPressed: () {
                                    setD(() {
                                      final current = selectedItems[a.id] ?? 1;
                                      if (current <= 1) {
                                        selectedItems.remove(a.id);
                                      } else {
                                        selectedItems[a.id] = current - 1;
                                      }
                                    });
                                  },
                                ),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${selectedItems[a.id] ?? 1}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add, size: 18),
                                  onPressed: () {
                                    setD(() {
                                      selectedItems[a.id] =
                                          (selectedItems[a.id] ?? 1) + 1;
                                    });
                                  },
                                ),
                              ] else
                                const SizedBox(width: 12),
                            ],
                          ),
                        );
                      }),

                      const SizedBox(height: 14),
                      const Divider(),
                      const SizedBox(height: 8),

                      // ── Mode Harga
                      const Text(
                        'Mode Harga Paket:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: _pricingModeChip(
                              ctx: ctx,
                              setD: setD,
                              label: 'Diskon %',
                              subtitle: 'Otomatis dari total add-ons',
                              icon: Icons.percent,
                              mode: PackagePricingMode.automatic,
                              currentMode: pricingMode,
                              onTap: () => setD(
                                () =>
                                    pricingMode = PackagePricingMode.automatic,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _pricingModeChip(
                              ctx: ctx,
                              setD: setD,
                              label: 'Harga Manual',
                              subtitle: 'Input harga tetap',
                              icon: Icons.price_change,
                              mode: PackagePricingMode.manual,
                              currentMode: pricingMode,
                              onTap: () => setD(
                                () => pricingMode = PackagePricingMode.manual,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (pricingMode == PackagePricingMode.automatic) ...[
                        TextField(
                          controller: discountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setD(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Diskon (%)',
                            suffixText: '%',
                            border: OutlineInputBorder(),
                            hintText: 'Contoh: 10',
                          ),
                        ),
                      ] else ...[
                        TextField(
                          controller: fixedPriceCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setD(() {}),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            ThousandsSeparatorInputFormatter(),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Harga Paket (Rp)',
                            prefixText: 'Rp ',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // ── Preview harga
                      if (selectedItems.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.purple.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.purple.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.calculate_outlined,
                                    size: 16,
                                    color: Colors.purple.shade600,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Preview Harga Paket',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.purple.shade700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _previewRow(
                                'Total normal add-ons:',
                                'Rp ${fmt.format(normalTotal)}',
                                Colors.grey.shade700,
                              ),
                              _previewRow(
                                'Harga paket:',
                                'Rp ${fmt.format(previewFinal)}',
                                Colors.purple.shade700,
                                bold: true,
                              ),
                              if (previewSavings > 0)
                                _previewRow(
                                  'Hemat:',
                                  'Rp ${fmt.format(previewSavings)}',
                                  Colors.green.shade700,
                                  bold: true,
                                ),
                            ],
                          ),
                        ),

                      // ── isActive (edit mode only)
                      if (canManageOnline) ...[
                        const SizedBox(height: 10),
                        SwitchListTile(
                          value: isActive,
                          onChanged: (v) => setD(() => isActive = v),
                          title: const Text('Aktif'),
                          subtitle: const Text(
                            'Jika nonaktif, paket tidak muncul saat transaksi.',
                          ),
                          contentPadding: EdgeInsets.zero,
                          activeColor: Colors.purple,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text("Batal"),
                ),
                ElevatedButton(
                  onPressed: saving ? null : onSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(saving ? "Menyimpan..." : "Simpan"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _pricingModeChip({
    required BuildContext ctx,
    required StateSetter setD,
    required String label,
    required String subtitle,
    required IconData icon,
    required PackagePricingMode mode,
    required PackagePricingMode currentMode,
    required VoidCallback onTap,
  }) {
    final selected = mode == currentMode;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.purple.shade100 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? Colors.purple.shade400 : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? Colors.purple.shade700 : Colors.grey.shade500,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: selected
                          ? Colors.purple.shade800
                          : Colors.grey.shade700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewRow(
    String label,
    String value,
    Color color, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: color)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: color,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePackage(
    EventPackage pkg, {
    required bool canManageOnline,
  }) async {
    final eventId = widget.event?.id ?? 0;
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus Paket'),
            content: Text('Yakin hapus paket "${pkg.name}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;

    if (!ok) return;

    try {
      if (canManageOnline) {
        await _packageRepo.deletePackage(eventId, pkg.id);
        if (!mounted) return;
        setState(() => _packages.removeWhere((x) => x.id == pkg.id));
      } else {
        setState(() => _draftPackages.remove(pkg));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal hapus paket: $e')));
    }
  }

  Future<void> _togglePackageActive(EventPackage pkg, bool v) async {
    final eventId = widget.event?.id ?? 0;
    if (!_isEditMode || eventId <= 0) return;
    try {
      final updated = pkg.copyWith(isActive: v);
      final res = await _packageRepo.updatePackage(
        eventId,
        updated.id,
        updated,
      );
      if (!mounted) return;
      setState(() {
        final idx = _packages.indexWhere((x) => x.id == res.id);
        if (idx >= 0) _packages[idx] = res;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Gagal update status paket: $e')),
      );
    }
  }

  // ============================
  // ✅ [NEW] PRICE SCHEDULES
  // ============================
  Widget _buildPriceScheduleSection(AppSizes sizes) {
    final canManageOnline = _isEditMode && (widget.event?.id ?? 0) > 0;
    final list = canManageOnline ? _schedules : _draftSchedules;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jadwal Harga Spesial',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: sizes.body,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Override harga tiket & pendamping untuk tanggal tertentu '
                      '(misal: libur nasional, acara khusus).',
                      style: TextStyle(
                        fontSize: sizes.caption,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    _openScheduleDialog(canManageOnline: canManageOnline),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange.shade700,
                  side: BorderSide(color: Colors.orange.shade300),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (canManageOnline && _loadingSchedules)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (list.isNotEmpty)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final s = list[i];
                return _buildScheduleTile(
                  sizes: sizes,
                  schedule: s,
                  canManageOnline: canManageOnline,
                );
              },
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                canManageOnline
                    ? 'Belum ada jadwal harga spesial untuk event ini.'
                    : 'Jadwal harga akan tersimpan setelah event disimpan.',
                style: TextStyle(fontSize: sizes.caption),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScheduleTile({
    required AppSizes sizes,
    required EventPriceSchedule schedule,
    required bool canManageOnline,
  }) {
    final fmt = NumberFormat.decimalPattern('id_ID');
    final dateRange =
        '${DateFormat('d MMM', 'id_ID').format(schedule.startDate)}'
        ' – ${DateFormat('d MMM yyyy', 'id_ID').format(schedule.endDate)}';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openScheduleDialog(
          editing: schedule,
          canManageOnline: canManageOnline,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (canManageOnline) ...[
                Switch(
                  value: schedule.isActive,
                  onChanged: (v) => _toggleScheduleActive(schedule, v),
                  activeColor: Colors.orange,
                ),
                const SizedBox(width: 8),
              ] else
                const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            schedule.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: sizes.body,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _scheduleChip(label: dateRange, color: Colors.orange),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _scheduleChip(
                          label:
                              'Weekend: Rp ${fmt.format(schedule.weekendPrice)}',
                          color: Colors.orange,
                        ),
                        const SizedBox(width: 6),
                        _scheduleChip(
                          label:
                              'Pend. Weekend: Rp ${fmt.format(schedule.companionWeekendPrice)}',
                          color: Colors.teal,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openScheduleDialog(
                  editing: schedule,
                  canManageOnline: canManageOnline,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.edit),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    _deleteSchedule(schedule, canManageOnline: canManageOnline),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.delete_outline),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scheduleChip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: color.withOpacity(0.85),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Future<void> _openScheduleDialog({
    EventPriceSchedule? editing,
    required bool canManageOnline,
  }) async {
    final isEditing = editing != null;
    final eventId = widget.event?.id ?? 0;

    // ✅ Hanya controller untuk nama & harga, tanggal pakai DateTime state
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final weekendPriceCtrl = TextEditingController(
      text: editing?.weekendPrice != null
          ? NumberFormat.decimalPattern('id_ID').format(editing!.weekendPrice)
          : '',
    );
    final companionWeekendPriceCtrl = TextEditingController(
      text: editing?.companionWeekendPrice != null
          ? NumberFormat.decimalPattern(
              'id_ID',
            ).format(editing!.companionWeekendPrice)
          : '',
    );

    // ✅ Tanggal pakai DateTime langsung
    DateTime? startDate = editing?.startDate;
    DateTime? endDate = editing?.endDate;
    bool isActive = editing?.isActive ?? true;

    int parseMoney(String s) => _parseCurrency(s);

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setD) {
            Future<void> onSave() async {
              if (saving) return;
              setD(() => saving = true);
              try {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('❌ Nama jadwal wajib diisi')),
                  );
                  return;
                }

                // ✅ Validasi dari DateTime, bukan dari string
                if (startDate == null || endDate == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('❌ Tanggal mulai & berakhir wajib dipilih'),
                    ),
                  );
                  return;
                }
                if (endDate!.isBefore(startDate!)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        '❌ Tanggal berakhir tidak boleh sebelum mulai',
                      ),
                    ),
                  );
                  return;
                }

                final weekendPrice = parseMoney(weekendPriceCtrl.text);
                final companionWeekendPrice = parseMoney(
                  companionWeekendPriceCtrl.text,
                );

                if (weekendPrice <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('❌ Harga weekend wajib > 0')),
                  );
                  return;
                }

                final newSchedule = EventPriceSchedule(
                  id: editing?.id ?? 0,
                  name: name,
                  startDate: startDate!,
                  endDate: endDate!,
                  // ✅ ticket = weekend (semua hari dianggap premium)
                  ticketPrice: weekendPrice,
                  weekendPrice: weekendPrice,
                  companionTicketPrice: companionWeekendPrice,
                  companionWeekendPrice: companionWeekendPrice,
                  isActive: canManageOnline ? isActive : true,
                );

                if (canManageOnline) {
                  if (isEditing) {
                    final updated = await _scheduleRepo.update(
                      eventId,
                      newSchedule.id,
                      newSchedule,
                    );
                    if (!mounted) return;
                    setState(() {
                      final idx = _schedules.indexWhere(
                        (x) => x.id == updated.id,
                      );
                      if (idx >= 0)
                        _schedules[idx] = updated;
                      else
                        _schedules.add(updated);
                    });
                  } else {
                    final created = await _scheduleRepo.create(
                      eventId,
                      newSchedule,
                    );
                    if (!mounted) return;
                    setState(() => _schedules.add(created));
                  }
                } else {
                  setState(() {
                    if (isEditing) {
                      final idx = _draftSchedules.indexWhere(
                        (x) => x.id == newSchedule.id,
                      );
                      if (idx >= 0)
                        _draftSchedules[idx] = newSchedule;
                      else
                        _draftSchedules.add(newSchedule);
                    } else {
                      _draftSchedules.add(newSchedule);
                    }
                  });
                }

                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Gagal simpan jadwal harga: $e')),
                );
              } finally {
                setD(() => saving = false);
              }
            }

            // ✅ Helper format tanggal untuk tombol
            String fmtDate(DateTime? d) => d != null
                ? DateFormat('d MMM yyyy', 'id_ID').format(d)
                : 'Pilih tanggal';

            return AlertDialog(
              title: Text(
                isEditing ? "Edit Jadwal Harga" : "Tambah Jadwal Harga",
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _scheduleTextField(
                        controller: nameCtrl,
                        label: 'Nama Jadwal',
                        icon: Icons.label,
                      ),
                      const SizedBox(height: 12),

                      // ✅ Date picker buttons (bukan text field)
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: startDate ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  setD(() {
                                    startDate = picked;
                                    if (endDate != null &&
                                        endDate!.isBefore(picked)) {
                                      endDate = picked;
                                    }
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: startDate != null
                                        ? Colors.orange.shade400
                                        : Colors.grey.shade400,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  color: startDate != null
                                      ? Colors.orange.shade50
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today,
                                      size: 16,
                                      color: Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        fmtDate(startDate),
                                        style: TextStyle(
                                          color: startDate != null
                                              ? Colors.black87
                                              : Colors.grey.shade500,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('–', style: TextStyle(fontSize: 18)),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate:
                                      endDate ?? startDate ?? DateTime.now(),
                                  firstDate: startDate ?? DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  setD(() => endDate = picked);
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: endDate != null
                                        ? Colors.orange.shade400
                                        : Colors.grey.shade400,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  color: endDate != null
                                      ? Colors.orange.shade50
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.event_available,
                                      size: 16,
                                      color: Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        fmtDate(endDate),
                                        style: TextStyle(
                                          color: endDate != null
                                              ? Colors.black87
                                              : Colors.grey.shade500,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      const SizedBox(height: 10),
                      _scheduleTextField(
                        controller: weekendPriceCtrl,
                        label: 'Harga Weekend (Rp)',
                        icon: Icons.wb_sunny,
                        isNumber: true,
                      ),
                      const SizedBox(height: 10),
                      _scheduleTextField(
                        controller: companionWeekendPriceCtrl,
                        label: 'Harga Pendamping Weekend (Rp)',
                        icon: Icons.people,
                        isNumber: true,
                      ),
                      const SizedBox(height: 10),
                      if (canManageOnline)
                        SwitchListTile(
                          value: isActive,
                          onChanged: (v) => setD(() => isActive = v),
                          title: const Text('Aktif'),
                          subtitle: const Text(
                            'Jika nonaktif, jadwal tidak diterapkan saat transaksi.',
                          ),
                          contentPadding: EdgeInsets.zero,
                          activeColor: Colors.orange,
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text("Batal"),
                ),
                ElevatedButton(
                  onPressed: saving ? null : onSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(saving ? "Menyimpan..." : "Simpan"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _scheduleTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
    String? hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      inputFormatters: isNumber
          ? [
              FilteringTextInputFormatter.digitsOnly,
              ThousandsSeparatorInputFormatter(),
            ]
          : [],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.grey.shade600),
        prefixText: isNumber ? "Rp " : null,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Future<void> _deleteSchedule(
    EventPriceSchedule schedule, {
    required bool canManageOnline,
  }) async {
    final eventId = widget.event?.id ?? 0;
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus Jadwal Harga'),
            content: Text('Yakin hapus "${schedule.name}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      if (canManageOnline) {
        await _scheduleRepo.delete(eventId, schedule.id);
        if (!mounted) return;
        setState(() => _schedules.removeWhere((x) => x.id == schedule.id));
      } else {
        setState(() => _draftSchedules.remove(schedule));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal hapus jadwal harga: $e')));
    }
  }

  Future<void> _toggleScheduleActive(
    EventPriceSchedule schedule,
    bool v,
  ) async {
    final eventId = widget.event?.id ?? 0;
    if (!_isEditMode || eventId <= 0) return;
    try {
      final updated = schedule.copyWith(isActive: v);
      final res = await _scheduleRepo.update(eventId, updated.id, updated);
      if (!mounted) return;
      setState(() {
        final idx = _schedules.indexWhere((x) => x.id == res.id);
        if (idx >= 0) _schedules[idx] = res;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Gagal update status jadwal harga: $e')),
      );
    }
  }

  // ============================
  // HELPERS
  // ============================
  Widget _buildTextField({
    required AppSizes sizes,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    FocusNode? focusNode,
    bool isNumber = false,
    int maxLines = 1,
    int? minLines,
    ValueChanged<String>? onChanged,
    bool requiredField = true,
    TextInputAction? textInputAction,
  }) {
    final isMultiline = !isNumber && maxLines > 1;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        maxLines: maxLines,
        minLines: minLines,
        keyboardType: isNumber
            ? TextInputType.number
            : (isMultiline ? TextInputType.multiline : TextInputType.text),
        textInputAction: textInputAction,
        inputFormatters: isNumber
            ? [
                FilteringTextInputFormatter.digitsOnly,
                ThousandsSeparatorInputFormatter(),
              ]
            : [],
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.grey.shade600),
          prefixText: isNumber ? "Rp " : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16.0,
            horizontal: 12.0,
          ),
        ),
        style: TextStyle(fontSize: sizes.body),
        validator: (v) {
          if (!requiredField) return null;
          return (v == null || v.trim().isEmpty)
              ? 'Field ini wajib diisi'
              : null;
        },
      ),
    );
  }

  Widget _buildDatePicker({
    required AppSizes sizes,
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today, color: Colors.grey.shade600),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  date != null
                      ? DateFormat('d MMM yyyy', 'id_ID').format(date)
                      : label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: sizes.body),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateTimePicker({
    required AppSizes sizes,
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule, color: Colors.grey.shade600),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  date != null
                      ? DateFormat('d MMM yyyy HH:mm', 'id_ID').format(date)
                      : label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: sizes.body),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown(AppSizes sizes) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: BlocBuilder<CategoryBloc, EventCategoryState>(
        builder: (context, state) {
          if (state is CategoryLoaded) {
            if (state.categories.isEmpty) {
              return const Text("Tidak ada kategori tersedia.");
            }
            return DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _selectedCategoryId,
              decoration: InputDecoration(
                labelText: "Kategori",
                prefixIcon: const Icon(Icons.category),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              items: state.categories
                  .map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selectedCategoryId = val),
              validator: (v) => v == null ? 'Kategori harus dipilih' : null,
            );
          }
          if (state is CategoryError) return Text("Error: ${state.error}");
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }

  Widget _buildLocationDropdown(AppSizes sizes) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: BlocBuilder<EventLocationBloc, EventLocationState>(
        builder: (context, state) {
          if (state is LocationLoaded) {
            if (state.locations.isEmpty) {
              return const Text("Tidak ada lokasi tersedia.");
            }
            return DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _selectedLocationId,
              decoration: InputDecoration(
                labelText: "Lokasi",
                prefixIcon: const Icon(Icons.location_on),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              items: state.locations
                  .map(
                    (l) => DropdownMenuItem(value: l.id, child: Text(l.name)),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selectedLocationId = val),
              validator: (v) => v == null ? 'Lokasi harus dipilih' : null,
            );
          }
          if (state is LocationError) return Text("Error: ${state.error}");
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }

  Widget _buildDevicesMultiSelect(AppSizes sizes) {
    return BlocBuilder<DeviceBloc, DeviceState>(
      builder: (context, state) {
        if (state is DeviceLoaded) {
          if (state.devices.isEmpty) return const Text("Tidak ada device.");
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: state.devices.map((device) {
              final checked = _selectedDeviceIds.contains(device.id);
              return CheckboxListTile(
                title: Text(
                  device.name,
                  style: TextStyle(fontSize: sizes.body),
                ),
                value: checked,
                onChanged: (bool? value) {
                  setState(() {
                    if (value == true) {
                      if (!_selectedDeviceIds.contains(device.id)) {
                        _selectedDeviceIds.add(device.id);
                      }
                    } else {
                      _selectedDeviceIds.remove(device.id);
                    }
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              );
            }).toList(),
          );
        }
        if (state is DeviceError) return Text("Error: ${state.error}");
        return const Text("Memuat devices...");
      },
    );
  }

  // ============================================================
  // Add-Ons Section (tidak berubah)
  // ============================================================
  Widget _buildAddOnsSection(AppSizes sizes) {
    final canManageOnline = _isEditMode && (widget.event?.id ?? 0) > 0;
    final list = canManageOnline ? _addOns : _draftAddOns;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Add-Ons (Khusus CASH)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: sizes.body,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openAddOnDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Contoh: pita, aksesoris, makanan. Tidak akan muncul di Midtrans.',
            style: TextStyle(
              fontSize: sizes.caption,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 12),
          if (canManageOnline && _loadingAddOns)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                canManageOnline
                    ? 'Belum ada add-ons untuk event ini.'
                    : 'Add-ons akan tersimpan setelah event disimpan.',
                style: TextStyle(fontSize: sizes.caption),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final a = list[i];
                final price = NumberFormat.decimalPattern(
                  'id_ID',
                ).format(a.price);
                final isInPromo = a.isInPromoPeriod;
                final effectivePrice = a.effectivePrice;
                final priceDisplay = isInPromo && effectivePrice < a.price
                    ? NumberFormat.decimalPattern(
                        'id_ID',
                      ).format(effectivePrice)
                    : price;
                final period =
                    (a.promoStartDate != null && a.promoEndDate != null)
                    ? ' • ${DateFormat('d MMM HH:mm', 'id_ID').format(a.promoStartDate!)}'
                          ' - ${DateFormat('d MMM HH:mm', 'id_ID').format(a.promoEndDate!)}'
                    : '';
                final subtitleText = isInPromo && effectivePrice < a.price
                    ? 'Rp $priceDisplay (promo aktif)$period'
                    : 'Rp $price';

                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openAddOnDialog(editing: a),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          if (canManageOnline) ...[
                            Switch(
                              value: a.isActive,
                              onChanged: (v) => _toggleAddOnActive(a, v),
                            ),
                            const SizedBox(width: 8),
                          ] else
                            const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: sizes.body,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitleText,
                                  style: TextStyle(
                                    fontSize: sizes.caption,
                                    color: Colors.grey.shade700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                // ✅ Badge untuk status QR/Invoice
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: a.printQr
                                        ? Colors.green.shade100
                                        : Colors.orange.shade100,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: a.printQr
                                          ? Colors.green.shade300
                                          : Colors.orange.shade300,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        a.printQr
                                            ? Icons.qr_code
                                            : Icons.receipt,
                                        size: 14,
                                        color: a.printQr
                                            ? Colors.green.shade700
                                            : Colors.orange.shade700,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        a.printQr ? 'Cetak QR' : 'Invoice Only',
                                        style: TextStyle(
                                          fontSize: sizes.caption - 1,
                                          color: a.printQr
                                              ? Colors.green.shade800
                                              : Colors.orange.shade800,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _openAddOnDialog(editing: a),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.edit),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _deleteAddOn(a),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.delete_outline),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ===== Add-on dialogs + CRUD (tidak berubah) =====
  Future<void> _openAddOnDialog({EventAddOn? editing}) async {
    final isEditing = editing != null;
    final eventId = widget.event?.id ?? 0;
    final canManageOnline = _isEditMode && eventId > 0;

    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: editing?.price != null
          ? NumberFormat.decimalPattern('id_ID').format(editing!.price)
          : '',
    );

    bool isActive = editing?.isActive ?? true;
    bool promoEnabled =
        (editing?.promoPrice != null && (editing?.promoPrice ?? 0) > 0) ||
        (editing?.promoStartDate != null && editing?.promoEndDate != null);

    bool printQr = editing?.printQr ?? true; // ✅ Default true

    final promoPriceCtrl = TextEditingController(
      text: (editing?.promoPrice != null && (editing?.promoPrice ?? 0) > 0)
          ? NumberFormat.decimalPattern('id_ID').format(editing!.promoPrice)
          : '',
    );

    DateTime? promoStart = editing?.promoStartDate;
    DateTime? promoEnd = editing?.promoEndDate;

    int parseMoney(String s) => _parseCurrency(s);

    Future<void> pickPromoDateTime({
      required bool isStart,
      required void Function(DateTime? v) setV,
    }) async {
      final current = isStart ? promoStart : promoEnd;
      final picked = await _pickDateTimeDialog(context, current);
      if (picked == null) return;
      setV(picked);
    }

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setD) {
            String fmtDt(DateTime? dt) {
              if (dt == null) return '-';
              return DateFormat('d MMM yyyy HH:mm', 'id_ID').format(dt);
            }

            Future<void> onSave() async {
              if (saving) return;
              setD(() => saving = true);
              try {
                final name = nameCtrl.text.trim();
                final price = parseMoney(priceCtrl.text);
                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('❌ Nama add-on wajib diisi')),
                  );
                  return;
                }
                if (price < 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('❌ Harga add-on tidak boleh negatif'),
                    ),
                  );
                  return;
                }
                int? promoPrice;
                if (promoEnabled) {
                  promoPrice = parseMoney(promoPriceCtrl.text);
                  if (promoPrice <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('❌ Harga promo wajib > 0')),
                    );
                    return;
                  }
                  if (promoStart == null || promoEnd == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('❌ Periode promo wajib diisi'),
                      ),
                    );
                    return;
                  }
                  if (promoEnd!.isBefore(promoStart!)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          '❌ Promo berakhir tidak boleh sebelum mulai',
                        ),
                      ),
                    );
                    return;
                  }
                } else {
                  promoPrice = null;
                  promoStart = null;
                  promoEnd = null;
                }

                final newAddOn = EventAddOn(
                  id: editing?.id ?? 0,
                  eventId: canManageOnline ? eventId : (editing?.eventId ?? 0),
                  name: name,
                  price: price,
                  isActive: canManageOnline
                      ? isActive
                      : (editing?.isActive ?? true),
                  promoPrice: promoPrice,
                  promoStartDate: promoStart,
                  promoEndDate: promoEnd,
                  printQr: printQr, // ✅ Include printQr
                );

                if (canManageOnline) {
                  if (isEditing) {
                    final updated = await _addOnRepo.updateAddOn(
                      eventId,
                      newAddOn.id,
                      newAddOn,
                    );
                    if (!mounted) return;
                    setState(() {
                      final idx = _addOns.indexWhere((x) => x.id == updated.id);
                      if (idx >= 0) {
                        _addOns[idx] = updated;
                      } else {
                        _addOns.add(updated);
                      }
                    });
                  } else {
                    final created = await _addOnRepo.createAddOn(
                      eventId,
                      newAddOn,
                    );
                    if (!mounted) return;
                    setState(() => _addOns.add(created));
                  }
                } else {
                  setState(() {
                    if (isEditing) {
                      final idx = _draftAddOns.indexWhere(
                        (x) => x.id == newAddOn.id,
                      );
                      if (idx >= 0) {
                        _draftAddOns[idx] = newAddOn;
                      } else {
                        final idx2 = _draftAddOns.indexWhere(
                          (x) =>
                              x.name == (editing.name) &&
                              x.price == (editing.price),
                        );
                        if (idx2 >= 0) {
                          _draftAddOns[idx2] = newAddOn;
                        } else {
                          _draftAddOns.add(newAddOn);
                        }
                      }
                    } else {
                      _draftAddOns.add(newAddOn);
                    }
                  });
                }

                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Gagal simpan add-on: $e')),
                );
              } finally {
                setD(() => saving = false);
              }
            }

            return AlertDialog(
              title: Text(isEditing ? "Edit Add-On" : "Tambah Add-On"),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama Add-On',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          ThousandsSeparatorInputFormatter(),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Harga',
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (canManageOnline)
                        SwitchListTile(
                          value: isActive,
                          onChanged: (v) => setD(() => isActive = v),
                          title: const Text('Aktif'),
                          subtitle: const Text(
                            'Jika nonaktif, tidak muncul saat transaksi.',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),

                      // ✅ Radio button untuk Print QR
                      Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Cetak QR Code',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: RadioListTile<bool>(
                                    value: true,
                                    groupValue: printQr,
                                    onChanged: (v) {
                                      if (v != null) setD(() => printQr = v);
                                    },
                                    title: const Text('Aktif'),
                                    subtitle: const Text(
                                      'Cetak QR code untuk add-on ini',
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: RadioListTile<bool>(
                                    value: false,
                                    groupValue: printQr,
                                    onChanged: (v) {
                                      if (v != null) setD(() => printQr = v);
                                    },
                                    title: const Text('Non-Aktif'),
                                    subtitle: const Text(
                                      'Hanya masuk invoice, tidak dicetak QR',
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      SwitchListTile(
                        value: promoEnabled,
                        onChanged: (v) {
                          setD(() {
                            promoEnabled = v;
                            if (!promoEnabled) {
                              promoPriceCtrl.clear();
                              promoStart = null;
                              promoEnd = null;
                            } else {
                              promoStart ??= DateTime.now();
                              promoEnd ??= DateTime.now().add(
                                const Duration(hours: 1),
                              );
                            }
                          });
                        },
                        title: const Text('Aktifkan Promo'),
                        subtitle: const Text(
                          'Jika aktif, harga add-on akan mengikuti harga promo (override).',
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                      if (promoEnabled) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: promoPriceCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            ThousandsSeparatorInputFormatter(),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Harga Promo (Rp)',
                            prefixText: 'Rp ',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, left: 12),
                          child: Text(
                            'Masukkan HARGA JADI promo (bukan potongan)',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => pickPromoDateTime(
                                  isStart: true,
                                  setV: (v) => setD(() => promoStart = v),
                                ),
                                icon: const Icon(Icons.schedule),
                                label: Text('Mulai: ${fmtDt(promoStart)}'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => pickPromoDateTime(
                                  isStart: false,
                                  setV: (v) => setD(() => promoEnd = v),
                                ),
                                icon: const Icon(Icons.schedule),
                                label: Text('Berakhir: ${fmtDt(promoEnd)}'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text("Batal"),
                ),
                ElevatedButton(
                  onPressed: saving ? null : onSave,
                  child: Text(saving ? "Menyimpan..." : "Simpan"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteAddOn(EventAddOn a) async {
    final eventId = widget.event?.id ?? 0;
    final canManageOnline = _isEditMode && eventId > 0;
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus Add-On'),
            content: Text('Yakin hapus "${a.name}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      if (canManageOnline) {
        await _addOnRepo.deleteAddOn(eventId, a.id);
        if (!mounted) return;
        setState(() => _addOns.removeWhere((x) => x.id == a.id));
      } else {
        setState(() => _draftAddOns.remove(a));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal hapus add-on: $e')));
    }
  }

  EventAddOn _cloneAddOn(
    EventAddOn base, {
    bool? isActive,
    String? name,
    int? price,
    int? promoPrice,
    DateTime? promoStartDate,
    DateTime? promoEndDate,
    bool? printQr,
  }) {
    return EventAddOn(
      id: base.id,
      eventId: base.eventId,
      name: name ?? base.name,
      price: price ?? base.price,
      isActive: isActive ?? base.isActive,
      promoPrice: promoPrice ?? base.promoPrice,
      promoStartDate: promoStartDate ?? base.promoStartDate,
      promoEndDate: promoEndDate ?? base.promoEndDate,
      printQr: printQr ?? base.printQr,
    );
  }

  Future<void> _toggleAddOnActive(EventAddOn a, bool v) async {
    final eventId = widget.event?.id ?? 0;
    if (!_isEditMode || eventId <= 0) return;

    // Optimistic update
    setState(() {
      final idx = _addOns.indexWhere((x) => x.id == a.id);
      if (idx >= 0) _addOns[idx] = _cloneAddOn(_addOns[idx], isActive: v);
    });

    try {
      final api = context.read<ApiClient>();
      final response = await api.put(
        '/events/$eventId/add-ons/${a.id}',
        body: {'is_active': v}, // ← kirim langsung snake_case
      );

      debugPrint('Toggle response: $response');

      if (!mounted) return;
      // Reload dari server buat pastikan sync
      final list = await _addOnRepo.listAddOns(eventId);
      setState(() => _addOns = list);
    } catch (e) {
      // Rollback
      setState(() {
        final idx = _addOns.indexWhere((x) => x.id == a.id);
        if (idx >= 0) _addOns[idx] = _cloneAddOn(_addOns[idx], isActive: !v);
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('❌ Gagal: $e')));
    }
  }
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue.copyWith(text: '');
    final sanitized = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final number = int.tryParse(sanitized) ?? 0;
    final formatter = NumberFormat.decimalPattern('id_ID');
    final newText = formatter.format(number);
    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }
}
