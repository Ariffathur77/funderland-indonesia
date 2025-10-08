// lib/screens/content/laporan/laporan_per_shift_content.dart

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/models/sales_event.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';
import 'package:funderland_indonesia/repositories/event_location_repository.dart';

class LaporanPerShiftContent extends StatefulWidget {
  const LaporanPerShiftContent({super.key});

  @override
  State<LaporanPerShiftContent> createState() => _LaporanPerShiftContentState();
}

class _LaporanPerShiftContentState extends State<LaporanPerShiftContent> {
  // State variables untuk menyimpan nilai dari form
  bool _includeKasir = false;
  bool _includeLokasi = false;
  String? _selectedKasir;
  String? _selectedLokasi;
  String _selectedFormat = 'PDF';
  DateTime? _startDate;
  DateTime? _endDate;

  // Real data from API
  List<SalesEvent> _salesData = [];
  List<dynamic> _users = [];
  List<dynamic> _locations = [];
  bool _isLoadingData = false;

  // Helper untuk format tanggal & waktu
  String formatDateTime(DateTime? dt) {
    if (dt == null) return 'Belum dipilih';
    // Ensure consistent Jakarta timezone display
    final jakartaTime = dt.toLocal();
    return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(jakartaTime);
  }

  @override
  void initState() {
    super.initState();
    _loadUsersAndLocations();
  }

