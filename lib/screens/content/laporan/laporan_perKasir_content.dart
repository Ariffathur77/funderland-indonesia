import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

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

  void _downloadReport() {
    // Validasi form sebelum download
    if (_formKey.currentState!.validate()) {
      // Jika semua valid, lanjutkan logika download
      print('Form valid! Downloading report...');
      // TODO: Tambahkan logika untuk generate dan download laporan
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    onPressed: _downloadReport,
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
          items: ['RIKA', 'FITRI HANDAYANI', 'SEMUA KASIR']
              .map(
                (kasir) => DropdownMenuItem(value: kasir, child: Text(kasir)),
              )
              .toList(),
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
      placeholderText = DateFormat(
        'd MMMM yyyy',
        'id_ID',
      ).format(_selectedDate!);
    } else if (_reportDateType == ReportDateType.range &&
        _selectedDateRange != null) {
      final start = DateFormat(
        'd MMM',
        'id_ID',
      ).format(_selectedDateRange!.start);
      final end = DateFormat(
        'd MMM yyyy',
        'id_ID',
      ).format(_selectedDateRange!.end);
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
