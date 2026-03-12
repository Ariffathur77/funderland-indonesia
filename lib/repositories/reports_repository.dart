import 'dart:typed_data';

import 'package:funderland_indonesia/api/api_client.dart';

class ReportsRepository {
  final ApiClient api;

  ReportsRepository({required this.api});

  /// Download sales report
  ///
  /// Query parameters:
  /// - type: daily|range (required)
  /// - date: yyyy-MM-dd (for daily)
  /// - start_date: yyyy-MM-dd (for range)
  /// - end_date: yyyy-MM-dd (for range)
  /// - format: pdf|excel
  /// - include_cashier: boolean
  /// - include_location: boolean
  /// - cashier_ids: comma-separated IDs (e.g., "1,2,3")
  /// - location_ids: comma-separated IDs (e.g., "1,2,3")
  Future<Uint8List> downloadSalesReport(Map<String, dynamic> params) async {
    return await api.getBytes('/reports/sales', queryParameters: params);
  }
}
