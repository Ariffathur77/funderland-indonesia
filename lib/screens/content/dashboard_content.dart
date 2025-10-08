import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_event.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_state.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  @override
  void initState() {
    super.initState();
    context.read<DashboardBloc>().add(LoadDashboardData());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        if (state is DashboardLoading || state is DashboardInitial) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is DashboardLoaded) {
          final summary = state.summary;
          final currencyFormatter = NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          );

          final cards = [
            dashboardCard(
              'Pendapatan Hari Ini',
              currencyFormatter.format(summary.pendapatanHariIni ?? 0),
              Icons.attach_money,
              [Colors.orange, Colors.deepOrange],
            ),
            dashboardCard(
              'Total Transaksi',
              '${summary.totalTransaksi ?? 0} Transaksi',
              Icons.shopping_cart,
              [Colors.blue, Colors.lightBlueAccent],
            ),
            dashboardCard(
              'Event Aktif',
              '${summary.eventAktif ?? 0} Event',
              Icons.event,
              [Colors.purple, Colors.deepPurpleAccent],
            ),
            dashboardCard(
              'Pengguna',
              '${summary.totalPengguna ?? 0} User',
              Icons.people,
              [Colors.green, Colors.teal],
            ),
          ];

          // Ensure grafikMingguan is not null and has data
          final grafikMingguan = summary.grafikMingguan ?? [];
          if (grafikMingguan.isEmpty) {
            // If no chart data, show a message instead of chart
            return RefreshIndicator(
              onRefresh: () async =>
                  context.read<DashboardBloc>().add(LoadDashboardData()),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        bool isDesktop = constraints.maxWidth > 900;
                        return GridView.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: isDesktop ? 4 : 2,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                childAspectRatio: isDesktop ? 1.8 : 1.5,
                              ),
                          itemCount: cards.length,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, index) => cards[index],
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Text(
                        'Data grafik belum tersedia',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async =>
                context.read<DashboardBloc>().add(LoadDashboardData()),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      bool isDesktop = constraints.maxWidth > 900;
                      return GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktop ? 4 : 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: isDesktop ? 1.8 : 1.5,
                        ),
                        itemCount: cards.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemBuilder: (context, index) => cards[index],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Builder(
                    builder: (context) {
                      // Calculate max value to determine unit
                      final maxValue = grafikMingguan.isNotEmpty
                          ? grafikMingguan
                                .map((e) => e.value)
                                .reduce((a, b) => a > b ? a : b)
                          : 0.0;
                      final unitLabel = maxValue >= 1000
                          ? "Miliar Rupiah"
                          : "Juta Rupiah";

                      return Text(
                        "Grafik Pendapatan Mingguan ($unitLabel)",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 320, // Increased height for better scaling
                    padding: const EdgeInsets.fromLTRB(16, 20, 20, 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                      border: Border.all(color: Colors.grey.shade100, width: 1),
                    ),
                    child: Builder(
                      builder: (context) {
                        try {
                          // Calculate max value for dynamic background scale
                          final maxValue = grafikMingguan.isNotEmpty
                              ? grafikMingguan
                                    .map((e) => e.value)
                                    .reduce((a, b) => a > b ? a : b)
                              : 0.0;

                          // Dynamic scaling based on max value
                          double scaleFactor = 1.0;
                          double displayMax = maxValue;

                          if (maxValue >= 1000) {
                            // If over 1 billion rupiah
                            scaleFactor = 1000.0;
                            displayMax = maxValue / 1000;
                          }

                          final backgroundMax = displayMax * 1.2; // 20% buffer

                          return BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              maxY:
                                  backgroundMax, // Set max Y for better scaling
                              barGroups: grafikMingguan.asMap().entries.map((
                                entry,
                              ) {
                                return makeGroupData(
                                  entry.key,
                                  entry.value.value /
                                      scaleFactor, // Scale the value
                                  backgroundMax,
                                );
                              }).toList(),
                              titlesData: FlTitlesData(
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 70, // More space for labels
                                    interval: displayMax > 10
                                        ? 2.0
                                        : (displayMax > 5
                                              ? 1.0
                                              : 0.5), // Dynamic interval
                                    getTitlesWidget: (v, m) {
                                      final amount =
                                          (v *
                                                  (scaleFactor == 1.0
                                                      ? 1000000
                                                      : 1000000000))
                                              .toInt();
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: Text(
                                          NumberFormat.currency(
                                            locale: 'id_ID',
                                            symbol: '',
                                            decimalDigits: 0,
                                          ).format(amount),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (v, m) {
                                      if (v.toInt() < grafikMingguan.length) {
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            grafikMingguan[v.toInt()].day,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.grey[800],
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                              ),
                              borderData: FlBorderData(
                                show: true,
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey[300]!,
                                    width: 1,
                                  ),
                                  left: BorderSide(
                                    color: Colors.grey[300]!,
                                    width: 1,
                                  ),
                                ),
                              ),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                horizontalInterval: displayMax > 10
                                    ? 2.0
                                    : (displayMax > 5 ? 1.0 : 0.5),
                                getDrawingHorizontalLine: (value) {
                                  return FlLine(
                                    color: Colors.grey[200],
                                    strokeWidth: 1,
                                    dashArray: [5, 5], // Dashed lines
                                  );
                                },
                              ),
                            ),
                          );
                        } catch (e) {
                          return Center(
                            child: Text(
                              'Error memuat grafik',
                              style: GoogleFonts.poppins(color: Colors.grey),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "Transaksi Terbaru",
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Builder(
                      builder: (context) {
                        try {
                          print(
                            'Dashboard: Building recent transactions, count: ${summary.recentTransactions?.length ?? 0}',
                          );
                          if (summary.recentTransactions != null &&
                              summary.recentTransactions!.isNotEmpty) {
                            summary.recentTransactions!.forEach((tx) {
                              print(
                                'Dashboard: Transaction ${tx.orderId} - Date: ${tx.createdAt}',
                              );
                            });
                          }
                          return Column(
                            children: _buildLatestTransactions(
                              summary.recentTransactions ?? [],
                            ),
                          );
                        } catch (e) {
                          print(
                            'Dashboard: Error building recent transactions: $e',
                          );
                          return Center(
                            child: Text(
                              'Error memuat transaksi terbaru',
                              style: GoogleFonts.poppins(color: Colors.grey),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (state is DashboardFailure) {
          return Center(child: Text('Gagal memuat data: ${state.error}'));
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget dashboardCard(
    String title,
    String value,
    IconData icon,
    List<Color> colors,
  ) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.first.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 28, color: Colors.white),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLatestTransactions(List<RecentTransaction> transactions) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    if (transactions.isEmpty) {
      return [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 48,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'Belum ada transaksi terbaru',
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    return transactions.map((transaction) {
      Color statusColor;
      switch (transaction.status?.toLowerCase()) {
        case 'success':
        case 'sukses':
        case 'paid':
        case 'completed':
          statusColor = Colors.green;
          break;
        case 'pending':
        case 'process':
          statusColor = Colors.orange;
          break;
        case 'failed':
        case 'cancelled':
        case 'gagal':
          statusColor = Colors.red;
          break;
        default:
          statusColor = Colors.grey;
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row with order ID and status
            Row(
              children: [
                Expanded(
                  child: Text(
                    transaction.orderId ?? 'N/A',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _getStatusText(transaction.status),
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: statusColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Event name and location
            if (transaction.event?.name != null) ...[
              Row(
                children: [
                  Icon(Icons.event, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      transaction.event!.name!,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            // Location
            if (transaction.location != null) ...[
              Row(
                children: [
                  Icon(
                    Icons.location_on,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    transaction.location!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            // Date and ticket info - Use Column for better overflow handling
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date row
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Builder(
                      builder: (context) {
                        String formattedDate = 'N/A';
                        if (transaction.createdAt != null) {
                          // Ensure the DateTime is in Jakarta timezone (+07:00)
                          final jakartaTime = transaction.createdAt!.toLocal();
                          formattedDate = DateFormat(
                            'dd MMM yyyy, HH:mm',
                            'id_ID',
                          ).format(jakartaTime);
                          print(
                            'Dashboard: Transaction ${transaction.orderId} - Raw UTC: ${transaction.createdAt} - Jakarta Time: $jakartaTime - Display: $formattedDate',
                          );
                        }
                        return Flexible(
                          child: Text(
                            formattedDate,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Ticket info row
                Row(
                  children: [
                    Icon(
                      Icons.confirmation_number,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${transaction.ticketQuantity ?? 0} Tiket${transaction.companionQuantity != null && transaction.companionQuantity! > 0 ? ' + ${transaction.companionQuantity} Pendamping' : ''}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Total amount
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                transaction.totalAmount != null
                    ? currencyFormatter.format(transaction.totalAmount)
                    : 'N/A',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.green.shade700,
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  String _getStatusText(String? status) {
    if (status == null) return 'N/A';
    switch (status.toLowerCase()) {
      case 'success':
      case 'sukses':
      case 'paid':
      case 'completed':
        return 'Berhasil';
      case 'pending':
      case 'process':
        return 'Diproses';
      case 'failed':
      case 'cancelled':
      case 'gagal':
        return 'Gagal';
      default:
        return status;
    }
  }

  BarChartGroupData makeGroupData(int x, double y, double backgroundMax) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          gradient: LinearGradient(
            colors: [
              Colors.orange.shade400,
              Colors.orange.shade600,
              Colors.deepOrange.shade500,
            ],
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            stops: const [0.0, 0.7, 1.0],
          ),
          width: 32, // Wider bars for better visibility
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
          ),
          borderSide: BorderSide(color: Colors.orange.shade700, width: 2),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: backgroundMax,
            color: Colors.grey.shade50,
          ),
        ),
      ],
    );
  }
}
