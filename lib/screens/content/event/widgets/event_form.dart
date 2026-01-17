import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/device.dart' as model;
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class EventForm extends StatefulWidget {
  final EventManagement? event;
  const EventForm({super.key, this.event});

  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _ticketPriceController;
  late TextEditingController _weekendPriceController;
  late TextEditingController _companionPriceController;
  late TextEditingController _companionWeekendPriceController;

  bool _freeCompanion = false;
  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedCategoryId;
  int? _selectedLocationId;
  List<int> _selectedDeviceIds = [];
  File? _bannerImageFile;

  bool get _isEditMode => widget.event != null;

  @override
  void initState() {
    super.initState();
    final event = widget.event;

    _nameController = TextEditingController(text: event?.name ?? '');
    _descController = TextEditingController(text: event?.description ?? '');
    _ticketPriceController = TextEditingController(
      text: (event?.ticketPrice ?? '').toString(),
    );
    _weekendPriceController = TextEditingController(
      text: (event?.weekendPrice ?? '').toString(),
    );
    _companionPriceController = TextEditingController(
      text: (event?.companionTicketPrice ?? '').toString(),
    );
    _companionWeekendPriceController = TextEditingController(
      text: (event?.companionWeekendPrice ?? '').toString(),
    );

    _freeCompanion = event?.freeCompanion ?? false;
    _startDate = event?.startDate;
    _endDate = event?.endDate;
    _selectedCategoryId = event?.category.id;
    _selectedLocationId = event?.location.id;
    _selectedDeviceIds = event?.devices.map((d) => d.id).toList() ?? [];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _ticketPriceController.dispose();
    _weekendPriceController.dispose();
    _companionPriceController.dispose();
    _companionWeekendPriceController.dispose();
    super.dispose();
  }

  int _parseCurrency(String input) {
    // support "500.000", "500,000", "500 000"
    final cleaned = input.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(cleaned) ?? 0;
  }

  void _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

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
      startDate: _startDate ?? DateTime.now(),
      endDate: _endDate ?? DateTime.now().add(const Duration(days: 1)),
      bannerImage: _bannerImageFile?.path,
      createdAt: widget.event?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
      category: selectedCategory,
      location: selectedLocation,
      devices: selectedDevices,
    );

    if (!mounted) return;
    Navigator.of(context).pop(eventToSubmit);
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);

      if (pickedFile == null) return;

      if (kIsWeb) {
        // di web, path berisi blob url -> preview pakai Image.network
        setState(() {
          _bannerImageFile = File(pickedFile.path);
        });
        return;
      }

      final file = File(pickedFile.path);
      final exists = await file.exists();
      if (!exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File gambar tidak ditemukan')),
        );
        return;
      }

      // touch file (biar aman)
      await file.length();

      setState(() {
        _bannerImageFile = file;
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
        // auto: kalau endDate null / endDate sebelum startDate, geser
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

  void _updatePricesBasedOnDates() {
    if (_startDate == null || _endDate == null) return;

    bool hasWeekendDays = false;
    DateTime current = _startDate!;
    while (current.isBefore(_endDate!.add(const Duration(days: 1)))) {
      if (current.weekday == 6 || current.weekday == 7) {
        hasWeekendDays = true;
        break;
      }
      current = current.add(const Duration(days: 1));
    }

    if (_isEditMode) return;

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
      if (current.weekday == 6 || current.weekday == 7) {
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

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    final device = ResponsiveHelper.deviceSize(context);

    final isMobileSmall = device == DeviceSize.mobileSmall;
    final isMobile = device == DeviceSize.mobile || isMobileSmall;
    final isTablet = device == DeviceSize.tablet;

    // ✅ dialog width adaptif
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

    // ✅ batas tinggi konten agar tidak overflow + tetap bisa scroll
    final maxContentHeight = MediaQuery.of(context).size.height * 0.72;

    return MultiBlocListener(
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

        // ✅ biar AlertDialog tidak overflow: content dibatasi + scroll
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
                      label: "Nama Event",
                      icon: Icons.event_note,
                    ),
                    _buildTextField(
                      sizes: sizes,
                      controller: _descController,
                      label: "Deskripsi",
                      icon: Icons.description,
                      maxLines: isMobile ? 3 : 2,
                    ),
                    _buildTextField(
                      sizes: sizes,
                      controller: _ticketPriceController,
                      label: "Harga Tiket",
                      icon: Icons.local_activity,
                      isNumber: true,
                    ),
                    _buildTextField(
                      sizes: sizes,
                      controller: _weekendPriceController,
                      label: "Harga Weekend",
                      icon: Icons.wb_sunny,
                      isNumber: true,
                    ),
                    _buildTextField(
                      sizes: sizes,
                      controller: _companionPriceController,
                      label: "Harga Tiket Pendamping",
                      icon: Icons.people_outline,
                      isNumber: true,
                    ),
                    _buildTextField(
                      sizes: sizes,
                      controller: _companionWeekendPriceController,
                      label: "Harga Weekend Pendamping",
                      icon: Icons.people,
                      isNumber: true,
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

                    // ✅ devices list dibatasi tinggi supaya dialog tetap enak
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: isMobileSmall ? 180 : 220,
                      ),
                      child: SingleChildScrollView(
                        child: _buildDevicesMultiSelect(sizes),
                      ),
                    ),

                    SizedBox(height: sizes.gapMd),
                    if (_bannerImageFile != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: kIsWeb
                            ? Image.network(
                                _bannerImageFile!.path,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              )
                            : Image.file(
                                _bannerImageFile!,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                      ),
                    SizedBox(height: sizes.gapSm),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.image),
                      label: const Text("Pilih Banner"),
                      onPressed: _pickImage,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Theme.of(context).primaryColor),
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

        // ✅ actions anti overflow (Wrap)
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
                onPressed: _submitForm,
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
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================
  Widget _buildTextField({
    required AppSizes sizes,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.gapSm),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        inputFormatters: isNumber
            ? [
                FilteringTextInputFormatter.digitsOnly,
                ThousandsSeparatorInputFormatter(),
              ]
            : [],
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
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Field ini wajib diisi' : null,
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
          if (state.devices.isEmpty) {
            return const Text("Tidak ada device.");
          }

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
}

// ============================================================
// INPUT FORMATTER: 1000 separator id_ID
// ============================================================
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
