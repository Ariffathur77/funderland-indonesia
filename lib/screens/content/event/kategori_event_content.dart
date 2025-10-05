import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/repositories/event_category_repository.dart';
import 'package:google_fonts/google_fonts.dart';

// Widget utama untuk Kategori Event
class KategoriEventContent extends StatefulWidget {
  const KategoriEventContent({super.key});

  @override
  State<KategoriEventContent> createState() => _KategoriEventContentState();
}

class _KategoriEventContentState extends State<KategoriEventContent> {
  List<EventCategory> _categories = [];
  bool _isLoading = true;
  String? _error;
  late EventCategoryRepository _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository = context.read<EventCategoryRepository>();
    if (_categories.isEmpty) {
      _loadCategories();
    }
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final categories = await _repository.getEventCategories();
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _addCategory(String code, String name) async {
    try {
      await _repository.createEventCategory(code: code, name: name);
      _showSuccessSnackBar('Kategori berhasil ditambahkan!');
      _loadCategories();
    } catch (e) {
      _showErrorSnackBar('Gagal menambah kategori: ${e.toString()}');
    }
  }

  Future<void> _updateCategory(int id, String code, String name) async {
    try {
      await _repository.updateEventCategory(
        categoryId: id,
        code: code,
        name: name,
      );
      _showSuccessSnackBar('Kategori berhasil diperbarui!');
      _loadCategories();
    } catch (e) {
      _showErrorSnackBar('Gagal memperbarui kategori: ${e.toString()}');
    }
  }

  Future<void> _deleteCategory(int id) async {
    try {
      await _repository.deleteEventCategory(id);
      _showSuccessSnackBar('Kategori berhasil dihapus!');
      _loadCategories();
    } catch (e) {
      _showErrorSnackBar('Gagal menghapus kategori: ${e.toString()}');
    }
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }

    return _buildMainLayout(context, _categories);
  }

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
            onPressed: () => _showAddOrEditCategoryDialog(context),
            style: buttonStyle.copyWith(
              shape: const WidgetStatePropertyAll(CircleBorder()),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
            ),
            child: const Icon(Icons.add, size: 24),
          )
        else
          ElevatedButton.icon(
            onPressed: () => _showAddOrEditCategoryDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text("Tambah Kategori"),
            style: buttonStyle.copyWith(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              shape: WidgetStatePropertyAll(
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
            headingRowColor: WidgetStatePropertyAll(Colors.grey.shade100),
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
    final codeController = TextEditingController(text: category?.code ?? '');
    final nameController = TextEditingController(text: category?.name ?? '');

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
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
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          actions: [
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Simpan'),
              onPressed: () {
                if (codeController.text.isNotEmpty &&
                    nameController.text.isNotEmpty) {
                  if (isEditing) {
                    _updateCategory(
                      category.id,
                      codeController.text,
                      nameController.text,
                    );
                  } else {
                    _addCategory(codeController.text, nameController.text);
                  }
                  Navigator.of(dialogContext).pop();
                }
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
              _deleteCategory(category.id);
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
  }
}
