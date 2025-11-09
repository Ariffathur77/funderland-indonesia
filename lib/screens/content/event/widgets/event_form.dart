import 'dart:io';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:funderland_indonesia/bloc/device/device_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:funderland_indonesia/bloc/event_location/event_location_bloc.dart';
import 'package:funderland_indonesia/models/device.dart' as model;
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/models/event_location.dart';
import 'package:funderland_indonesia/models/event_management.dart';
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
      text: event?.ticketPrice.toString() ?? '',
    );
    _weekendPriceController = TextEditingController(
      text: event?.weekendPrice.toString() ?? '',
    );
    _companionPriceController = TextEditingController(
      text: event?.companionTicketPrice.toString() ?? '',
    );
    _companionWeekendPriceController = TextEditingController(
      text: event?.companionWeekendPrice.toString() ?? '',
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
    if (_bannerImageFile != null) {
      if (kIsWeb) {
        // On web, we can't check file existence directly
      } else {
        // On mobile, check file existence
        final exists = await _bannerImageFile!.exists();
        if (exists) {}
      }
    } else {}

    final eventToSubmit = EventManagement(
      id: widget.event?.id ?? 0,
      name: _nameController.text,
      description: _descController.text,
      ticketPrice:
          int.tryParse(_ticketPriceController.text.replaceAll('.', '')) ?? 0,
      weekendPrice:
          int.tryParse(_weekendPriceController.text.replaceAll('.', '')) ?? 0,
      companionTicketPrice:
          int.tryParse(_companionPriceController.text.replaceAll('.', '')) ?? 0,
      companionWeekendPrice:
          int.tryParse(
            _companionWeekendPriceController.text.replaceAll('.', ''),
          ) ??
          0,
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

    // ignore: use_build_context_synchronously
    Navigator.of(context).pop(eventToSubmit);
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);

      if (pickedFile != null) {
        if (kIsWeb) {
          // For web, we can't use File() directly
          setState(() {
            _bannerImageFile = File(pickedFile.path); // This will be a blob URL
          });
        } else {
          // For mobile, check file exists
          final file = File(pickedFile.path);
          final exists = await file.exists();
          if (exists) {
            await file.length();
            setState(() {
              _bannerImageFile = file;
            });
          } else {
            // ignore: use_build_context_synchronously
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('File gambar tidak ditemukan')),
            );
          }
        }
      } else {}
    } catch (e) {
      ScaffoldMessenger.of(
        // ignore: use_build_context_synchronously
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
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });

      // Auto-adjust prices based on selected dates
      _updatePricesBasedOnDates();
    }
  }

  void _updatePricesBasedOnDates() {
    if (_startDate != null && _endDate != null) {
      // Check if event spans weekend days (Saturday or Sunday)
      bool hasWeekendDays = false;
      DateTime current = _startDate!;
      while (current.isBefore(_endDate!.add(const Duration(days: 1)))) {
        // Saturday = 6, Sunday = 7 in Dart DateTime.weekday
        if (current.weekday == 6 || current.weekday == 7) {
          hasWeekendDays = true;
          break;
        }
        current = current.add(const Duration(days: 1));
      }

      // If event includes weekend days, set weekend prices as default
      if (hasWeekendDays && !_isEditMode) {
        _ticketPriceController.text = '500000'; // Weekend price
        _weekendPriceController.text = '500000'; // Same for weekend field
        _companionPriceController.text = '250000'; // Weekend companion
        _companionWeekendPriceController.text =
            '250000'; // Same for weekend companion
      } else if (!_isEditMode) {
        // Default to weekday prices
        _ticketPriceController.text = '300000'; // Weekday price
        _weekendPriceController.text = '500000'; // Weekend price
        _companionPriceController.text = '150000'; // Weekday companion
        _companionWeekendPriceController.text = '250000'; // Weekend companion
      }
    }
  }

  String _getPriceInfoText() {
    if (_startDate == null || _endDate == null) return '';

    // Check if event spans weekend days
    bool hasWeekendDays = false;
    DateTime current = _startDate!;
    while (current.isBefore(_endDate!.add(const Duration(days: 1)))) {
      if (current.weekday == 6 || current.weekday == 7) {
        // Saturday = 6, Sunday = 7
        hasWeekendDays = true;
        break;
      }
      current = current.add(const Duration(days: 1));
    }

    if (hasWeekendDays) {
      return 'Event ini mencakup hari weekend (Sabtu/Minggu). Harga otomatis disesuaikan ke tarif weekend.';
    } else {
      return 'Event ini hanya di hari kerja (Senin-Jumat). Harga menggunakan tarif weekday.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<CategoryBloc, EventCategoryState>(
          listener: (context, state) {
            if (!_isEditMode &&
                _selectedCategoryId == null &&
                state is CategoryLoaded &&
                state.categories.isNotEmpty) {
              setState(() {
                _selectedCategoryId = state.categories.first.id;
              });
            }
          },
        ),
        BlocListener<EventLocationBloc, EventLocationState>(
          listener: (context, state) {
            if (!_isEditMode &&
                _selectedLocationId == null &&
                state is LocationLoaded &&
                state.locations.isNotEmpty) {
              setState(() {
                _selectedLocationId = state.locations.first.id;
              });
            }
          },
        ),
      ],
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Center(
          child: Text(
            _isEditMode ? "Edit Event" : "Tambah Event",
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTextField(
                    controller: _nameController,
                    label: "Nama Event",
                    icon: Icons.event_note,
                  ),
                  _buildTextField(
                    controller: _descController,
                    label: "Deskripsi",
                    icon: Icons.description,
                  ),
                  _buildTextField(
                    controller: _ticketPriceController,
                    label: "Harga Tiket",
                    icon: Icons.local_activity,
                    isNumber: true,
                  ),
                  _buildTextField(
                    controller: _weekendPriceController,
                    label: "Harga Weekend",
                    icon: Icons.wb_sunny,
                    isNumber: true,
                  ),
                  _buildTextField(
                    controller: _companionPriceController,
                    label: "Harga Tiket Pendamping",
                    icon: Icons.people_outline,
                    isNumber: true,
                  ),
                  _buildTextField(
                    controller: _companionWeekendPriceController,
                    label: "Harga Weekend Pendamping",
                    icon: Icons.people,
                    isNumber: true,
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: SwitchListTile(
                      title: const Text("Gratis Pendamping"),
                      value: _freeCompanion,
                      onChanged: (val) => setState(() => _freeCompanion = val),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: Colors.grey.shade100,
                    ),
                  ),

                  _buildDatePicker(
                    "Tanggal Mulai",
                    _startDate,
                    () => _pickDate(true),
                  ),
                  _buildDatePicker(
                    "Tanggal Selesai",
                    _endDate,
                    () => _pickDate(false),
                  ),
                  if (_startDate != null && _endDate != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Icon(
                              Icons.info_outline,
                              color: Colors.blue.shade600,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _getPriceInfoText(),
                              style: TextStyle(
                                color: Colors.blue.shade800,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),

                  _buildCategoryDropdown(),
                  const SizedBox(height: 16),
                  _buildLocationDropdown(),
                  const SizedBox(height: 16),

                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Pilih Devices",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  _buildDevicesMultiSelect(),

                  const SizedBox(height: 10),
                  if (_bannerImageFile != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: kIsWeb
                          ? Image.network(
                              _bannerImageFile!.path,
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            )
                          : Image.file(
                              _bannerImageFile!,
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                    ),

                  OutlinedButton.icon(
                    icon: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: const Icon(Icons.image),
                    ),
                    label: const Text("Pilih Banner"),
                    onPressed: _pickImage,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Theme.of(context).primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actionsPadding: const EdgeInsets.only(
          bottom: 16.0,
          left: 16.0,
          right: 16.0,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700),
            child: const Text("Batal"),
          ),
          ElevatedButton(
            onPressed: _submitForm,
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
              backgroundColor: Theme.of(context).primaryColor,
              foregroundColor: Colors.white,
            ),
            child: Text(_isEditMode ? "Update" : "Simpan"),
          ),
        ],
      ),
    );
  }

  // HELPER BARU untuk membuat TextFormField lebih rapi
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        inputFormatters: isNumber
            ? [
                FilteringTextInputFormatter
                    .digitsOnly, // Hanya izinkan input digit
                ThousandsSeparatorInputFormatter(), // Terapkan format ribuan kita
              ]
            : [],
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Icon(icon),
          ),
          prefixText: isNumber ? "Rp " : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16.0,
            horizontal: 12.0,
          ),
        ),
        validator: (v) => v!.isEmpty ? 'Field ini wajib diisi' : null,
      ),
    );
  }

  Widget _buildDatePicker(String label, DateTime? date, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Row(
            children: [
              Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: Icon(Icons.calendar_today, color: Colors.grey.shade600),
              ),
              const SizedBox(width: 12),
              Text(
                date != null
                    ? DateFormat('d MMM yyyy', 'id_ID').format(date)
                    : label,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: BlocBuilder<CategoryBloc, EventCategoryState>(
        builder: (context, state) {
          if (state is CategoryLoaded) {
            if (state.categories.isEmpty) {
              return const Text("Tidak ada kategori tersedia.");
            }
            return DropdownButtonFormField<int>(
              initialValue: _selectedCategoryId,
              decoration: InputDecoration(
                labelText: "Kategori",
                prefixIcon: Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: const Icon(Icons.category),
                ),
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

  Widget _buildLocationDropdown() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: BlocBuilder<EventLocationBloc, EventLocationState>(
        builder: (context, state) {
          if (state is LocationLoaded) {
            if (state.locations.isEmpty) {
              return const Text("Tidak ada lokasi tersedia.");
            }
            return DropdownButtonFormField<int>(
              initialValue: _selectedLocationId,
              decoration: InputDecoration(
                labelText: "Lokasi",
                prefixIcon: Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: const Icon(Icons.location_on),
                ),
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

  Widget _buildDevicesMultiSelect() {
    return BlocBuilder<DeviceBloc, DeviceState>(
      builder: (context, state) {
        if (state is DeviceLoaded) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: state.devices.map((device) {
              return CheckboxListTile(
                title: Text(device.name),
                value: _selectedDeviceIds.contains(device.id),
                onChanged: (bool? value) {
                  setState(() {
                    if (value == true) {
                      _selectedDeviceIds.add(device.id);
                    } else {
                      _selectedDeviceIds.remove(device.id);
                    }
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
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

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Jika teks baru kosong, jangan lakukan apa-apa
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // 1. Hapus semua karakter non-digit
    final String sanitizedText = newValue.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    // 2. Ubah string digit menjadi angka
    final int number = int.tryParse(sanitizedText) ?? 0;

    // 3. Format angka tersebut dengan pemisah ribuan sesuai lokal Indonesia
    final formatter = NumberFormat.decimalPattern('id_ID');
    final String newFormattedText = formatter.format(number);

    // 4. Kembalikan teks yang sudah diformat dengan posisi kursor di akhir
    return TextEditingValue(
      text: newFormattedText,
      selection: TextSelection.collapsed(offset: newFormattedText.length),
    );
  }
}
