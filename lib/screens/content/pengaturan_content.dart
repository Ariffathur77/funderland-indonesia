// // lib/screens/content/pengaturan/pengaturan_content.dart

// import 'package:flutter/material.dart';
// import 'package:google_fonts/google_fonts.dart';

// // Enum untuk mempermudah pemilihan tipe printer
// enum PrinterType { usb, bluetooth }

// class PengaturanContent extends StatefulWidget {
//   const PengaturanContent({super.key});

//   @override
//   State<PengaturanContent> createState() => _PengaturanContentState();
// }

// class _PengaturanContentState extends State<PengaturanContent> {
//   // State untuk menyimpan tipe printer yang dipilih
//   PrinterType _selectedPrinterType = PrinterType.usb;

//   // Controller untuk text field
//   final _vendorIdController = TextEditingController();
//   final _productIdController = TextEditingController();

//   @override
//   void dispose() {
//     _vendorIdController.dispose();
//     _productIdController.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return LayoutBuilder(
//       builder: (context, constraints) {
//         final bool isDesktop = constraints.maxWidth > 800;

//         // Konten utama, baik untuk mobile maupun desktop
//         Widget content = SingleChildScrollView(
//           padding: const EdgeInsets.all(24.0),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Text(
//                 'Pengaturan',
//                 style: GoogleFonts.poppins(
//                   fontSize: 28,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//               const SizedBox(height: 24),

//               // --- Pengaturan Printer ---
//               Text(
//                 'Pengaturan Printer',
//                 style: GoogleFonts.poppins(
//                   fontSize: 20,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//               const Divider(height: 24),

//               // Tombol pilihan tipe printer
//               SegmentedButton<PrinterType>(
//                 segments: const [
//                   ButtonSegment(
//                     value: PrinterType.usb,
//                     label: Text('Printer USB'),
//                     icon: Icon(Icons.usb),
//                   ),
//                   ButtonSegment(
//                     value: PrinterType.bluetooth,
//                     label: Text('Printer Bluetooth'),
//                     icon: Icon(Icons.bluetooth),
//                   ),
//                 ],
//                 selected: {_selectedPrinterType},
//                 onSelectionChanged: (newSelection) {
//                   setState(() {
//                     _selectedPrinterType = newSelection.first;
//                   });
//                 },
//               ),
//               const SizedBox(height: 24),

//               // Tampilkan pengaturan yang sesuai dengan tipe printer
//               if (_selectedPrinterType == PrinterType.usb)
//                 _buildUsbSettings()
//               else
//                 _buildBluetoothSettings(),
//             ],
//           ),
//         );

//         if (isDesktop) {
//           return Center(
//             child: ConstrainedBox(
//               constraints: const BoxConstraints(maxWidth: 1000),
//               child: Card(
//                 elevation: 2,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//                 child: content,
//               ),
//             ),
//           );
//         }

//         return content;
//       },
//     );
//   }

//   // Widget untuk menampilkan pengaturan printer USB
//   Widget _buildUsbSettings() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           'Set USB Vendor and Product ID',
//           style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
//         ),
//         const SizedBox(height: 16),
//         // Gunakan Wrap agar responsif
//         Wrap(
//           spacing: 20,
//           runSpacing: 20,
//           children: [
//             SizedBox(
//               width: 300,
//               child: TextField(
//                 controller: _vendorIdController,
//                 decoration: const InputDecoration(
//                   labelText: 'USB Vendor ID',
//                   hintText: 'Enter Vendor ID manually',
//                   border: OutlineInputBorder(),
//                 ),
//               ),
//             ),
//             SizedBox(
//               width: 300,
//               child: TextField(
//                 controller: _productIdController,
//                 decoration: const InputDecoration(
//                   labelText: 'USB Product ID',
//                   hintText: 'Enter Product ID manually',
//                   border: OutlineInputBorder(),
//                 ),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 24),
//         Wrap(
//           spacing: 12,
//           runSpacing: 12,
//           children: [
//             ElevatedButton(
//               onPressed: () {},
//               child: const Text('Save Vendor and Product ID'),
//             ),
//             ElevatedButton(
//               onPressed: () {},
//               child: const Text('Refresh USB Devices'),
//               style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
//             ),
//             OutlinedButton(onPressed: () {}, child: const Text('Test Print')),
//           ],
//         ),
//       ],
//     );
//   }

//   // Widget untuk menampilkan pengaturan printer Bluetooth
//   Widget _buildBluetoothSettings() {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           'Hubungkan ke Printer Bluetooth',
//           style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
//         ),
//         const SizedBox(height: 16),
//         ElevatedButton.icon(
//           icon: const Icon(Icons.bluetooth_searching),
//           label: const Text('Scan Perangkat Bluetooth'),
//           onPressed: () {
//             // TODO: Logika untuk scan perangkat bluetooth
//           },
//         ),
//         const SizedBox(height: 16),
//         const Divider(),
//         // Placeholder untuk daftar perangkat yang ditemukan
//         const ListTile(
//           leading: Icon(Icons.print),
//           title: Text('Bluetooth Printer EP58'),
//           subtitle: Text('XX:XX:XX:XX:XX:XX'),
//           trailing: Icon(Icons.check_circle, color: Colors.green),
//         ),
//         const ListTile(
//           leading: Icon(Icons.print),
//           title: Text('Printer Thermal GOOJPRT'),
//           subtitle: Text('YY:YY:YY:YY:YY:YY'),
//         ),
//       ],
//     );
//   }
// }
