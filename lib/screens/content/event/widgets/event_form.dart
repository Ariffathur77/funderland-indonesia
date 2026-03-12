// lib/screens/content/event/widgets/event_form.dart
// FULL CODE — EventForm + EventFormResult + ThousandsSeparatorInputFormatter
// ✅ FIX ENTER (Flutter Web/Desktop):
// - Enter: pindah fokus ke field berikutnya, kalau field terakhir => submit
// - Ctrl+Enter: submit (dari mana pun, termasuk multiline)
// - Deskripsi (multiline): Enter = newline (TIDAK next/submit)

import 'dart:typed_data';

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
import 'package:funderland_indonesia/repositories/event_addon_repository.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

/// Result object returned by EventForm after submission
class EventFormResult {
  final EventManagement event;
  final List<EventAddOn> addOns;

  EventFormResult({required this.event, required this.addOns});
}

class EventForm extends StatefulWidget {
  final EventManagement? event;
  const EventForm({super.key, this.event});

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

  // =========================
  // Focus nodes (ENTER fix)
  // =========================
  final FocusNode _fnName = FocusNode(debugLabel: 'fnName');
  final FocusNode _fnDesc = FocusNode(debugLabel: 'fnDesc'); // multiline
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

  // ✅ pembayaran
  bool _payCash = true;
  bool _payMidtrans = true;

  // ✅ banner
  Uint8List? _bannerBytes;
  String? _bannerFileName;
  String? _existingBannerUrl;

  // ✅ Add-Ons
  late final EventAddOnRepository _addOnRepo;
  bool _loadingAddOns = false;
  bool _submitting = false;
  List<EventAddOn> _addOns = [];
  List<EventAddOn> _draftAddOns = [];

  bool get _isEditMode => widget.event != null;
  bool _priceTouched = false;

