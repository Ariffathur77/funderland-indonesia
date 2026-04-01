// lib/models/laporan_penjualan_model.dart
// ignore_for_file: file_names, deprecated_member_use, unused_element

/// Enum untuk tipe tanggal laporan (harian atau periode)
enum ReportDateType { daily, range }

/// Class untuk menyimpan informasi add-on
class _AddOnInfo {
  final int total;
  final String detail;

  const _AddOnInfo({required this.total, required this.detail});
}

/// Class untuk menyimpan baris detail transaksi
class DetailRow {
  final String group;
  final DateTime wibDateTime;
  final String eventName;
  final int utamaQty;
  final int pendampingQty;
  final int total;
  final int scanQty;
  final bool printed;

  const DetailRow({
    required this.group,
    required this.wibDateTime,
    required this.eventName,
    required this.utamaQty,
    required this.pendampingQty,
    required this.total,
    required this.scanQty,
    required this.printed,
  });
}

/// Params untuk generate PDF Full Isolate
class LaporanPdfParams {
  final List<Map<String, dynamic>> rawTransactions;
  final String cashierName;
  final String periodeText;
  final String eventText;
  final String exportDate;
  final String currencySymbol;
  final String currencyLocale;
  final bool filterByDate;
  final String startDateIso;
  final String endDateIso;
  final bool filterByCashier;
  final String cashierFilter;
  final bool filterByLocation;
  final String locationFilter;
  final bool isKasirLogin;
  final String kasirName;
  final String locationName;
  
  // Breakdown data
  final int totalTransactions;
  final int totalRevenue;
  final int totalAddonsRevenue;
  final Map<String, Map<String, int>> paymentBreakdown;
  final Map<String, Map<String, int>> statusBreakdown;
  final Map<String, Map<String, int>> addonsBreakdown;
  final Map<String, Map<String, int>> cashierBreakdown;

  LaporanPdfParams({
    required this.rawTransactions,
    required this.cashierName,
    required this.periodeText,
    required this.eventText,
    required this.exportDate,
    required this.currencySymbol,
    required this.currencyLocale,
    required this.filterByDate,
    required this.startDateIso,
    required this.endDateIso,
    required this.filterByCashier,
    required this.cashierFilter,
    required this.filterByLocation,
    required this.locationFilter,
    required this.isKasirLogin,
    required this.kasirName,
    required this.locationName,
    required this.totalTransactions,
    required this.totalRevenue,
    required this.totalAddonsRevenue,
    required this.paymentBreakdown,
    required this.statusBreakdown,
    required this.addonsBreakdown,
    required this.cashierBreakdown,
  });
}

/// Params untuk generate PDF method lama
class PdfGenerateParams {
  final List<Map<String, dynamic>> tunaiRows;
  final List<Map<String, dynamic>> nonTunaiRows;
  final List<Map<String, dynamic>> midtransRows;
  final String cashierName;
  final String periodeText;
  final String eventText;
  final String exportDate;
  final String currencySymbol;
  final String currencyLocale;

  PdfGenerateParams({
    required this.tunaiRows,
    required this.nonTunaiRows,
    required this.midtransRows,
    required this.cashierName,
    required this.periodeText,
    required this.eventText,
    required this.exportDate,
    required this.currencySymbol,
    required this.currencyLocale,
  });
}
