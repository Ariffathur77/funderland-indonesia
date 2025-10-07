import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/models/dashboard_response.dart';

class DashboardRepository {
  final ApiClient _apiClient;
  DashboardRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<DashboardSummary> getDashboardSummary() async {
    try {
      // Get summary data
      print('🔍 DASHBOARD REQUEST: GET /dashboard/summary');
      final summaryResponse = await _apiClient.get('/dashboard/summary');
      print('📦 DASHBOARD RAW RESPONSE: $summaryResponse');

      final dashboardResponse = DashboardResponse.fromJson(summaryResponse);
      final summary = dashboardResponse.data;

      // Try to get recent transactions (optional - if endpoint doesn't exist, continue without it)
      try {
        final transactionsResponse = await _apiClient.get(
          '/dashboard/recent-transactions',
        );

        // Handle different response formats
        List<dynamic> transactionsData = [];

        if (transactionsResponse is List) {
          // Direct array response
          transactionsData = transactionsResponse;
        } else if (transactionsResponse is Map<String, dynamic>) {
          if (transactionsResponse.containsKey('data')) {
            final data = transactionsResponse['data'];
            if (data is List) {
              transactionsData = data;
            } else if (data is Map<String, dynamic> &&
                data.containsKey('transactions')) {
              final transactions = data['transactions'];
              if (transactions is List) {
                transactionsData = transactions;
              }
            }
          } else if (transactionsResponse.containsKey('transactions')) {
            final data = transactionsResponse['transactions'];
            if (data is List) {
              transactionsData = data;
            }
          }
        }

        if (transactionsData.isNotEmpty) {
          final transactions = transactionsData
              .map((e) {
                try {
                  final tx = e as Map<String, dynamic>;
                  // Check if this is the new transaction format with cashier data
                  if (tx.containsKey('cashier') && tx['cashier'] != null) {
                    // This is the new format, use it directly
                    return RecentTransaction.fromJson(tx);
                  } else {
                    // This is the old dashboard format, convert it
                    return RecentTransaction.fromJson(tx);
                  }
                } catch (error) {
                  return null;
                }
              })
              .where((e) => e != null)
              .cast<RecentTransaction>()
              .toList();

          return DashboardSummary(
            pendapatanHariIni: summary.pendapatanHariIni,
            totalTransaksi: summary.totalTransaksi,
            eventAktif: summary.eventAktif,
            totalPengguna: summary.totalPengguna,
            grafikMingguan: summary.grafikMingguan,
            recentTransactions: transactions,
          );
        }
      } catch (e) {
        // Recent transactions endpoint not available or failed - continue without it
      }

      // Return summary with empty transactions if endpoint not available
      return DashboardSummary(
        pendapatanHariIni: summary.pendapatanHariIni,
        totalTransaksi: summary.totalTransaksi,
        eventAktif: summary.eventAktif,
        totalPengguna: summary.totalPengguna,
        grafikMingguan: summary.grafikMingguan,
        recentTransactions: [],
      );
    } catch (e) {
      throw Exception('Gagal memuat data dashboard');
    }
  }
}
