import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:funderland_indonesia/models/event_category.dart';
import 'package:funderland_indonesia/repositories/event_category_repository.dart';
import 'package:google_fonts/google_fonts.dart';

// ✅ responsive helper kamu
import 'package:funderland_indonesia/widgets/app_responsive.dart';

class KategoriEventContent extends StatefulWidget {
  const KategoriEventContent({super.key});

  @override
  State<KategoriEventContent> createState() => _KategoriEventContentState();
}

class _KategoriEventContentState extends State<KategoriEventContent> {
  final ScrollController _tableScroll = ScrollController();

  List<EventCategory> _categories = [];
  bool _isLoading = true;
  String? _error;

  late EventCategoryRepository _repository;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository = context.read<EventCategoryRepository>();

    if (!_initialized) {
      _initialized = true;
      _loadCategories();
    }
  }

  @override
  void dispose() {
    _tableScroll.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final categories = await _repository.getEventCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _addCategory(String code, String name) async {
    try {
      await _repository.createEventCategory(code: code, name: name);
      if (!mounted) return;
      _showSuccessSnackBar('Kategori berhasil ditambahkan!');
      _loadCategories();
    } catch (e) {
      if (!mounted) return;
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
      if (!mounted) return;
      _showSuccessSnackBar('Kategori berhasil diperbarui!');
      _loadCategories();
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('Gagal memperbarui kategori: ${e.toString()}');
    }
  }

  Future<void> _deleteCategory(int id) async {
    try {
      await _repository.deleteEventCategory(id);
      if (!mounted) return;
      _showSuccessSnackBar('Kategori berhasil dihapus!');
      _loadCategories();
    } catch (e) {
      if (!mounted) return;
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
    final sizes = AppSizes.of(context);

    final isMobileSmall = ResponsiveHelper.isMobileSmall(context);
    final isMobile = ResponsiveHelper.isMobile(context) || isMobileSmall;
    final isTablet = ResponsiveHelper.isTablet(context);
    final isDesktop = ResponsiveHelper.isDesktop(context);

    // ✅ padding: mobile pakai hPadding, desktop/tablet 0 biar full kiri-kanan
    final basePadding = isMobile ? sizes.hPadding : 0.0;
    final gap = isMobileSmall ? sizes.gapSm : sizes.gapMd;

    if (_isLoading) {
      return _buildPageScaffold(
        context,
        isMobile: isMobile,
        isTablet: isTablet,
        isDesktop: isDesktop,
        child: _buildLoadingSkeleton(
          context,
          sizes: sizes,
          isMobile: isMobile,
          basePadding: basePadding,
          gap: gap,
        ),
      );
    }

    if (_error != null) {
      return _buildPageScaffold(
        context,
        isMobile: isMobile,
        isTablet: isTablet,
        isDesktop: isDesktop,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? basePadding : 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 42, color: Colors.red.shade600),
                const SizedBox(height: 10),
                Text(
                  'Error: $_error',
                  style: GoogleFonts.poppins(fontSize: sizes.body),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _loadCategories,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ✅ kasih sedikit padding internal untuk desktop/tablet, tapi tipis
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 0 : 12,
            vertical: isMobile ? 0 : 12,
          ),
          child: _buildHeader(context, sizes: sizes, isMobile: isMobile),
        ),

        SizedBox(height: gap),

        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 12),
          child: (_categories.isEmpty)
              ? _buildEmptyState(context, sizes: sizes, isMobile: isMobile)
              : (isMobile
                    ? _buildMobileList(
                        context,
                        sizes: sizes,
                        categories: _categories,
                      )
                    : _buildStylishDesktopTable(
                        context,
                        sizes: sizes,
                        categories: _categories,
                      )),
        ),

        SizedBox(height: isMobile ? 84 : 12),
      ],
    );

    final content = RefreshIndicator(
      onRefresh: _loadCategories,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        // ✅ mobile padding normal, desktop/tablet 0 (full feel)
        padding: EdgeInsets.all(basePadding),
        child: body,
      ),
    );

    return _buildPageScaffold(
      context,
      isMobile: isMobile,
      isTablet: isTablet,
      isDesktop: isDesktop,
      child: isMobile
          ? Stack(
              children: [
                content,
                Positioned(
                  bottom: 16,
                  right: 16,
                  child: FloatingActionButton(
                    onPressed: () => _showAddOrEditCategoryDialog(context),
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    child: const Icon(Icons.add),
                  ),
                ),
              ],
            )
          : content,
    );
  }

  // ============================================================
  // PAGE SCAFFOLD: FULL kiri-kanan (desktop/tablet), gutter tipis
  // ============================================================
  Widget _buildPageScaffold(
    BuildContext context, {
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
    required Widget child,
  }) {
    // ✅ desktop/tablet: full tapi gak “ngambang” (gutter tipis aja)
    final widthFactor = (isDesktop || isTablet) ? 0.985 : 1.0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.orange.shade50, Colors.white, Colors.blue.shade50],
        ),
      ),
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(widthFactor: widthFactor, child: child),
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================
  Widget _buildEmptyState(
    BuildContext context, {
    required AppSizes sizes,
    required bool isMobile,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.inbox_outlined, size: 56, color: Colors.grey.shade500),
          const SizedBox(height: 10),
          Text(
            'Belum ada kategori',
            style: GoogleFonts.poppins(
              fontSize: sizes.h3,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Klik tombol tambah untuk membuat kategori event baru.',
            style: GoogleFonts.poppins(
              fontSize: sizes.body,
              color: Colors.grey.shade700,
            ),
            textAlign: TextAlign.center,
          ),
          if (!isMobile) ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _showAddOrEditCategoryDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Kategori'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // LOADING SKELETON
  // ============================================================
  Widget _buildLoadingSkeleton(
    BuildContext context, {
    required AppSizes sizes,
    required bool isMobile,
    required double basePadding,
    required double gap,
  }) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? basePadding : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _skeletonHeader(context, sizes: sizes, isMobile: isMobile),
          SizedBox(height: gap),
          if (isMobile)
            ...List.generate(6, (_) => _skeletonMobileItem(sizes))
          else
            _skeletonDesktopTable(context, sizes),
        ],
      ),
    );
  }

  Widget _skeletonHeader(
    BuildContext context, {
    required AppSizes sizes,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.blue.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.blue.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: sizes.h3,
                  width: isMobile ? 160 : 260,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                SizedBox(height: sizes.gapSm),
                Container(
                  height: sizes.caption + 6,
                  width: isMobile ? 220 : 360,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
          if (!isMobile) ...[
            const SizedBox(width: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Container(
                height: 16,
                width: 130,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _skeletonMobileItem(AppSizes sizes) {
    return Container(
      margin: EdgeInsets.only(bottom: sizes.gapSm),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(sizes.cardPadding),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            SizedBox(width: sizes.gapSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: sizes.body + 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  SizedBox(height: sizes.gapSm),
                  Container(
                    height: sizes.caption + 4,
                    width: 120,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: sizes.gapSm),
            Container(
              width: 86,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _skeletonDesktopTable(BuildContext context, AppSizes sizes) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(sizes.cardPadding),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade800],
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(sizes.radius),
                topRight: Radius.circular(sizes.radius),
              ),
            ),
            child: Row(
              children: [
                _buildTableHeaderCell('No', flex: 1, sizes: sizes),
                _buildTableHeaderCell('Kode Kategori', flex: 2, sizes: sizes),
                _buildTableHeaderCell('Nama Kategori', flex: 4, sizes: sizes),
                _buildTableHeaderCell('Aksi', flex: 2, sizes: sizes),
              ],
            ),
          ),
          ...List.generate(
            6,
            (i) => Container(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.cardPadding,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: i.isEven ? Colors.white : Colors.grey.shade50,
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200, width: 1),
                ),
              ),
              child: Row(
                children: [
                  _buildTableCell(
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    flex: 1,
                  ),
                  _buildTableCell(
                    Container(
                      height: 16,
                      width: 90,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    flex: 2,
                  ),
                  _buildTableCell(
                    Container(
                      height: 16,
                      width: 220,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    flex: 4,
                  ),
                  _buildTableCell(
                    Container(
                      height: 40,
                      width: 96,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    flex: 2,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================
  Widget _buildHeader(
    BuildContext context, {
    required AppSizes sizes,
    required bool isMobile,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.blue.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.blue.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.blue.shade50),
      ),
      child: isMobile ? _headerMobile(sizes) : _headerDesktop(context, sizes),
    );
  }

  Widget _headerMobile(AppSizes sizes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Kategori Event",
          style: GoogleFonts.poppins(
            fontSize: sizes.h2,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "Kelola kategori event dengan mudah",
          style: GoogleFonts.poppins(
            fontSize: sizes.body,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _headerDesktop(BuildContext context, AppSizes sizes) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Kategori Event",
                style: GoogleFonts.poppins(
                  fontSize: sizes.h2,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Kelola kategori event dengan mudah",
                style: GoogleFonts.poppins(
                  fontSize: sizes.body,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _loadCategories,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(
                "Refresh",
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.blueGrey.shade700,
                side: BorderSide(color: Colors.grey.shade300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    // ignore: deprecated_member_use
                    color: Colors.orange.withOpacity(0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () => _showAddOrEditCategoryDialog(context),
                icon: const Icon(Icons.add, size: 20),
                label: Text(
                  "Tambah Kategori",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: sizes.buttonPadding,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE LIST
  // ============================================================
  Widget _buildMobileList(
    BuildContext context, {
    required AppSizes sizes,
    required List<EventCategory> categories,
  }) {
    return Column(
      children: categories.asMap().entries.map((entry) {
        final index = entry.key;
        final category = entry.value;

        return Container(
          margin: EdgeInsets.only(bottom: sizes.gapSm),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, Colors.grey.shade50],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(sizes.radius),
            boxShadow: [
              BoxShadow(
                // ignore: deprecated_member_use
                color: Colors.grey.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: EdgeInsets.all(sizes.cardPadding),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade400, Colors.orange.shade600],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${index + 1}',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: sizes.body,
                    ),
                  ),
                ),
                SizedBox(width: sizes.gapSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: sizes.body,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: sizes.gapSm),
                      Wrap(
                        spacing: sizes.gapSm,
                        runSpacing: sizes.gapSm,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Text(
                              "Kode: ${category.code}",
                              style: GoogleFonts.poppins(
                                fontSize: sizes.caption,
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: sizes.gapSm),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _iconAction(
                      bg: Colors.orange.shade100,
                      icon: Icons.edit,
                      color: Colors.orange.shade700,
                      onTap: () => _showAddOrEditCategoryDialog(
                        context,
                        category: category,
                      ),
                      tooltip: 'Edit',
                    ),
                    SizedBox(height: sizes.gapSm),
                    _iconAction(
                      bg: Colors.red.shade100,
                      icon: Icons.delete,
                      color: Colors.red.shade700,
                      onTap: () => _showDeleteConfirmDialog(context, category),
                      tooltip: 'Hapus',
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _iconAction({
    required Color bg,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: color, size: 18),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DESKTOP/TABLET TABLE
  // ============================================================
  Widget _buildStylishDesktopTable(
    BuildContext context, {
    required AppSizes sizes,
    required List<EventCategory> categories,
  }) {
    const minWidth = 820.0;

    final table = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(sizes.radius),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.grey.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: sizes.cardPadding,
              vertical: sizes.cardPadding,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade800],
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(sizes.radius),
                topRight: Radius.circular(sizes.radius),
              ),
            ),
            child: Row(
              children: [
                _buildTableHeaderCell('No', flex: 1, sizes: sizes),
                _buildTableHeaderCell('Kode Kategori', flex: 2, sizes: sizes),
                _buildTableHeaderCell('Nama Kategori', flex: 4, sizes: sizes),
                _buildTableHeaderCell('Aksi', flex: 2, sizes: sizes),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 560),
            child: Scrollbar(
              controller: _tableScroll,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _tableScroll,
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  final c = categories[index];
                  final isEven = index.isEven;

                  return Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.cardPadding,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isEven ? Colors.white : Colors.grey.shade50,
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.grey.shade200,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildTableCell(_numberChip(index + 1), flex: 1),
                        _buildTableCell(_codeChip(c.code), flex: 2),
                        _buildTableCell(
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              c.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                                fontSize: sizes.body,
                              ),
                            ),
                          ),
                          flex: 4,
                        ),
                        _buildTableCell(
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _smallIconButton(
                                bg: Colors.orange.shade100,
                                icon: Icons.edit,
                                color: Colors.orange.shade700,
                                tooltip: 'Edit Kategori',
                                onTap: () => _showAddOrEditCategoryDialog(
                                  context,
                                  category: c,
                                ),
                              ),
                              SizedBox(width: sizes.gapSm),
                              _smallIconButton(
                                bg: Colors.red.shade100,
                                icon: Icons.delete,
                                color: Colors.red.shade700,
                                tooltip: 'Hapus Kategori',
                                onTap: () =>
                                    _showDeleteConfirmDialog(context, c),
                              ),
                            ],
                          ),
                          flex: 2,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (_, cons) {
        if (cons.maxWidth >= minWidth) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minWidth, child: table),
        );
      },
    );
  }

  Widget _numberChip(int n) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade400, Colors.orange.shade600],
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        '$n',
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _codeChip(String code) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.blue.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Text(
        code,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.blue.shade800,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _smallIconButton({
    required Color bg,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: color, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeaderCell(
    String text, {
    required int flex,
    required AppSizes sizes,
  }) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
          color: Colors.white,
          fontSize: sizes.body,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildTableCell(Widget child, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Center(child: child),
    );
  }

  // ============================================================
  // DIALOG ADD/EDIT
  // ============================================================
  void _showAddOrEditCategoryDialog(
    BuildContext context, {
    EventCategory? category,
  }) {
    final bool isEditing = category != null;
    final codeController = TextEditingController(text: category?.code ?? '');
    final nameController = TextEditingController(text: category?.name ?? '');

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final sizes = AppSizes.of(dialogContext);
        final isMobileSmall = ResponsiveHelper.isMobileSmall(dialogContext);
        final isMobile =
            ResponsiveHelper.isMobile(dialogContext) || isMobileSmall;

        final maxW = 560.0;

        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 24,
            vertical: isMobile ? 18 : 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(sizes.radius + 6),
          ),
          elevation: 10,
          backgroundColor: Colors.white,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(sizes.cardPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isEditing
                                ? [
                                    Colors.orange.shade400,
                                    Colors.orange.shade600,
                                  ]
                                : [
                                    Colors.green.shade400,
                                    Colors.green.shade600,
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isEditing ? Icons.edit : Icons.add,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      SizedBox(width: sizes.gapMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing
                                  ? 'Edit Kategori'
                                  : 'Tambah Kategori Baru',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: sizes.h3,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEditing
                                  ? 'Perbarui informasi kategori event'
                                  : 'Buat kategori event baru',
                              style: GoogleFonts.poppins(
                                fontSize: sizes.caption,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: sizes.gapMd),
                  Container(
                    padding: EdgeInsets.all(sizes.cardPadding),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(sizes.radius),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: codeController,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Kode Kategori',
                            hintText: 'Masukkan kode unik',
                            prefixIcon: Icon(
                              Icons.book_online_outlined,
                              color: Colors.blue.shade600,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          style: GoogleFonts.poppins(fontSize: sizes.body),
                        ),
                        SizedBox(height: sizes.gapMd),
                        TextField(
                          controller: nameController,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'Nama Kategori',
                            hintText: 'Masukkan nama kategori',
                            prefixIcon: Icon(
                              Icons.label_outline_rounded,
                              color: Colors.orange.shade600,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          style: GoogleFonts.poppins(fontSize: sizes.body),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: sizes.gapMd),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: sizes.gapSm,
                    runSpacing: sizes.gapSm,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Batal',
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isEditing
                                ? [
                                    Colors.orange.shade400,
                                    Colors.orange.shade600,
                                  ]
                                : [
                                    Colors.green.shade400,
                                    Colors.green.shade600,
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: (isEditing ? Colors.orange : Colors.green)
                                  // ignore: deprecated_member_use
                                  .withOpacity(0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            final code = codeController.text.trim();
                            final name = nameController.text.trim();

                            if (code.isEmpty || name.isEmpty) {
                              _showErrorSnackBar('Kode dan nama wajib diisi.');
                              return;
                            }

                            if (isEditing) {
                              _updateCategory(category!.id, code, name);
                            } else {
                              _addCategory(code, name);
                            }

                            Navigator.of(dialogContext).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            padding: sizes.buttonPadding,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Simpan',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: sizes.buttonFontSize,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // DIALOG DELETE
  // ============================================================
  void _showDeleteConfirmDialog(BuildContext context, EventCategory category) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final sizes = AppSizes.of(dialogContext);
        final isMobileSmall = ResponsiveHelper.isMobileSmall(dialogContext);
        final isMobile =
            ResponsiveHelper.isMobile(dialogContext) || isMobileSmall;

        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 24,
            vertical: isMobile ? 18 : 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(sizes.radius + 6),
          ),
          elevation: 10,
          backgroundColor: Colors.white,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isMobile ? 560 : 420),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(sizes.cardPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red.shade600,
                      size: 32,
                    ),
                  ),
                  SizedBox(height: sizes.gapMd),
                  Text(
                    'Konfirmasi Hapus',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: sizes.h3,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: sizes.gapSm),
                  Container(
                    padding: EdgeInsets.all(sizes.cardPadding),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(sizes.radius),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Apakah Anda yakin ingin menghapus kategori ini?',
                          style: GoogleFonts.poppins(
                            fontSize: sizes.body,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: sizes.gapMd),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.category,
                                color: Colors.orange.shade600,
                                size: 20,
                              ),
                              SizedBox(width: sizes.gapSm),
                              Expanded(
                                child: Text(
                                  category.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange.shade800,
                                    fontSize: sizes.body,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: sizes.gapSm),
                        Text(
                          'Kode: ${category.code}',
                          style: GoogleFonts.poppins(
                            fontSize: sizes.caption,
                            color: Colors.grey.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: sizes.gapMd),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: sizes.gapSm,
                    runSpacing: sizes.gapSm,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Batal',
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.red.shade400, Colors.red.shade600],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              // ignore: deprecated_member_use
                              color: Colors.red.withOpacity(0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            _deleteCategory(category.id);
                            Navigator.of(dialogContext).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            padding: sizes.buttonPadding,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Hapus',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: sizes.buttonFontSize,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