  // ✅ order fokus untuk Enter-next (Web/Desktop)
  List<FocusNode> get _focusOrder {
    // NOTE: desc tetap ada di order biar Enter dari Nama bisa ke Desc
    // tapi Enter saat desc fokus = newline (di-handle di _onRootKey)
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

    // ✅ init payment methods dari event (fallback true,true kalau field belum ada)
    try {
      // ignore: unused_local_variable
      final _ = event;
      _payCash = (event as dynamic?)?.cashEnabled ?? true;
      _payMidtrans = (event as dynamic?)?.midtransEnabled ?? true;
    } catch (_) {
      _payCash = true;
      _payMidtrans = true;
    }
    if (!_payCash && !_payMidtrans) {
      _payCash = true;
      _payMidtrans = true;
    }

    _existingBannerUrl = _normalizeBannerUrl(event?.bannerImage);

    final api = context.read<ApiClient>();
    _addOnRepo = EventAddOnRepository(api);

    if (_isEditMode && (event?.id ?? 0) > 0) {
      _loadAddOns();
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
  // ✅ ENTER handling (ROOT) — FIXED
  // =========================
  bool _isEnterKey(KeyEvent e) {
    return e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter;
  }

  void _focusNextFrom(FocusNode current) {
    final order = _focusOrder;
    final idx = order.indexOf(current);
    if (idx < 0) return;

    // kalau current = last field => submit
    if (current == _lastSubmitFocus || idx == order.length - 1) {
      _submitForm();
      return;
    }

    final next = order[idx + 1];

    // request next focus
    FocusScope.of(context).requestFocus(next);
  }

  KeyEventResult _onRootKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!_isEnterKey(event)) return KeyEventResult.ignored;

    final focused = FocusManager.instance.primaryFocus;

    // Ctrl+Enter => submit dari mana pun (termasuk multiline)
    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    if (isCtrl) {
      _submitForm();
      return KeyEventResult.handled;
    }

    // Kalau lagi di multiline desc: Enter = newline (biarin TextField handle)
    if (focused == _fnDesc) {
      return KeyEventResult.ignored;
    }

    // Enter normal:
    // - kalau focus ada di salah satu field kita => next / submit
    if (focused is FocusNode) {
      // kalau fokus di salah satu node dalam order, kita handle
      if (_focusOrder.contains(focused)) {
        _focusNextFrom(focused);
        return KeyEventResult.handled;
      }
    }

    // selain itu (dropdown, checkbox, dsb) biarin default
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

    if (u.startsWith('/uploads/')) {
      u = 'https://itmsmartsafety.biz.id$u';
    }
    return u;
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();
      final name = (pickedFile.name.trim().isNotEmpty)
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
    });

    _updatePricesBasedOnDates();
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

  void _updatePricesBasedOnDates() {
    if (_startDate == null || _endDate == null) return;
    if (_isEditMode) return;
    if (_priceTouched) return;

    bool hasWeekendDays = false;
    DateTime current = _startDate!;
    while (current.isBefore(_endDate!.add(const Duration(days: 1)))) {
      if (current.weekday == DateTime.saturday ||
          current.weekday == DateTime.sunday) {
        hasWeekendDays = true;
        break;
      }
      current = current.add(const Duration(days: 1));
    }

    if (hasWeekendDays) {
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

    bool hasWeekendDays = false;
    DateTime current = _startDate!;
    while (current.isBefore(_endDate!.add(const Duration(days: 1)))) {
      if (current.weekday == DateTime.saturday ||
          current.weekday == DateTime.sunday) {
        hasWeekendDays = true;
        break;
      }
      current = current.add(const Duration(days: 1));
    }

    if (hasWeekendDays) {
      return 'Event ini mencakup hari weekend (Sabtu/Minggu). Harga otomatis disesuaikan ke tarif weekend.';
    }
    return 'Event ini hanya di hari kerja (Senin-Jumat). Harga menggunakan tarif weekday.';
  }

  // =========================
  // Submit
  // =========================
  void _submitForm() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    try {
      final ok = _formKey.currentState?.validate() ?? false;
      if (!ok) return;

      if (!_payCash && !_payMidtrans) {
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

        // ✅ payment methods
        cashEnabled: _payCash,
        midtransEnabled: _payMidtrans,

        promoEnabled: _promoEnabled,
        promoPrice: (_promoEnabled && promoPriceValue > 0)
            ? promoPriceValue
            : null,
        promoWeekendPrice: (_promoEnabled && promoWeekendValue > 0)
            ? promoWeekendValue
            : null,
        promoStartDate: _promoEnabled ? _promoStartDate : null,
        promoEndDate: _promoEnabled ? _promoEndDate : null,

        startDate: _startDate ?? DateTime.now(),
        endDate: _endDate ?? DateTime.now().add(const Duration(days: 1)),
        bannerImage: bannerImageToKeep,
        createdAt: widget.event?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        category: selectedCategory,
        location: selectedLocation,
        devices: selectedDevices,

        // ✅ upload
        bannerBytes: _bannerBytes,
        bannerFileName:
            _bannerFileName ?? (kIsWeb ? 'banner.webp' : 'banner.jpg'),
      );

      if (!mounted) return;

      final result = EventFormResult(
        event: eventToSubmit,
        addOns: _isEditMode ? _addOns : _draftAddOns,
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pop(result);
      });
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

    // ✅ IMPORTANT: Root Focus harus ada, supaya key event bubble & Enter fix jalan di Web/Desktop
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
                        // multiline: Enter = newline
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

                      // ✅ PROMO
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

                            // kalau promo dimatikan, geser fokus ke companionWeekend biar Enter submit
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
                        Container(
                          padding: EdgeInsets.all(sizes.cardPadding),
                          margin: EdgeInsets.symmetric(vertical: sizes.gapSm),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Colors.blue.shade600,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _getPriceInfoText(),
                                  style: TextStyle(
                                    color: Colors.blue.shade800,
                                    fontSize: sizes.caption,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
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
                  onPressed: _submitting ? null : _submitForm,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: sizes.buttonPadding,
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(_isEditMode ? "Update" : "Simpan"),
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
                if (!_payCash && !_payMidtrans) _payMidtrans = true;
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
                if (!_payCash && !_payMidtrans) _payCash = true;
              });
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Midtrans', style: TextStyle(fontSize: sizes.body)),
            subtitle: Text(
              'Pembayaran non-tunai via Midtrans.',
              style: TextStyle(fontSize: sizes.caption),
            ),
          ),
        ],
      ),
    );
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
            if (state.locations.isEmpty)
              return const Text("Tidak ada lokasi tersedia.");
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
  // ✅ Add-Ons Section (CASH only)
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

  // ===== Add-on dialogs + CRUD =====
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
                if (price <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('❌ Harga add-on wajib > 0')),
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
                              x.name == (editing?.name ?? '') &&
                              x.price == (editing?.price ?? 0),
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
    );
  }

  Future<void> _toggleAddOnActive(EventAddOn a, bool v) async {
    final eventId = widget.event?.id ?? 0;
    final canManageOnline = _isEditMode && eventId > 0;
    if (!canManageOnline) return;

    try {
      final updated = _cloneAddOn(
        a,
        isActive: v,
        promoPrice: a.promoPrice,
        promoStartDate: a.promoStartDate,
        promoEndDate: a.promoEndDate,
      );

      final res = await _addOnRepo.updateAddOn(eventId, updated.id, updated);

      if (!mounted) return;
      setState(() {
        final idx = _addOns.indexWhere((x) => x.id == res.id);
        if (idx >= 0) _addOns[idx] = res;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Gagal update status add-on: $e')),
      );
    }
  }
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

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
