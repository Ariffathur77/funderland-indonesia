import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/event_category/event_category_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

// Import yang diperlukan untuk BLoC dan API
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/event_category.dart';

// Widget utama yang menyediakan BLoC
class KategoriEventContent extends StatelessWidget {
  const KategoriEventContent({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          CategoryBloc(apiService: context.read<ApiService>())
            ..add(FetchCategories()), // Langsung ambil data saat widget dibuat
      child: const KategoriEventView(),
    );
  }
}

// Widget View yang berisi UI dan terhubung ke BLoC
class KategoriEventView extends StatelessWidget {
  const KategoriEventView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocListener<CategoryBloc, EventCategoryState>(
        // <-- PERBAIKAN 1: Gunakan CategoryState
        listener: (context, state) {
          // --- NOTIFIKASI YANG DIPERCANTIK & KONSISTEN ---
          if (state is CategoryOperationSuccess) {
            final snackBar = SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Berhasil!',
                message: state.message,
                contentType: ContentType.success,
              ),
            );
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(snackBar);
          } else if (state is CategoryError) {
            final snackBar = SnackBar(
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.transparent,
              content: AwesomeSnackbarContent(
                title: 'Gagal!',
                message: state.error,
                contentType: ContentType.failure,
              ),
            );
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(snackBar);
          }
        },
        child: BlocBuilder<CategoryBloc, EventCategoryState>(
          // <-- PERBAIKAN 2: Gunakan CategoryState
          builder: (context, state) {
            if (state is CategoryLoading && state is! CategoryLoaded) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is CategoryLoaded) {
              return _buildMainLayout(context, state.categories);
            }
            if (state is CategoryError) {
              return Center(child: Text('Error: ${state.error}'));
            }
            return const Center(child: Text("Memuat data kategori..."));
          },
        ),
      ),
    );
  }

  // SEMUA FUNGSI HELPER SEKARANG ADA DI DALAM KELAS INI

  Widget _buildMainLayout(
    BuildContext context,
    List<EventCategory> categories,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 600;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, isMobile),
              const SizedBox(height: 20),
              isMobile
                  ? _buildMobileList(context, categories)
                  : _buildStylishDesktopTable(context, categories, constraints),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: Colors.orange,
      foregroundColor: Colors.white,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          "Kategori Event",
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (isMobile)
          ElevatedButton(
            // PERBAIKAN 3: Panggil fungsi dialog yang benar
            onPressed: () => _showAddOrEditCategoryDialog(context),
            style: buttonStyle.copyWith(
              shape: const MaterialStatePropertyAll(CircleBorder()),
              padding: const MaterialStatePropertyAll(EdgeInsets.all(12)),
            ),
            child: const Icon(Icons.add, size: 24),
          )
        else
          ElevatedButton.icon(
            // PERBAIKAN 3: Panggil fungsi dialog yang benar
            onPressed: () => _showAddOrEditCategoryDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Kategori"),
            style: buttonStyle.copyWith(
              padding: const MaterialStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              shape: MaterialStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMobileList(
    BuildContext context,
    List<EventCategory> categories,
  ) {
    return Column(
      children: categories.map((category) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.orange.shade100,
              child: const Icon(Icons.category, color: Colors.orange),
            ),
            title: Text(category.name, style: GoogleFonts.poppins()),
            subtitle: Text(
              "Kode: ${category.code}",
              style: GoogleFonts.poppins(),
            ),
            trailing: Wrap(
              spacing: 0,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.orange),
                  onPressed: () =>
                      _showAddOrEditCategoryDialog(context, category: category),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _showDeleteConfirmDialog(context, category),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStylishDesktopTable(
    BuildContext context,
    List<EventCategory> categories,
    BoxConstraints constraints,
  ) {
    final headerStyle = GoogleFonts.poppins(
      fontWeight: FontWeight.w600,
      color: Colors.black87,
      fontSize: 14,
    );
    final cellStyle = GoogleFonts.poppins(fontSize: 14);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            headingRowColor: MaterialStatePropertyAll(Colors.grey.shade100),
            headingTextStyle: headerStyle,
            dataTextStyle: cellStyle,
            columns: const [
              DataColumn(label: Text('No')),
              DataColumn(label: Text('Kode Kategori')),
              DataColumn(label: Text('Nama Kategori')),
              DataColumn(label: Text('Aksi')),
            ],
            rows: categories.asMap().entries.map((entry) {
              final index = entry.key;
              final category = entry.value;
              return DataRow(
                cells: [
                  DataCell(Text('${index + 1}')),
                  DataCell(Text(category.code)),
                  DataCell(Text(category.name)),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.orange),
                          onPressed: () => _showAddOrEditCategoryDialog(
                            context,
                            category: category,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () =>
                              _showDeleteConfirmDialog(context, category),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showAddOrEditCategoryDialog(
    BuildContext context, {
    EventCategory? category,
  }) {
    final bool isEditing = category != null;
    // final initialCode =
    //     category?.code ?? 'FDL-${randomAlphaNumeric(6).toUpperCase()}';
    final codeController = TextEditingController(text: category?.code ?? '');
    final nameController = TextEditingController(text: category?.name ?? '');

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          // 1. Membuat sudut dialog lebih melengkung
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),

          // 2. Memberi style pada judul
          title: Text(
            isEditing ? 'Edit Kategori' : 'Tambah Kategori Baru',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 18,
            ),
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),

              // 3. Mempercantik TextField untuk Kode Kategori
              TextField(
                controller: codeController,
                decoration: InputDecoration(
                  labelText: 'Kode Kategori',
                  prefixIcon: const Icon(Icons.book_online_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              const SizedBox(height: 16),

              // 4. Mempercantik TextField untuk Nama Kategori
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nama Kategori',
                  prefixIcon: const Icon(Icons.label_outline_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ],
          ),

          // 5. Memberi style pada tombol Aksi
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          actions: [
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange, // Warna utama Anda
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Simpan'),
              onPressed: () {
                if (isEditing) {
                  context.read<CategoryBloc>().add(
                    UpdateCategory(
                      categoryId: category.id,
                      code: codeController.text,
                      name: nameController.text,
                    ),
                  );
                } else {
                  context.read<CategoryBloc>().add(
                    AddCategory(
                      code: codeController.text,
                      name: nameController.text,
                    ),
                  );
                }
                Navigator.of(dialogContext).pop();
              },
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, EventCategory category) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: Text(
          'Apakah Anda yakin ingin menghapus kategori "${category.name}"?',
        ),
        actions: [
          TextButton(
            child: const Text('Batal'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              'Hapus',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            onPressed: () {
              context.read<CategoryBloc>().add(
                DeleteCategory(categoryId: category.id),
              );
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
  }
}