  Future<void> _loadUsersAndLocations() async {
    setState(() {
      _isLoadingData = true;
    });

    try {
      // Load users
      final userRepository = context.read<UserRepository>();
      final users = await userRepository.getUsers();
      _users = users;

      // Load locations
      final locationRepository = context.read<EventLocationRepository>();
      final locations = await locationRepository.getEventLocations();
      _locations = locations;
    } catch (e) {
      print('Error loading users and locations: $e');
      // Keep empty lists on error
    } finally {
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryLoaded) {
          print(
            'LaporanPerShift: Loaded ${state.salesEvents.length} sales events',
          );
          setState(() {
            _salesData = state.salesEvents;
          });
        } else if (state is SalesHistoryError) {
          print(
            'LaporanPerShift: Error loading sales history: ${state.message}',
          );
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 900;

              Widget content = SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Penjualan Per Shift',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Filter Atas (Kasir & Lokasi)
                    isDesktop
                        ? _buildDesktopOptionalFilters()
                        : _buildMobileOptionalFilters(),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 24),

                    // Filter Bawah (Format & Waktu Shift)
                    _buildFormatAndShiftTimeFilters(isDesktop),

                    const SizedBox(height: 32),

                    // Tombol Aksi Utama
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.download_for_offline_outlined),
                        label: const Text('Download Laporan'),
                        onPressed: _generateReport,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          textStyle: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );

              if (isDesktop) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: content,
                    ),
                  ),
                );
              }

              return content;
            },
          );
        },
      ),
    );
  }

  void _generateReport() {
    if (_salesData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data penjualan untuk di-generate'),
        ),
      );
      return;
    }

    // Filter data based on selected criteria
    List<SalesEvent> filteredData = _salesData;

    // Filter by cashier if selected
    if (_includeKasir && _selectedKasir != null) {
      filteredData = filteredData
          .where((event) => event.cashierName == _selectedKasir)
          .toList();
    }

    // Filter by location if selected
    if (_includeLokasi && _selectedLokasi != null) {
      filteredData = filteredData
          .where((event) => event.event.location?.name == _selectedLokasi)
          .toList();
    }

    // Filter by date and time range if selected (include both date and time for shift reports)
    if (_startDate != null) {
      print('LaporanPerShift: Filtering from start time: $_startDate');
      filteredData = filteredData
          .where(
            (event) =>
                event.bookingDate.isAtSameMomentAs(_startDate!) ||
                event.bookingDate.isAfter(_startDate!),
          )
          .toList();
      print(
        'LaporanPerShift: After start time filter: ${filteredData.length} transactions',
      );
    }

    if (_endDate != null) {
      print('LaporanPerShift: Filtering to end time: $_endDate');
      filteredData = filteredData
          .where(
            (event) =>
                event.bookingDate.isAtSameMomentAs(_endDate!) ||
                event.bookingDate.isBefore(_endDate!),
          )
          .toList();
      print(
        'LaporanPerShift: After end time filter: ${filteredData.length} transactions',
      );
    }

    if (filteredData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data yang sesuai dengan filter'),
        ),
      );
      return;
    }

    // Calculate summary statistics
    final totalTransactions = filteredData.length;
    final totalRevenue = filteredData.fold<double>(
      0,
      (sum, event) => sum + event.totalAmount,
    );
    final totalTickets = filteredData.fold<int>(
      0,
      (sum, event) => sum + event.ticketQuantity + event.companionQuantity,
    );

    // Generate report based on format
    if (_selectedFormat == 'PDF') {
      _generatePDFReport(
        filteredData,
        totalTransactions,
        totalRevenue,
        totalTickets,
      );
    } else {
      _generateExcelReport(
        filteredData,
        totalTransactions,
        totalRevenue,
        totalTickets,
      );
    }
  }

  void _generatePDFReport(
    List<SalesEvent> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
  ) {
    // TODO: Implement PDF generation using pdf package
    print('Generating PDF report...');
    print('Total Transactions: $totalTransactions');
    print('Total Revenue: Rp ${totalRevenue.toStringAsFixed(0)}');
    print('Total Tickets: $totalTickets');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF report akan segera diimplementasi')),
    );
  }

  void _generateExcelReport(
    List<SalesEvent> data,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
  ) {
    // TODO: Implement Excel generation using excel package
    print('Generating Excel report...');
    print('Total Transactions: $totalTransactions');
    print('Total Revenue: Rp ${totalRevenue.toStringAsFixed(0)}');
    print('Total Tickets: $totalTickets');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Excel report akan segera diimplementasi')),
    );
  }

  // Layout 2 kolom untuk filter opsional di desktop
  Widget _buildDesktopOptionalFilters() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildKasirFilter()),
        const SizedBox(width: 24),
        Expanded(child: _buildLokasiFilter()),
      ],
    );
  }

  // Layout 1 kolom untuk filter opsional di mobile
  Widget _buildMobileOptionalFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildKasirFilter(),
        const SizedBox(height: 24),
        _buildLokasiFilter(),
      ],
    );
  }

  // Widget filter Kasir (sama seperti sebelumnya)
  Widget _buildKasirFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Kasir'),
          value: _includeKasir,
          onChanged: (value) {
            setState(() {
              _includeKasir = value ?? false;
              if (!_includeKasir) _selectedKasir = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        DropdownButtonFormField<String>(
          value: _selectedKasir,
          hint: const Text('Pilih Kasir (Opsional)'),
          onChanged: _includeKasir
              ? (value) => setState(() => _selectedKasir = value)
              : null,
          items: _users.isNotEmpty
              ? _users
                    .map(
                      (user) => DropdownMenuItem<String>(
                        value: user.name as String,
                        child: Text(user.name as String),
                      ),
                    )
                    .toList()
              : [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Loading...'),
                  ),
                ],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget filter Lokasi (sama seperti sebelumnya)
  Widget _buildLokasiFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          title: const Text('Include Lokasi'),
          value: _includeLokasi,
          onChanged: (value) {
            setState(() {
              _includeLokasi = value ?? false;
              if (!_includeLokasi) _selectedLokasi = null;
            });
          },
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        DropdownButtonFormField<String>(
          value: _selectedLokasi,
          hint: const Text('Pilih Lokasi (Opsional)'),
          onChanged: _includeLokasi
              ? (value) => setState(() => _selectedLokasi = value)
              : null,
          items: _locations.isNotEmpty
              ? _locations
                    .map(
                      (location) => DropdownMenuItem<String>(
                        value: location.name as String,
                        child: Text(location.name as String),
                      ),
                    )
                    .toList()
              : [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Loading...'),
                  ),
                ],
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget untuk filter Format dan Waktu Shift
  Widget _buildFormatAndShiftTimeFilters(bool isDesktop) {
    // Di desktop, waktu mulai dan selesai akan berdampingan
    final shiftTimeFilters = isDesktop
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Mulai Shift',
                  isStart: true,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: _buildDateTimePicker(
                  label: 'Waktu Selesai Shift',
                  isStart: false,
                ),
              ),
            ],
          )
        : Column(
            // Di mobile, akan tersusun ke bawah
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDateTimePicker(label: 'Waktu Mulai Shift', isStart: true),
              const SizedBox(height: 24),
              _buildDateTimePicker(
                label: 'Waktu Selesai Shift',
                isStart: false,
              ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          items: ['PDF', 'Excel (XLS)']
              .map(
                (format) =>
                    DropdownMenuItem(value: format, child: Text(format)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),
        shiftTimeFilters,
      ],
    );
  }

  // Widget helper untuk input tanggal & waktu
  Widget _buildDateTimePicker({required String label, required bool isStart}) {
    Future<void> pickDateTime() async {
      final date = await showDatePicker(
        context: context,
        initialDate: (isStart ? _startDate : _endDate) ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (date == null) return;

      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(
          (isStart ? _startDate : _endDate) ?? DateTime.now(),
        ),
      );
      if (time == null) return;

      final newDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      setState(() {
        if (isStart) {
          _startDate = newDateTime;
        } else {
          _endDate = newDateTime;
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: pickDateTime,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    formatDateTime(isStart ? _startDate : _endDate),
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
