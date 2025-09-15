// lib/screens/content/laporan/laporan_penjualan_content.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Enum untuk mempermudah pemilihan tipe tanggal
enum ReportDateType { daily, range }

class LaporanPenjualanContent extends StatefulWidget {
  const LaporanPenjualanContent({super.key});

  @override
  State<LaporanPenjualanContent> createState() =>
      _LaporanPenjualanContentState();
}

class _LaporanPenjualanContentState extends State<LaporanPenjualanContent> {
  // State variables untuk menyimpan nilai dari form
  bool _includeKasir = false;
  bool _includeLokasi = false;
  String? _selectedKasir;
  String? _selectedLokasi;
  String _selectedFormat = 'PDF';
  ReportDateType _reportDateType = ReportDateType.daily;
  // DateTime? _selectedDate;
  // DateTimeRange? _selectedDateRange;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 800;

        // Di desktop, kita bungkus dalam Card yang terpusat
        // Di mobile, kita tampilkan langsung
        Widget content = SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan Penjualan Detail',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              // Bagian Filter Atas (Kasir & Lokasi)
              isDesktop ? _buildDesktopFilters() : _buildMobileFilters(),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 24),

              // Bagian Filter Bawah (Format & Tanggal)
              _buildFormatAndDateFilters(),

              const SizedBox(height: 32),

              // Tombol Aksi Utama
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.download_for_offline_outlined),
                  label: const Text('Download Laporan'),
                  onPressed: () {
                    // TODO: Logika untuk generate dan download laporan
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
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
  }

  // Filter untuk layout Desktop (2 kolom)
  Widget _buildDesktopFilters() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildKasirFilter()),
        const SizedBox(width: 24),
        Expanded(child: _buildLokasiFilter()),
      ],
    );
  }

  // Filter untuk layout Mobile (1 kolom)
  Widget _buildMobileFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildKasirFilter(),
        const SizedBox(height: 24),
        _buildLokasiFilter(),
      ],
    );
  }

  // Widget individual untuk filter Kasir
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
          // Dropdown dinonaktifkan jika checkbox tidak dicentang
          onChanged: _includeKasir
              ? (value) => setState(() => _selectedKasir = value)
              : null,
          items: ['RIKA', 'FITRI HANDAYANI']
              .map(
                (kasir) => DropdownMenuItem(value: kasir, child: Text(kasir)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  // Widget individual untuk filter Lokasi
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
          items: ['Tanjung Pinang', 'Batam Center', 'Botania 2']
              .map(
                (lokasi) =>
                    DropdownMenuItem(value: lokasi, child: Text(lokasi)),
              )
              .toList(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        InkWell(
          onTap: () {
            // TODO: Buka dialog date picker tunggal atau range
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.grey, size: 20),
                SizedBox(width: 12),
                Expanded(child: Text('Belum dipilih')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
