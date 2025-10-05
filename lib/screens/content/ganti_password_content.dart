// // lib/screens/content/pengaturan/ganti_password_content.dart

// import 'package:flutter/material.dart';
// import 'package:google_fonts/google_fonts.dart';

// class GantiPasswordContent extends StatefulWidget {
//   const GantiPasswordContent({super.key});

//   @override
//   State<GantiPasswordContent> createState() => _GantiPasswordContentState();
// }

// class _GantiPasswordContentState extends State<GantiPasswordContent> {
//   final _formKey = GlobalKey<FormState>();

//   // Controller untuk setiap text field
//   final _currentPasswordController = TextEditingController();
//   final _newPasswordController = TextEditingController();
//   final _confirmPasswordController = TextEditingController();

//   // State untuk mengatur visibilitas password
//   bool _isCurrentPasswordVisible = false;
//   bool _isNewPasswordVisible = false;
//   bool _isConfirmPasswordVisible = false;

//   @override
//   void dispose() {
//     _currentPasswordController.dispose();
//     _newPasswordController.dispose();
//     _confirmPasswordController.dispose();
//     super.dispose();
//   }

//   void _changePassword() {
//     // Validasi form sebelum melanjutkan
//     if (_formKey.currentState!.validate()) {
//       // Jika semua valid, lanjutkan logika ganti password
//       print('Form valid! Changing password...');
//       // TODO: Tambahkan logika untuk mengirim data ke server
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Password berhasil diubah!')),
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     // Widget form utama yang akan kita gunakan di mobile dan desktop
//     Widget formContent = Form(
//       key: _formKey,
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(
//             'Ganti Password',
//             style: GoogleFonts.poppins(
//               fontSize: 28,
//               fontWeight: FontWeight.bold,
//             ),
//           ),
//           const SizedBox(height: 24),

//           // Field Password Saat Ini
//           _buildPasswordField(
//             controller: _currentPasswordController,
//             label: 'Password Saat Ini',
//             isPasswordVisible: _isCurrentPasswordVisible,
//             onToggleVisibility: () {
//               setState(
//                 () => _isCurrentPasswordVisible = !_isCurrentPasswordVisible,
//               );
//             },
//           ),
//           const SizedBox(height: 16),

//           // Field Password Baru
//           _buildPasswordField(
//             controller: _newPasswordController,
//             label: 'Password Baru',
//             isPasswordVisible: _isNewPasswordVisible,
//             onToggleVisibility: () {
//               setState(() => _isNewPasswordVisible = !_isNewPasswordVisible);
//             },
//           ),
//           const SizedBox(height: 16),

//           // Field Konfirmasi Password Baru
//           _buildPasswordField(
//             controller: _confirmPasswordController,
//             label: 'Konfirmasi Password Baru',
//             isPasswordVisible: _isConfirmPasswordVisible,
//             onToggleVisibility: () {
//               setState(
//                 () => _isConfirmPasswordVisible = !_isConfirmPasswordVisible,
//               );
//             },
//             // Validator tambahan untuk memastikan password cocok
//             validator: (value) {
//               if (value == null || value.isEmpty) {
//                 return 'Mohon konfirmasi password baru Anda';
//               }
//               if (value != _newPasswordController.text) {
//                 return 'Password tidak cocok';
//               }
//               return null;
//             },
//           ),
//           const SizedBox(height: 32),

//           // Tombol Aksi
//           SizedBox(
//             width: double.infinity,
//             child: ElevatedButton(
//               onPressed: _changePassword,
//               style: ElevatedButton.styleFrom(
//                 padding: const EdgeInsets.symmetric(vertical: 16),
//                 textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
//                 backgroundColor: Colors.orange.shade700,
//                 foregroundColor: Colors.white,
//               ),
//               child: const Text('Ganti Password'),
//             ),
//           ),
//         ],
//       ),
//     );

//     // LayoutBuilder untuk tampilan responsif
//     return LayoutBuilder(
//       builder: (context, constraints) {
//         return SingleChildScrollView(
//           padding: const EdgeInsets.all(24.0),
//           child: Center(
//             child: ConstrainedBox(
//               // Batasi lebar maksimal di desktop agar tidak terlalu lebar
//               constraints: const BoxConstraints(maxWidth: 500),
//               // Di desktop, bungkus dengan Card
//               child: constraints.maxWidth > 600
//                   ? Card(
//                       elevation: 2,
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       child: Padding(
//                         padding: const EdgeInsets.all(24.0),
//                         child: formContent,
//                       ),
//                     )
//                   : formContent, // Di mobile, tampilkan langsung
//             ),
//           ),
//         );
//       },
//     );
//   }

//   // Widget helper agar tidak menulis TextFormField yang sama berulang kali
//   Widget _buildPasswordField({
//     required TextEditingController controller,
//     required String label,
//     required bool isPasswordVisible,
//     required VoidCallback onToggleVisibility,
//     String? Function(String?)? validator,
//   }) {
//     return TextFormField(
//       controller: controller,
//       obscureText: !isPasswordVisible,
//       decoration: InputDecoration(
//         labelText: label,
//         border: const OutlineInputBorder(),
//         suffixIcon: IconButton(
//           icon: Icon(
//             isPasswordVisible ? Icons.visibility_off : Icons.visibility,
//           ),
//           onPressed: onToggleVisibility,
//         ),
//       ),
//       validator:
//           validator ??
//           (value) {
//             if (value == null || value.isEmpty) {
//               return 'Field ini tidak boleh kosong';
//             }
//             return null;
//           },
//     );
//   }
// }
