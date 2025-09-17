import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DeviceContent extends StatelessWidget {
  const DeviceContent({super.key});

  // Data dummy untuk contoh desain, bisa diganti dengan data dari API
  final List<Map<String, String?>> devices = const [
    {'id': '2', 'name': 'Alpha2', 'desc': null, 'apiKey': 'MIT2701202517011'},
    {'id': '3', 'name': 'Alpha3', 'desc': null, 'apiKey': 'MIT2212202419080'},
    {
      'id': '1',
      'name': 'Device 1',
      'desc': null,
      'apiKey': 'MD-mv_HFEWaUzzwMxyEfFobILphTXeLwETU21cOsuhIkaU8VnCv7wDIWHDXIP',
    },
    {
      'id': '15',
      'name': 'Device 20001',
      'desc': 'tester',
      'apiKey': 'MIT0702202520001',
    },
    {
      'id': '17',
      'name': 'Device 20002',
      'desc': 'tester',
      'apiKey': 'MIT0702202520002',
    },
    {
      'id': '13',
      'name': 'Device 20003',
      'desc': 'Tester',
      'apiKey': 'MIT0702202520003',
    },
    {
      'id': '14',
      'name': 'Device 20004',
      'desc': 'Tester',
      'apiKey': 'MIT0702202520004',
    },
    {
      'id': '16',
      'name': 'Device 20005',
      'desc': 'tester',
      'apiKey': 'MIT0702202520005',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Halaman (Sudah paling benar pakai Wrap)
            Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Device Management",
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text("Add Device"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // LayoutBuilder hanya untuk membedakan antara layout KARTU dan TABLE
            LayoutBuilder(
              builder: (context, constraints) {
                // Breakpoint besar untuk beralih ke tabel data
                if (constraints.maxWidth > 1000) {
                  return _buildDesktopView();
                } else {
                  // Untuk semua ukuran lain (mobile & tablet), gunakan layout kartu yang mengalir
                  return _buildCardLayout();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- WIDGET UNTUK SETIAP UKURAN LAYAR ---

  /// 💻 DESKTOP: Layout tabel, optimal untuk layar lebar.
  Widget _buildDesktopView() {
    // (Tidak ada perubahan di sini, sudah bagus)
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DataTable(
        columnSpacing: 20,
        columns: const [
          DataColumn(
            label: Text('ID', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          DataColumn(
            label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          DataColumn(
            label: Text(
              'Description',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          DataColumn(
            label: Text(
              'API Key',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          DataColumn(
            label: Text(
              'Actions',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
        rows: devices.map((device) {
          return DataRow(
            cells: [
              DataCell(Text(device['id']!)),
              DataCell(Text(device['name']!)),
              DataCell(Text(device['desc'] ?? '-')),
              DataCell(
                Tooltip(
                  message: device['apiKey']!,
                  child: Text(
                    device['apiKey']!.length > 25
                        ? '${device['apiKey']!.substring(0, 25)}...'
                        : device['apiKey']!,
                  ),
                ),
              ),
              DataCell(
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.visibility, color: Colors.blue),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.orange),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  /// 📱📟 KARTU UNIVERSAL: Layout ini menangani MOBILE & TABLET secara otomatis.
  Widget _buildCardLayout() {
    return Wrap(
      spacing: 16, // Jarak horizontal antar kartu
      runSpacing: 16, // Jarak vertikal antar kartu
      alignment: WrapAlignment.center, // Pusatkan kartu jika ada sisa ruang
      children: devices.map((device) {
        // Setiap kartu diberi lebar tetap, agar Wrap bisa mengaturnya
        return SizedBox(
          width: 350, // Lebar ideal untuk satu kartu
          child: _buildDeviceCard(
            name: device['name']!,
            id: device['id']!,
            description: device['desc'],
            apiKey: device['apiKey']!,
          ),
        );
      }).toList(),
    );
  }

  /// Desain satu kartu (Tidak ada perubahan, sudah paling benar)
  Widget _buildDeviceCard({
    required String name,
    required String id,
    String? description,
    required String apiKey,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize:
              MainAxisSize.min, // Penting agar tinggi kartu pas dengan konten
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    softWrap: true,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.visibility,
                        color: Colors.blue,
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete,
                        color: Colors.orange,
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                  ],
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            _buildDetailRow("ID", id),
            if (description != null && description.isNotEmpty)
              _buildDetailRow("Description", description),
            _buildDetailRow("API Key", apiKey),
          ],
        ),
      ),
    );
  }

  /// Helper untuk membuat baris detail di dalam kartu (Tidak ada perubahan)
  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text("$label:", style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value, softWrap: true)),
        ],
      ),
    );
  }
}
