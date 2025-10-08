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

// Enum untuk tipe tanggal
enum ReportDateType { daily, range }

class LaporanPerKasirContent extends StatefulWidget {
  const LaporanPerKasirContent({super.key});

  @override
  State<LaporanPerKasirContent> createState() => _LaporanPerKasirContentState();
}

class _LaporanPerKasirContentState extends State<LaporanPerKasirContent> {
  final _formKey = GlobalKey<FormState>(); // Kunci untuk validasi form

  // State variables
  String? _selectedKasir; // Wajib diisi
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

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

  void _generateReport() {
    // Validasi form sebelum download
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_salesData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data penjualan untuk di-generate'),
        ),
      );
      return;
    }

    // Filter data based on selected cashier and date criteria
    List<SalesEvent> filteredData = _salesData;

    // Filter by cashier
    if (_selectedKasir != null && _selectedKasir != 'SEMUA KASIR') {
      filteredData = filteredData.where((event) {
        return event.cashierName == _selectedKasir;
      }).toList();
    }

    // Filter by date range
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      // For daily report, include all transactions on the selected date
      final startOfDay = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      final endOfDay = startOfDay.add(const Duration(days: 1));

      filteredData = filteredData.where((event) {
        return event.bookingDate.isAfter(
              startOfDay.subtract(const Duration(seconds: 1)),
            ) &&
            event.bookingDate.isBefore(endOfDay);
      }).toList();
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      // For range report, include all transactions within the date range
      filteredData = filteredData.where((event) {
        return event.bookingDate.isAfter(
              _selectedDateRange!.start.subtract(const Duration(days: 1)),
            ) &&
            event.bookingDate.isBefore(
              _selectedDateRange!.end.add(const Duration(days: 1)),
            );
      }).toList();
    }

    if (filteredData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data yang sesuai dengan filter'),
        ),
      );
      return;
    }

    // Calculate summary statistics for the selected cashier
    final totalTransactions = filteredData.length;
    final totalRevenue = filteredData.fold<double>(
      0,
      (sum, event) => sum + event.totalAmount,
    );
    final totalTickets = filteredData.fold<int>(
      0,
      (sum, event) => sum + event.ticketQuantity + event.companionQuantity,
    );

    // Group by date for cashier performance tracking
    final dateSummary = <String, Map<String, dynamic>>{};
    for (final event in filteredData) {
      final dateKey = DateFormat('yyyy-MM-dd').format(event.bookingDate);
      if (!dateSummary.containsKey(dateKey)) {
        dateSummary[dateKey] = {
          'transactions': 0,
          'revenue': 0.0,
          'tickets': 0,
          'date': event.bookingDate,
        };
      }
      dateSummary[dateKey]!['transactions'] += 1;
      dateSummary[dateKey]!['revenue'] += event.totalAmount;
      dateSummary[dateKey]!['tickets'] +=
          event.ticketQuantity + event.companionQuantity;
    }

    // Generate report based on format
    if (_selectedFormat == 'PDF') {
      _generatePDFReport(
        filteredData,
        dateSummary,
        totalTransactions,
        totalRevenue,
        totalTickets,
        _selectedKasir!,
      );
    } else {
      _generateExcelReport(
        filteredData,
        dateSummary,
        totalTransactions,
        totalRevenue,
        totalTickets,
        _selectedKasir!,
      );
    }
  }

  void _generatePDFReport(
    List<SalesEvent> data,
    Map<String, Map<String, dynamic>> dateSummary,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    String cashierName,
  ) {
    // TODO: Implement PDF generation using pdf package
    print('Generating PDF cashier report for: $cashierName');
    print('Total Transactions: $totalTransactions');
    print('Total Revenue: Rp ${totalRevenue.toStringAsFixed(0)}');
    print('Total Tickets: $totalTickets');
    print('Date Summary: $dateSummary');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF report akan segera diimplementasi')),
    );
  }

  void _generateExcelReport(
    List<SalesEvent> data,
    Map<String, Map<String, dynamic>> dateSummary,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    String cashierName,
  ) {
    // TODO: Implement Excel generation using excel package
    print('Generating Excel cashier report for: $cashierName');
    print('Total Transactions: $totalTransactions');
    print('Total Revenue: Rp ${totalRevenue.toStringAsFixed(0)}');
    print('Total Tickets: $totalTickets');
    print('Date Summary: $dateSummary');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Excel report akan segera diimplementasi')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryLoaded) {
          print(
            'LaporanPerKasir: Loaded ${state.salesEvents.length} sales events',
          );
          setState(() {
            _salesData = state.salesEvents;
          });
        } else if (state is SalesHistoryError) {
          print(
            'LaporanPerKasir: Error loading sales history: ${state.message}',
          );
        }
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 800;

              Widget content = SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Laporan Penjualan Per Kasir',
                        style: GoogleFonts.poppins(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Form Fields
                      _buildFormFields(),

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

  // Gabungkan semua field ke dalam satu fungsi agar rapi
  Widget _buildFormFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pilih Kasir (Wajib)
        Text(
          'Pilih Kasir *',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedKasir,
          hint: const Text('Pilih seorang kasir'),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Kasir tidak boleh kosong';
            }
            return null;
          },
          onChanged: (value) => setState(() => _selectedKasir = value),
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
        const SizedBox(height: 24),

        // Format Laporan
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

        // Pemilihan Tipe Tanggal
        Text(
          'Tipe Laporan Tanggal',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ReportDateType>(
          segments: const [
            ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
            ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
          ],
          selected: {_reportDateType},
          onSelectionChanged: (newSelection) =>
              setState(() => _reportDateType = newSelection.first),
        ),
        const SizedBox(height: 16),

        // Date Picker yang sesuai
        if (_reportDateType == ReportDateType.daily)
          _buildDatePicker('Pilih Tanggal')
        else
          _buildDatePicker('Pilih Range Tanggal'),
      ],
    );
  }

  Widget _buildDatePicker(String label) {
    String placeholderText = 'Belum dipilih';
    if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
      // Ensure consistent Jakarta timezone display
      final jakartaTime = _selectedDate!.toLocal();
      placeholderText = DateFormat('d MMMM yyyy', 'id_ID').format(jakartaTime);
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      // Ensure consistent Jakarta timezone display
      final startJakarta = _selectedDateRange!.start.toLocal();
      final endJakarta = _selectedDateRange!.end.toLocal();
      final start = DateFormat('d MMM', 'id_ID').format(startJakarta);
      final end = DateFormat('d MMM yyyy', 'id_ID').format(endJakarta);
      placeholderText = '$start - $end';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            if (_reportDateType == ReportDateType.daily) {
              final date = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (date != null) setState(() => _selectedDate = date);
            } else {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (range != null) setState(() => _selectedDateRange = range);
            }
          },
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
                Expanded(child: Text(placeholderText)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
