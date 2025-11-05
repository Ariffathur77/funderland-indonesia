// // lib/screens/content/laporan/laporan_rekap_content.dart

// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:funderland_indonesia/models/transaction.dart';
// import 'package:google_fonts/google_fonts.dart';
// import 'package:intl/intl.dart';
// import 'package:path_provider/path_provider.dart';
// import 'package:pdf/pdf.dart';
// import 'package:pdf/widgets.dart' as pw;
// import 'package:share_plus/share_plus.dart';
// import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
// import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
// import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
// import 'package:funderland_indonesia/repositories/booking_repository.dart';

// // Enum untuk mempermudah pemilihan tipe tanggal
// enum ReportDateType { daily, range }

// class LaporanRekapContent extends StatefulWidget {
//   const LaporanRekapContent({super.key});

//   @override
//   State<LaporanRekapContent> createState() => _LaporanRekapContentState();
// }

// class _LaporanRekapContentState extends State<LaporanRekapContent> {
//   // State variables untuk menyimpan nilai dari form
//   String _selectedFormat = 'PDF';
//   ReportDateType _reportDateType = ReportDateType.daily;
//   DateTime? _selectedDate;
//   DateTimeRange? _selectedDateRange;

//   // Real data from API
//   List<Transaction> _salesData = [];
//   bool _isLoading = false;

//   // Helper untuk format tanggal & waktu
//   String formatDateTime(DateTime? dt) {
//     if (dt == null) return 'Belum dipilih';
//     // Ensure consistent Jakarta timezone display
//     final jakartaTime = dt.toLocal();
//     return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(jakartaTime);
//   }

//   // Helper untuk cek apakah tanggal sudah dipilih
//   bool _isDateSelected() {
//     if (_reportDateType == ReportDateType.daily) {
//       return _selectedDate != null;
//     } else if (_reportDateType == ReportDateType.range) {
//       return _selectedDateRange != null;
//     }
//     return false;
//   }

//   @override
//   Widget build(BuildContext context) {
//     return BlocListener<SalesHistoryBloc, SalesHistoryState>(
//       listener: (context, state) {
//         if (state is SalesHistoryLoaded) {
//           setState(() {
//             _salesData = state.transactions;
//           });
//         } else if (state is SalesHistoryError) {}
//       },
//       child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
//         builder: (context, state) {
//           // Load data if not already loaded
//           if (state is SalesHistoryInitial && _salesData.isEmpty) {
//             WidgetsBinding.instance.addPostFrameCallback((_) {
//               context.read<SalesHistoryBloc>().add(
//                 LoadSalesHistory(
//                   searchQuery: null,
//                   startDate: null,
//                   endDate: null,
//                 ),
//               );
//             });
//           }

//           return LayoutBuilder(
//             builder: (context, constraints) {
//               final bool isDesktop = constraints.maxWidth > 800;

//               Widget content = SingleChildScrollView(
//                 padding: const EdgeInsets.all(24.0),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       'Laporan Rekap Penjualan',
//                       style: GoogleFonts.poppins(
//                         fontSize: 28,
//                         fontWeight: FontWeight.bold,
//                       ),
//                     ),
//                     const SizedBox(height: 24),

//                     // Filter (Format Laporan & Tanggal)
//                     _buildFormatAndDateFilters(),

//                     const SizedBox(height: 32),

//                     // Tombol Aksi Utama
//                     SizedBox(
//                       width: double.infinity,
//                       child: ElevatedButton.icon(
//                         icon: _isLoading
//                             ? const SizedBox(
//                                 width: 20,
//                                 height: 20,
//                                 child: CircularProgressIndicator(
//                                   strokeWidth: 2,
//                                   valueColor: AlwaysStoppedAnimation<Color>(
//                                     Colors.white,
//                                   ),
//                                 ),
//                               )
//                             : const Icon(Icons.download_for_offline_outlined),
//                         label: Text(
//                           _isLoading ? 'Memuat...' : 'Download Laporan',
//                         ),
//                         onPressed: (_isLoading || !_isDateSelected())
//                             ? null
//                             : _generateReport,
//                         style: ElevatedButton.styleFrom(
//                           padding: const EdgeInsets.symmetric(vertical: 16),
//                           textStyle: GoogleFonts.poppins(
//                             fontWeight: FontWeight.bold,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               );

//               // Di desktop, bungkus dengan Card yang terpusat
//               if (isDesktop) {
//                 return Center(
//                   child: ConstrainedBox(
//                     constraints: const BoxConstraints(maxWidth: 1000),
//                     child: Card(
//                       elevation: 2,
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       child: content,
//                     ),
//                   ),
//                 );
//               }

//               // Di mobile, tampilkan langsung
//               return content;
//             },
//           );
//         },
//       ),
//     );
//   }

//   // Widget untuk filter Format Laporan dan Tanggal
//   Widget _buildFormatAndDateFilters() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         // Format Laporan
//         Text(
//           'Format Laporan',
//           style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
//         ),
//         const SizedBox(height: 8),
//         DropdownButtonFormField<String>(
//           initialValue: _selectedFormat,
//           onChanged: (value) =>
//               setState(() => _selectedFormat = value ?? 'PDF'),
//           items: ['PDF', 'Excel (XLS)']
//               .map(
//                 (format) =>
//                     DropdownMenuItem(value: format, child: Text(format)),
//               )
//               .toList(),
//           decoration: const InputDecoration(border: OutlineInputBorder()),
//         ),
//         const SizedBox(height: 24),

//         // Pemilihan Tipe Tanggal (Harian atau Periode)
//         Text(
//           'Tipe Laporan Tanggal',
//           style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
//         ),
//         const SizedBox(height: 8),
//         SegmentedButton<ReportDateType>(
//           segments: const [
//             ButtonSegment(value: ReportDateType.daily, label: Text('Harian')),
//             ButtonSegment(value: ReportDateType.range, label: Text('Periode')),
//           ],
//           selected: {_reportDateType},
//           onSelectionChanged: (newSelection) {
//             setState(() {
//               _reportDateType = newSelection.first;
//             });
//           },
//         ),
//         const SizedBox(height: 16),

//         // Tampilkan Date Picker yang sesuai
//         if (_reportDateType == ReportDateType.daily)
//           _buildDatePicker('Pilih Tanggal')
//         else
//           _buildDatePicker('Pilih Range Tanggal'),
//       ],
//     );
//   }

//   // Widget helper untuk menampilkan field tanggal
//   Widget _buildDatePicker(String label) {
//     // Teks placeholder berdasarkan tipe tanggal yang dipilih
//     String placeholderText = 'Belum dipilih';
//     if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
//       // Ensure consistent Jakarta timezone display
//       final jakartaTime = _selectedDate!.toLocal();
//       placeholderText = DateFormat('d MMMM yyyy', 'id_ID').format(jakartaTime);
//     } else if (_reportDateType == ReportDateType.range &&
//         _selectedDateRange != null) {
//       // Ensure consistent Jakarta timezone display
//       final startJakarta = _selectedDateRange!.start.toLocal();
//       final endJakarta = _selectedDateRange!.end.toLocal();
//       final start = DateFormat('d MMM', 'id_ID').format(startJakarta);
//       final end = DateFormat('d MMM yyyy', 'id_ID').format(endJakarta);
//       placeholderText = '$start - $end';
//     }

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
//         const SizedBox(height: 8),
//         InkWell(
//           onTap: () async {
//             if (_reportDateType == ReportDateType.daily) {
//               final date = await showDatePicker(
//                 context: context,
//                 initialDate: DateTime.now(),
//                 firstDate: DateTime(2020),
//                 lastDate: DateTime(2100),
//               );
//               if (date != null) setState(() => _selectedDate = date);
//             } else {
//               final range = await showDateRangePicker(
//                 context: context,
//                 firstDate: DateTime(2020),
//                 lastDate: DateTime(2100),
//               );
//               if (range != null) setState(() => _selectedDateRange = range);
//             }
//           },
//           child: Container(
//             padding: const EdgeInsets.all(12),
//             decoration: BoxDecoration(
//               border: Border.all(color: Colors.grey[400]!),
//               borderRadius: BorderRadius.circular(8),
//             ),
//             child: Row(
//               children: [
//                 const Icon(Icons.calendar_today, color: Colors.grey, size: 20),
//                 const SizedBox(width: 12),
//                 Expanded(child: Text(placeholderText)),
//               ],
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   void _generateReport() async {
//     // Validate that date is selected
//     if (!_isDateSelected()) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text(
//             'Silakan pilih tanggal harian atau periode terlebih dahulu',
//           ),
//         ),
//       );
//       return;
//     }

//     // Show loading
//     setState(() {
//       _isLoading = true;
//     });

//     try {
//       final bookingRepository = context.read<BookingRepository>();
//       final transactions = await bookingRepository.getTransactions();

//       if (transactions.isEmpty) {
//         // ignore: use_build_context_synchronously
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Tidak ada data penjualan untuk di-generate'),
//           ),
//         );
//         return;
//       }

//       // Filter data based on selected date criteria
//       List<Transaction> filteredData = transactions;

//       // Filter by date range
//       if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
//         // For daily report, include all transactions on the selected date
//         final startOfDay = DateTime(
//           _selectedDate!.year,
//           _selectedDate!.month,
//           _selectedDate!.day,
//         );
//         final endOfDay = startOfDay.add(const Duration(days: 1));

//         filteredData = filteredData.where((event) {
//           return event.bookingDate.isAfter(
//                 startOfDay.subtract(const Duration(seconds: 1)),
//               ) &&
//               event.bookingDate.isBefore(endOfDay);
//         }).toList();
//       } else if (_reportDateType == ReportDateType.range &&
//           _selectedDateRange != null) {
//         // For range report, include all transactions within the date range
//         filteredData = filteredData.where((event) {
//           return event.bookingDate.isAfter(
//                 _selectedDateRange!.start.subtract(const Duration(days: 1)),
//               ) &&
//               event.bookingDate.isBefore(
//                 _selectedDateRange!.end.add(const Duration(days: 1)),
//               );
//         }).toList();
//       }

//       if (filteredData.isEmpty) {
//         // ignore: use_build_context_synchronously
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Tidak ada data yang sesuai dengan filter tanggal'),
//           ),
//         );
//         return;
//       }

//       // Calculate summary statistics
//       final totalTransactions = filteredData.length;
//       final totalRevenue = filteredData.fold<double>(
//         0,
//         (sum, event) => sum + event.totalAmount,
//       );
//       final totalTickets =
//           filteredData.length; // Use transaction count as ticket count

//       // Group by event for summary - simplified since event properties don't exist
//       final eventSummary = <String, Map<String, dynamic>>{};
//       // For now, create a single summary entry
//       eventSummary['All Events'] = {
//         'transactions': filteredData.length,
//         'revenue': totalRevenue,
//         'tickets': totalTickets,
//       };

//       // Generate report based on format
//       if (_selectedFormat == 'PDF') {
//         await _generatePDFReport(
//           filteredData,
//           eventSummary,
//           totalTransactions,
//           totalRevenue,
//           totalTickets,
//         );
//       } else {
//         await _generateExcelReport(
//           filteredData,
//           eventSummary,
//           totalTransactions,
//           totalRevenue,
//           totalTickets,
//         );
//       }
//     } catch (e) {
//       ScaffoldMessenger.of(
//         // ignore: use_build_context_synchronously
//         context,
//       ).showSnackBar(SnackBar(content: Text('Error: $e')));
//     } finally {
//       setState(() {
//         _isLoading = false;
//       });
//     }
//   }

//   Future<void> _generatePDFReport(
//     List<Transaction> data,
//     Map<String, Map<String, dynamic>> eventSummary,
//     int totalTransactions,
//     double totalRevenue,
//     int totalTickets,
//   ) async {
//     try {
//       final pdf = pw.Document();

//       // Payment method breakdown
//       final paymentBreakdown = <String, Map<String, dynamic>>{};
//       for (final event in data) {
//         final method = event.paymentMethod;
//         if (method == null || method.isEmpty || method == 'N/A') continue;
//         if (!paymentBreakdown.containsKey(method)) {
//           paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
//         }
//         paymentBreakdown[method]!['count'] += 1;
//         paymentBreakdown[method]!['amount'] += event.totalAmount;
//         paymentBreakdown[method]!['tickets'] +=
//             1; // Use 1 ticket per transaction
//       }

//       final currencyFormatter = NumberFormat.currency(
//         locale: 'id_ID',
//         symbol: 'Rp ',
//         decimalDigits: 0,
//       );

//       pdf.addPage(
//         pw.Page(
//           pageFormat: PdfPageFormat.a4,
//           build: (pw.Context context) {
//             return pw.Column(
//               crossAxisAlignment: pw.CrossAxisAlignment.start,
//               children: [
//                 // Header
//                 pw.Center(
//                   child: pw.Text(
//                     'LAPORAN REKAP PENJUALAN',
//                     style: pw.TextStyle(
//                       fontSize: 20,
//                       fontWeight: pw.FontWeight.bold,
//                     ),
//                   ),
//                 ),
//                 pw.SizedBox(height: 8),
//                 pw.Center(
//                   child: pw.Text(
//                     'Funderland Indonesia',
//                     style: pw.TextStyle(
//                       fontSize: 12,
//                       fontWeight: pw.FontWeight.bold,
//                       color: PdfColors.grey700,
//                     ),
//                   ),
//                 ),
//                 pw.SizedBox(height: 20),

//                 // Report Info
//                 pw.Container(
//                   padding: const pw.EdgeInsets.all(10),
//                   decoration: pw.BoxDecoration(
//                     border: pw.Border.all(color: PdfColors.grey400),
//                     borderRadius: pw.BorderRadius.circular(5),
//                   ),
//                   child: pw.Column(
//                     crossAxisAlignment: pw.CrossAxisAlignment.start,
//                     children: [
//                       pw.Text(
//                         'INFORMASI LAPORAN',
//                         style: pw.TextStyle(
//                           fontSize: 12,
//                           fontWeight: pw.FontWeight.bold,
//                         ),
//                       ),
//                       pw.SizedBox(height: 5),
//                       if (_reportDateType == ReportDateType.daily &&
//                           _selectedDate != null) ...[
//                         pw.Text(
//                           'Tipe: Harian',
//                           style: const pw.TextStyle(fontSize: 10),
//                         ),
//                         pw.Text(
//                           'Tanggal: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}',
//                           style: const pw.TextStyle(fontSize: 10),
//                         ),
//                       ] else if (_reportDateType == ReportDateType.range &&
//                           _selectedDateRange != null) ...[
//                         pw.Text(
//                           'Tipe: Periode',
//                           style: const pw.TextStyle(fontSize: 10),
//                         ),
//                         pw.Text(
//                           'Periode: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}',
//                           style: const pw.TextStyle(fontSize: 10),
//                         ),
//                       ],
//                       pw.Text(
//                         'Tanggal Export: ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}',
//                         style: const pw.TextStyle(fontSize: 10),
//                       ),
//                     ],
//                   ),
//                 ),
//                 pw.SizedBox(height: 15),

//                 // Overall Summary Statistics
//                 pw.Container(
//                   padding: const pw.EdgeInsets.all(10),
//                   decoration: pw.BoxDecoration(
//                     color: PdfColors.grey100,
//                     borderRadius: pw.BorderRadius.circular(5),
//                   ),
//                   child: pw.Column(
//                     crossAxisAlignment: pw.CrossAxisAlignment.start,
//                     children: [
//                       pw.Text(
//                         'RINGKASAN KESELURUHAN',
//                         style: pw.TextStyle(
//                           fontSize: 12,
//                           fontWeight: pw.FontWeight.bold,
//                         ),
//                       ),
//                       pw.SizedBox(height: 8),
//                       pw.Row(
//                         mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//                         children: [
//                           pw.Text(
//                             'Total Transaksi:',
//                             style: const pw.TextStyle(fontSize: 10),
//                           ),
//                           pw.Text(
//                             '$totalTransactions',
//                             style: pw.TextStyle(
//                               fontSize: 10,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                           ),
//                         ],
//                       ),
//                       pw.Row(
//                         mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//                         children: [
//                           pw.Text(
//                             'Total Tiket:',
//                             style: const pw.TextStyle(fontSize: 10),
//                           ),
//                           pw.Text(
//                             '$totalTickets',
//                             style: const pw.TextStyle(fontSize: 10),
//                           ),
//                         ],
//                       ),
//                       pw.Row(
//                         mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//                         children: [
//                           pw.Text(
//                             'Total Pendapatan:',
//                             style: const pw.TextStyle(fontSize: 10),
//                           ),
//                           pw.Text(
//                             currencyFormatter.format(totalRevenue),
//                             style: pw.TextStyle(
//                               fontSize: 10,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//                 pw.SizedBox(height: 15),

//                 // Payment Method Breakdown
//                 if (paymentBreakdown.isNotEmpty) ...[
//                   pw.Text(
//                     'BREAKDOWN METODE PEMBAYARAN',
//                     style: pw.TextStyle(
//                       fontSize: 12,
//                       fontWeight: pw.FontWeight.bold,
//                     ),
//                   ),
//                   pw.SizedBox(height: 5),
//                   pw.Table(
//                     border: pw.TableBorder.all(),
//                     columnWidths: {
//                       0: const pw.FlexColumnWidth(3),
//                       1: const pw.FlexColumnWidth(1),
//                       2: const pw.FlexColumnWidth(2),
//                       3: const pw.FlexColumnWidth(2),
//                     },
//                     children: [
//                       pw.TableRow(
//                         decoration: const pw.BoxDecoration(
//                           color: PdfColors.grey300,
//                         ),
//                         children: [
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               'Metode',
//                               style: pw.TextStyle(
//                                 fontSize: 9,
//                                 fontWeight: pw.FontWeight.bold,
//                               ),
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               'Jumlah',
//                               style: pw.TextStyle(
//                                 fontSize: 9,
//                                 fontWeight: pw.FontWeight.bold,
//                               ),
//                               textAlign: pw.TextAlign.center,
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               'Tiket',
//                               style: pw.TextStyle(
//                                 fontSize: 9,
//                                 fontWeight: pw.FontWeight.bold,
//                               ),
//                               textAlign: pw.TextAlign.center,
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               'Total',
//                               style: pw.TextStyle(
//                                 fontSize: 9,
//                                 fontWeight: pw.FontWeight.bold,
//                               ),
//                               textAlign: pw.TextAlign.right,
//                             ),
//                           ),
//                         ],
//                       ),
//                       ...paymentBreakdown.entries.map((entry) {
//                         final method = entry.key;
//                         final stats = entry.value;
//                         String displayMethod = method;
//                         switch (displayMethod.toLowerCase()) {
//                           case 'credit_card':
//                             displayMethod = 'Credit Card';
//                             break;
//                           case 'gopay':
//                             displayMethod = 'GoPay';
//                             break;
//                           case 'qris':
//                             displayMethod = 'QRIS';
//                             break;
//                           case 'midtrans':
//                             displayMethod = 'Midtrans';
//                             break;
//                           case 'bank_transfer':
//                             displayMethod = 'Bank Transfer';
//                             break;
//                         }
//                         return pw.TableRow(
//                           children: [
//                             pw.Padding(
//                               padding: const pw.EdgeInsets.all(5),
//                               child: pw.Text(
//                                 displayMethod,
//                                 style: const pw.TextStyle(fontSize: 9),
//                               ),
//                             ),
//                             pw.Padding(
//                               padding: const pw.EdgeInsets.all(5),
//                               child: pw.Text(
//                                 '${stats['count']}',
//                                 style: const pw.TextStyle(fontSize: 9),
//                                 textAlign: pw.TextAlign.center,
//                               ),
//                             ),
//                             pw.Padding(
//                               padding: const pw.EdgeInsets.all(5),
//                               child: pw.Text(
//                                 '${stats['tickets']}',
//                                 style: const pw.TextStyle(fontSize: 9),
//                                 textAlign: pw.TextAlign.center,
//                               ),
//                             ),
//                             pw.Padding(
//                               padding: const pw.EdgeInsets.all(5),
//                               child: pw.Text(
//                                 currencyFormatter.format(stats['amount']),
//                                 style: const pw.TextStyle(fontSize: 9),
//                                 textAlign: pw.TextAlign.right,
//                               ),
//                             ),
//                           ],
//                         );
//                       }),
//                     ],
//                   ),
//                   pw.SizedBox(height: 15),
//                 ],

//                 // Event Summary
//                 pw.Text(
//                   'RINGKASAN PER EVENT',
//                   style: pw.TextStyle(
//                     fontSize: 12,
//                     fontWeight: pw.FontWeight.bold,
//                   ),
//                 ),
//                 pw.SizedBox(height: 5),
//                 pw.Table(
//                   border: pw.TableBorder.all(),
//                   columnWidths: {
//                     0: const pw.FlexColumnWidth(3),
//                     1: const pw.FlexColumnWidth(1),
//                     2: const pw.FlexColumnWidth(2),
//                     3: const pw.FlexColumnWidth(2),
//                   },
//                   children: [
//                     pw.TableRow(
//                       decoration: const pw.BoxDecoration(
//                         color: PdfColors.grey300,
//                       ),
//                       children: [
//                         pw.Padding(
//                           padding: const pw.EdgeInsets.all(5),
//                           child: pw.Text(
//                             'Event',
//                             style: pw.TextStyle(
//                               fontSize: 9,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                           ),
//                         ),
//                         pw.Padding(
//                           padding: const pw.EdgeInsets.all(5),
//                           child: pw.Text(
//                             'Transaksi',
//                             style: pw.TextStyle(
//                               fontSize: 9,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                             textAlign: pw.TextAlign.center,
//                           ),
//                         ),
//                         pw.Padding(
//                           padding: const pw.EdgeInsets.all(5),
//                           child: pw.Text(
//                             'Tiket',
//                             style: pw.TextStyle(
//                               fontSize: 9,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                             textAlign: pw.TextAlign.center,
//                           ),
//                         ),
//                         pw.Padding(
//                           padding: const pw.EdgeInsets.all(5),
//                           child: pw.Text(
//                             'Pendapatan',
//                             style: pw.TextStyle(
//                               fontSize: 9,
//                               fontWeight: pw.FontWeight.bold,
//                             ),
//                             textAlign: pw.TextAlign.right,
//                           ),
//                         ),
//                       ],
//                     ),
//                     ...eventSummary.entries.map((entry) {
//                       final eventName = entry.key;
//                       final stats = entry.value;
//                       return pw.TableRow(
//                         children: [
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               eventName,
//                               style: const pw.TextStyle(fontSize: 9),
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               '${stats['transactions']}',
//                               style: const pw.TextStyle(fontSize: 9),
//                               textAlign: pw.TextAlign.center,
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               '${stats['tickets']}',
//                               style: const pw.TextStyle(fontSize: 9),
//                               textAlign: pw.TextAlign.center,
//                             ),
//                           ),
//                           pw.Padding(
//                             padding: const pw.EdgeInsets.all(5),
//                             child: pw.Text(
//                               currencyFormatter.format(stats['revenue']),
//                               style: const pw.TextStyle(fontSize: 9),
//                               textAlign: pw.TextAlign.right,
//                             ),
//                           ),
//                         ],
//                       );
//                     }),
//                   ],
//                 ),
//               ],
//             );
//           },
//         ),
//       );

//       // Save and share PDF
//       final output = await getTemporaryDirectory();
//       final file = File(
//         '${output.path}/laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
//       );
//       await file.writeAsBytes(await pdf.save());

//       await Share.shareXFiles([
//         XFile(file.path),
//       ], text: 'Laporan Rekap Penjualan');

//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('✅ PDF berhasil di-export')),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(
//           context,
//         ).showSnackBar(SnackBar(content: Text('❌ Gagal export PDF: $e')));
//       }
//     }
//   }

//   Future<void> _generateExcelReport(
//     List<Transaction> data,
//     Map<String, Map<String, dynamic>> eventSummary,
//     int totalTransactions,
//     double totalRevenue,
//     int totalTickets,
//   ) async {
//     try {
//       // Create CSV content
//       final csvData = StringBuffer();

//       // Add report info
//       csvData.writeln('LAPORAN REKAP PENJUALAN');
//       csvData.writeln('Funderland Indonesia');
//       csvData.writeln('');

//       if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
//         csvData.writeln('Tipe: Harian');
//         csvData.writeln(
//           'Tanggal: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}',
//         );
//       } else if (_reportDateType == ReportDateType.range &&
//           _selectedDateRange != null) {
//         csvData.writeln('Tipe: Periode');
//         csvData.writeln(
//           'Periode: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}',
//         );
//       }
//       csvData.writeln(
//         'Tanggal Export: ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}',
//       );
//       csvData.writeln('');

//       // Overall summary
//       csvData.writeln('RINGKASAN KESELURUHAN');
//       csvData.writeln('Total Transaksi: $totalTransactions');
//       csvData.writeln('Total Tiket: $totalTickets');
//       csvData.writeln(
//         'Total Pendapatan: Rp ${totalRevenue.toStringAsFixed(0)}',
//       );
//       csvData.writeln('');

//       // Payment method breakdown
//       final paymentBreakdown = <String, Map<String, dynamic>>{};
//       for (final event in data) {
//         final method = event.paymentMethod;
//         if (method == null || method.isEmpty || method == 'N/A') continue;
//         if (!paymentBreakdown.containsKey(method)) {
//           paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
//         }
//         paymentBreakdown[method]!['count'] += 1;
//         paymentBreakdown[method]!['amount'] += event.totalAmount;
//         paymentBreakdown[method]!['tickets'] +=
//             1; // Use 1 ticket per transaction
//       }

//       if (paymentBreakdown.isNotEmpty) {
//         csvData.writeln('BREAKDOWN METODE PEMBAYARAN');
//         csvData.writeln('Metode,Jumlah,Tiket,Total');
//         for (final entry in paymentBreakdown.entries) {
//           final method = entry.key;
//           final stats = entry.value;
//           String displayMethod = method;
//           switch (displayMethod.toLowerCase()) {
//             case 'credit_card':
//               displayMethod = 'Credit Card';
//               break;
//             case 'gopay':
//               displayMethod = 'GoPay';
//               break;
//             case 'qris':
//               displayMethod = 'QRIS';
//               break;
//             case 'midtrans':
//               displayMethod = 'Midtrans';
//               break;
//             case 'bank_transfer':
//               displayMethod = 'Bank Transfer';
//               break;
//           }
//           csvData.writeln(
//             '$displayMethod,${stats['count']},${stats['tickets']},Rp ${stats['amount'].toStringAsFixed(0)}',
//           );
//         }
//         csvData.writeln('');
//       }

//       // Event summary
//       csvData.writeln('RINGKASAN PER EVENT');
//       csvData.writeln('Event,Transaksi,Tiket,Pendapatan');
//       for (final entry in eventSummary.entries) {
//         final eventName = entry.key;
//         final stats = entry.value;
//         csvData.writeln(
//           '$eventName,${stats['transactions']},${stats['tickets']},Rp ${stats['revenue'].toStringAsFixed(0)}',
//         );
//       }

//       // Save and share as CSV
//       final output = await getTemporaryDirectory();
//       final file = File(
//         '${output.path}/laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
//       );
//       await file.writeAsString(csvData.toString());

//       await Share.shareXFiles([
//         XFile(file.path),
//       ], text: 'Laporan Rekap Penjualan');

//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('✅ Excel (CSV) berhasil di-export')),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(
//           context,
//         ).showSnackBar(SnackBar(content: Text('❌ Gagal export Excel: $e')));
//       }
//     }
//   }
// }

//! KEDUA
// lib/screens/content/laporan/laporan_rekap_content.dart

import 'dart:convert'; // <-- DITAMBAHKAN
import 'dart:io';
import 'package:flutter/foundation.dart'; // <-- DITAMBAHKAN
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/models/transaction.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_bloc.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_event.dart';
import 'package:funderland_indonesia/bloc/sales_history/sales_history_state.dart';
import 'package:funderland_indonesia/repositories/booking_repository.dart';
import 'package:universal_html/html.dart' as html; // <-- DITAMBAHKAN

// Enum untuk mempermudah pemilihan tipe tanggal
enum ReportDateType { daily, range }

class LaporanRekapContent extends StatefulWidget {
  const LaporanRekapContent({super.key});

  @override
  State<LaporanRekapContent> createState() => _LaporanRekapContentState();
}

class _LaporanRekapContentState extends State<LaporanRekapContent> {
  // State variables untuk menyimpan nilai dari form
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  DateTime? _selectedDate;
  DateTimeRange? _selectedDateRange;

  // Real data from API
  List<Transaction> _salesData = [];
  bool _isLoading = false;

  // Helper untuk format tanggal & waktu
  String formatDateTime(DateTime? dt) {
    if (dt == null) return 'Belum dipilih';
    // Ensure consistent Jakarta timezone display
    final jakartaTime = dt.toLocal();
    return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(jakartaTime);
  }

  // Helper untuk cek apakah tanggal sudah dipilih
  bool _isDateSelected() {
    if (_reportDateType == ReportDateType.daily) {
      return _selectedDate != null;
    } else if (_reportDateType == ReportDateType.range) {
      return _selectedDateRange != null;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SalesHistoryBloc, SalesHistoryState>(
      listener: (context, state) {
        if (state is SalesHistoryLoaded) {
          setState(() {
            _salesData = state.transactions;
          });
        } else if (state is SalesHistoryError) {}
      },
      child: BlocBuilder<SalesHistoryBloc, SalesHistoryState>(
        builder: (context, state) {
          // Load data if not already loaded
          if (state is SalesHistoryInitial && _salesData.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              context.read<SalesHistoryBloc>().add(
                LoadSalesHistory(
                  searchQuery: null,
                  startDate: null,
                  endDate: null,
                ),
              );
            });
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth > 800;

              Widget content = SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Rekap Penjualan',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Filter (Format Laporan & Tanggal)
                    _buildFormatAndDateFilters(),

                    const SizedBox(height: 32),

                    // Tombol Aksi Utama
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : const Icon(Icons.download_for_offline_outlined),
                        label: Text(
                          _isLoading ? 'Memuat...' : 'Download Laporan',
                        ),
                        onPressed: (_isLoading || !_isDateSelected())
                            ? null
                            : _generateReport,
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

              // Di desktop, bungkus dengan Card yang terpusat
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

              // Di mobile, tampilkan langsung
              return content;
            },
          );
        },
      ),
    );
  }

  // Widget untuk filter Format Laporan dan Tanggal
  Widget _buildFormatAndDateFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Format Laporan
        Text(
          'Format Laporan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedFormat,
          onChanged: (value) =>
              setState(() => _selectedFormat = value ?? 'PDF'),
          items:
              ['PDF', 'CSV'] // <-- PERBAIKAN: Ubah 'Excel (XLS)' menjadi 'CSV'
                  .map(
                    (format) =>
                        DropdownMenuItem(value: format, child: Text(format)),
                  )
                  .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 24),

        // Pemilihan Tipe Tanggal (Harian atau Periode)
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
          onSelectionChanged: (newSelection) {
            setState(() {
              _reportDateType = newSelection.first;
            });
          },
        ),
        const SizedBox(height: 16),

        // Tampilkan Date Picker yang sesuai
        if (_reportDateType == ReportDateType.daily)
          _buildDatePicker('Pilih Tanggal')
        else
          _buildDatePicker('Pilih Range Tanggal'),
      ],
    );
  }

  // Widget helper untuk menampilkan field tanggal
  Widget _buildDatePicker(String label) {
    // Teks placeholder berdasarkan tipe tanggal yang dipilih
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

  void _generateReport() async {
    // Validate that date is selected
    if (!_isDateSelected()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan pilih tanggal harian atau periode terlebih dahulu',
          ),
        ),
      );
      return;
    }

    // Show loading
    setState(() {
      _isLoading = true;
    });

    try {
      final bookingRepository = context.read<BookingRepository>();
      final transactions = await bookingRepository.getTransactions();

      if (transactions.isEmpty) {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data penjualan untuk di-generate'),
          ),
        );
        return;
      }

      // Filter data based on selected date criteria
      List<Transaction> filteredData = transactions;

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
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada data yang sesuai dengan filter tanggal'),
          ),
        );
        return;
      }

      // --- AWAL PERBAIKAN: Logika Kalkulasi dan Grouping ---

      // Calculate summary statistics
      final totalTransactions = filteredData.length;
      final totalRevenue = filteredData.fold<double>(
        0,
        (sum, event) => sum + event.totalAmount,
      );

      int totalTickets = 0;
      int totalRegularTickets = 0;
      int totalCompanionTickets = 0;

      // Group by event for summary
      final eventSummary = <String, Map<String, dynamic>>{};

      for (final tx in filteredData) {
        final eventName = tx.eventName; // Kunci grouping
        if (!eventSummary.containsKey(eventName)) {
          eventSummary[eventName] = {
            'transactions': 0,
            'revenue': 0.0,
            'tickets': 0,
            'regularTickets': 0,
            'companionTickets': 0,
          };
        }

        int txRegular = 0;
        int txCompanion = 0;
        for (final detail in tx.details) {
          txRegular += detail.qty;
          txCompanion += detail.companionQty;
        }

        final txTickets = txRegular + txCompanion;

        // Tambahkan ke summary event
        eventSummary[eventName]!['transactions'] += 1;
        eventSummary[eventName]!['revenue'] += tx.totalAmount;
        eventSummary[eventName]!['tickets'] += txTickets;
        eventSummary[eventName]!['regularTickets'] += txRegular;
        eventSummary[eventName]!['companionTickets'] += txCompanion;

        // Tambahkan ke total keseluruhan
        totalRegularTickets += txRegular;
        totalCompanionTickets += txCompanion;
      }

      totalTickets = totalRegularTickets + totalCompanionTickets;

      // --- AKHIR PERBAIKAN ---

      // Generate report based on format
      if (_selectedFormat == 'PDF') {
        await _generatePDFReport(
          filteredData,
          eventSummary,
          totalTransactions,
          totalRevenue,
          totalTickets,
          totalRegularTickets,
          totalCompanionTickets,
        );
      } else {
        await _generateExcelReport(
          filteredData,
          eventSummary,
          totalTransactions,
          totalRevenue,
          totalTickets,
          totalRegularTickets,
          totalCompanionTickets,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        // ignore: use_build_context_synchronously
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _generatePDFReport(
    List<Transaction> data,
    Map<String, Map<String, dynamic>> eventSummary,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    int totalRegularTickets, // <-- Terima data yang benar
    int totalCompanionTickets, // <-- Terima data yang benar
  ) async {
    try {
      final pdf = pw.Document();

      // --- AWAL PERBAIKAN: Payment Breakdown ---
      final paymentBreakdown = <String, Map<String, dynamic>>{};
      for (final event in data) {
        final method = event.paymentMethod;
        if (method == null || method.isEmpty || method == 'N/A') continue;
        if (!paymentBreakdown.containsKey(method)) {
          paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
        }

        // Hitung tiket untuk transaksi ini
        int ticketsForThisTransaction = 0;
        for (final detail in event.details) {
          ticketsForThisTransaction += detail.qty + detail.companionQty;
        }

        paymentBreakdown[method]!['count'] += 1;
        paymentBreakdown[method]!['amount'] += event.totalAmount;
        paymentBreakdown[method]!['tickets'] +=
            ticketsForThisTransaction; // Gunakan data tiket yang benar
      }
      // --- AKHIR PERBAIKAN ---

      final currencyFormatter = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                pw.Center(
                  child: pw.Text(
                    'LAPORAN REKAP PENJUALAN',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    'Funderland Indonesia',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),

                // Report Info
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'INFORMASI LAPORAN',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      if (_reportDateType == ReportDateType.daily &&
                          _selectedDate != null) ...[
                        pw.Text(
                          'Tipe: Harian',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                        pw.Text(
                          'Tanggal: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ] else if (_reportDateType == ReportDateType.range &&
                          _selectedDateRange != null) ...[
                        pw.Text(
                          'Tipe: Periode',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                        pw.Text(
                          'Periode: ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ],
                      pw.Text(
                        'Tanggal Export: ${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 15),

                // Overall Summary Statistics
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'RINGKASAN KESELURUHAN',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Transaksi:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            '$totalTransactions',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Tiket:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          // --- PERBAIKAN: Tampilkan tiket yang benar ---
                          pw.Text(
                            '$totalTickets ($totalRegularTickets utama + $totalCompanionTickets pendamping)',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Total Pendapatan:',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            currencyFormatter.format(totalRevenue),
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 15),

                // Payment Method Breakdown
                if (paymentBreakdown.isNotEmpty) ...[
                  pw.Text(
                    'BREAKDOWN METODE PEMBAYARAN',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Table(
                    border: pw.TableBorder.all(),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(3),
                      1: const pw.FlexColumnWidth(1),
                      2: const pw.FlexColumnWidth(2),
                      3: const pw.FlexColumnWidth(2),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(
                          color: PdfColors.grey300,
                        ),
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Metode',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Jumlah',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Tiket',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              'Total',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                      ...paymentBreakdown.entries.map((entry) {
                        final method = entry.key;
                        final stats = entry.value;
                        String displayMethod = method;
                        switch (displayMethod.toLowerCase()) {
                          case 'credit_card':
                            displayMethod = 'Credit Card';
                            break;
                          case 'gopay':
                            displayMethod = 'GoPay';
                            break;
                          case 'qris':
                            displayMethod = 'QRIS';
                            break;
                          case 'midtrans':
                            displayMethod = 'Midtrans';
                            break;
                          case 'bank_transfer':
                            displayMethod = 'Bank Transfer';
                            break;
                        }
                        return pw.TableRow(
                          children: [
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                displayMethod,
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                '${stats['count']}',
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                '${stats['tickets']}', // <-- Data tiket yang benar
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Text(
                                currencyFormatter.format(stats['amount']),
                                style: const pw.TextStyle(fontSize: 9),
                                textAlign: pw.TextAlign.right,
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                  pw.SizedBox(height: 15),
                ],

                // Event Summary
                pw.Text(
                  'RINGKASAN PER EVENT', // <-- Judul sudah benar
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Table(
                  border: pw.TableBorder.all(),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FlexColumnWidth(2), // Kolom Tiket Utama
                    3: const pw.FlexColumnWidth(2), // Kolom Tiket Pendamping
                    4: const pw.FlexColumnWidth(2), // Kolom Total Tiket
                    5: const pw.FlexColumnWidth(2), // Kolom Pendapatan
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey300,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Event',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Transaksi',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        // --- PERBAIKAN: Tambah kolom tiket ---
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Tkt Utama',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Tkt Pendamping',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Total Tiket',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            'Pendapatan',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    // Data baris (sekarang di-loop dengan benar)
                    ...eventSummary.entries.map((entry) {
                      final eventName = entry.key;
                      final stats = entry.value;
                      return pw.TableRow(
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              eventName,
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              '${stats['transactions']}',
                              style: const pw.TextStyle(fontSize: 9),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          // --- PERBAIKAN: Tampilkan data tiket ---
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              '${stats['regularTickets']}',
                              style: const pw.TextStyle(fontSize: 9),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              '${stats['companionTickets']}',
                              style: const pw.TextStyle(fontSize: 9),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              '${stats['tickets']}',
                              style: const pw.TextStyle(fontSize: 9),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Text(
                              currencyFormatter.format(stats['revenue']),
                              style: const pw.TextStyle(fontSize: 9),
                              textAlign: pw.TextAlign.right,
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ],
            );
          },
        ),
      );

      // --- AWAL PERBAIKAN: Logika Download Web/Native ---
      final String fileName =
          'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf';

      if (kIsWeb) {
        // Untuk Web: download langsung
        final pdfBytes = await pdf.save();
        final blob = html.Blob([pdfBytes]);
        final url = html.Url.createObjectUrlFromBlob(blob);

        html.Url.revokeObjectUrl(url);
      } else {
        // Untuk Android/iOS/Desktop: simpan ke file dan bagikan
        final output = await getTemporaryDirectory();
        final file = File('${output.path}/$fileName');
        await file.writeAsBytes(await pdf.save());

        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'Laporan Rekap Penjualan');
      }
      // --- AKHIR PERBAIKAN ---

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ PDF berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export PDF: $e')));
      }
    }
  }

  Future<void> _generateExcelReport(
    List<Transaction> data,
    Map<String, Map<String, dynamic>> eventSummary,
    int totalTransactions,
    double totalRevenue,
    int totalTickets,
    int totalRegularTickets, // <-- Terima data yang benar
    int totalCompanionTickets, // <-- Terima data yang benar
  ) async {
    try {
      // Create CSV content
      final csvData = StringBuffer();

      // Add report info
      csvData.writeln('LAPORAN REKAP PENJUALAN');
      csvData.writeln('Funderland Indonesia');
      csvData.writeln('');

      if (_reportDateType == ReportDateType.daily && _selectedDate != null) {
        csvData.writeln('Tipe: Harian');
        csvData.writeln(
          'Tanggal: "${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDate!)}"',
        );
      } else if (_reportDateType == ReportDateType.range &&
          _selectedDateRange != null) {
        csvData.writeln('Tipe: Periode');
        csvData.writeln(
          'Periode: "${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM/yyyy', 'id_ID').format(_selectedDateRange!.end)}"',
        );
      }
      csvData.writeln(
        'Tanggal Export: "${DateFormat('dd/MM/yyyy HH:mm:ss', 'id_ID').format(DateTime.now())}"',
      );
      csvData.writeln('');

      // Overall summary
      csvData.writeln('RINGKASAN KESELURUHAN');
      csvData.writeln('Total Transaksi: $totalTransactions');
      csvData.writeln(
        'Total Pendapatan: Rp ${totalRevenue.toStringAsFixed(0)}',
      );
      csvData.writeln('Total Tiket: $totalTickets'); // <-- Data benar
      csvData.writeln('Tiket Utama: $totalRegularTickets'); // <-- Data benar
      csvData.writeln(
        'Tiket Pendamping: $totalCompanionTickets',
      ); // <-- Data benar
      csvData.writeln('');

      // --- AWAL PERBAIKAN: Payment Breakdown ---
      final paymentBreakdown = <String, Map<String, dynamic>>{};
      for (final event in data) {
        final method = event.paymentMethod;
        if (method == null || method.isEmpty || method == 'N/A') continue;
        if (!paymentBreakdown.containsKey(method)) {
          paymentBreakdown[method] = {'count': 0, 'amount': 0.0, 'tickets': 0};
        }

        int ticketsForThisTransaction = 0;
        for (final detail in event.details) {
          ticketsForThisTransaction += detail.qty + detail.companionQty;
        }

        paymentBreakdown[method]!['count'] += 1;
        paymentBreakdown[method]!['amount'] += event.totalAmount;
        paymentBreakdown[method]!['tickets'] +=
            ticketsForThisTransaction; // Gunakan data tiket yang benar
      }
      // --- AKHIR PERBAIKAN ---

      if (paymentBreakdown.isNotEmpty) {
        csvData.writeln('BREAKDOWN METODE PEMBAYARAN');
        csvData.writeln('"Metode","Jumlah","Tiket","Total"');
        for (final entry in paymentBreakdown.entries) {
          final method = entry.key;
          final stats = entry.value;
          String displayMethod = method;
          switch (displayMethod.toLowerCase()) {
            case 'credit_card':
              displayMethod = 'Credit Card';
              break;
            case 'gopay':
              displayMethod = 'GoPay';
              break;
            case 'qris':
              displayMethod = 'QRIS';
              break;
            case 'midtrans':
              displayMethod = 'Midtrans';
              break;
            case 'bank_transfer':
              displayMethod = 'Bank Transfer';
              break;
          }
          csvData.writeln(
            '"$displayMethod",${stats['count']},${stats['tickets']},"Rp ${stats['amount'].toStringAsFixed(0)}"',
          );
        }
        csvData.writeln('');
      }

      // Event summary
      csvData.writeln('RINGKASAN PER EVENT');
      // --- PERBAIKAN: Tambah kolom tiket ---
      csvData.writeln(
        '"Event","Transaksi","Tkt Utama","Tkt Pendamping","Total Tiket","Pendapatan"',
      );
      for (final entry in eventSummary.entries) {
        final eventName = entry.key;
        final stats = entry.value;
        csvData.writeln(
          '"$eventName",${stats['transactions']},${stats['regularTickets']},${stats['companionTickets']},${stats['tickets']},"Rp ${stats['revenue'].toStringAsFixed(0)}"',
        );
      }

      // --- AWAL PERBAIKAN: Logika Download Web/Native ---
      final String fileName =
          'laporan_rekap_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';

      if (kIsWeb) {
        // Untuk Web: download langsung
        final List<int> bytes = utf8.encode(csvData.toString());
        final blob = html.Blob([bytes]);
        final url = html.Url.createObjectUrlFromBlob(blob);

        html.Url.revokeObjectUrl(url);
      } else {
        // Untuk Android/iOS/Desktop: simpan ke file dan bagikan
        final output = await getTemporaryDirectory();
        final file = File('${output.path}/$fileName');
        await file.writeAsString(csvData.toString());

        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'Laporan Rekap Penjualan');
      }
      // --- AKHIR PERBAIKAN ---

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Excel (CSV) berhasil di-export')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('❌ Gagal export Excel: $e')));
      }
    }
  }
}
