import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_event.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_state.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:responsive_builder/responsive_builder.dart';

class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  DateTime? _lastPressedAt;

  @override
  void initState() {
    super.initState();
    context.read<DashboardBloc>().add(LoadDashboardData());
  }

  @override
  Widget build(BuildContext context) {
    return ScreenTypeLayout.builder(
      mobile: (context) => _buildDashboardContent(context, isMobile: true),
      tablet: (context) => _buildDashboardContent(context, isTablet: true),
      desktop: (context) => _buildDashboardContent(context, isDesktop: true),
    );
  }

  Widget _buildDashboardContent(
    BuildContext context, {
    bool isMobile = false,
    bool isTablet = false,
    bool isDesktop = false,
  }) {
    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: () async {
        // Handle back button press
        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tekan sekali lagi untuk keluar'),
              duration: Duration(seconds: 2),
            ),
          );
          return false;
        }
        return true; // Exit the app
      },
      child: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          if (state is DashboardLoading || state is DashboardInitial) {
            return RefreshIndicator(
              onRefresh: () async =>
                  context.read<DashboardBloc>().add(LoadDashboardData()),
              color: Colors.orange.shade600,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.orange.shade50.withOpacity(0.3),
                        Colors.white,
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile
                          ? 16
                          : isTablet
                          ? 24
                          : 32,
                      isMobile ? 16 : 20,
                      isMobile
                          ? 16
                          : isTablet
                          ? 24
                          : 32,
                      isMobile ? 24 : 40,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Welcome Header Shimmer
                        ShimmerWidgets.dashboardWelcomeHeaderShimmer(isMobile),
                        SizedBox(height: isMobile ? 16 : 24),

                        // Summary Cards Shimmer
                        LayoutBuilder(
                          builder: (context, constraints) {
                            int crossAxisCount;
                            double childAspectRatio;

                            if (isMobile) {
                              crossAxisCount = 2;
                              childAspectRatio = 1.1;
                            } else if (isTablet) {
                              crossAxisCount = constraints.maxWidth > 600
                                  ? 4
                                  : 2;
                              childAspectRatio = constraints.maxWidth > 600
                                  ? 1.3
                                  : 1.2;
                            } else {
                              crossAxisCount = 4;
                              childAspectRatio = 1.4;
                            }

                            return GridView.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: isMobile ? 12 : 16,
                                    mainAxisSpacing: isMobile ? 12 : 16,
                                    childAspectRatio: childAspectRatio,
                                  ),
                              itemCount: 4,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemBuilder: (context, index) {
                                final colors = [
                                  [
                                    Colors.orange.shade400,
                                    Colors.orange.shade600,
                                  ],
                                  [Colors.blue.shade400, Colors.blue.shade600],
                                  [
                                    Colors.purple.shade400,
                                    Colors.purple.shade600,
                                  ],
                                  [
                                    Colors.green.shade400,
                                    Colors.green.shade600,
                                  ],
                                ][index];
                                return ShimmerWidgets.dashboardCardShimmer(
                                  colors,
                                );
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 32),

                        // Chart Section Shimmer
                        ShimmerWidgets.chartSectionShimmer(isMobile),
                        const SizedBox(height: 32),

                        // Recent Transactions Section Shimmer
                        ShimmerWidgets.recentTransactionsSectionShimmer(
                          isMobile,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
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
                Icons.account_balance_wallet_rounded,
                [Colors.orange.shade400, Colors.orange.shade600],
              ),
              dashboardCard(
                'Total Transaksi',
                '${summary.totalTransaksi ?? 0} Transaksi',
                Icons.shopping_bag_rounded,
                [Colors.blue.shade400, Colors.blue.shade600],
              ),
              dashboardCard(
                'Event Aktif',
                '${summary.eventAktif ?? 0} Event',
                Icons.event_available_rounded,
                [Colors.purple.shade400, Colors.purple.shade600],
              ),
              dashboardCard(
                'Pengguna',
                '${summary.totalPengguna ?? 0} User',
                Icons.people_rounded,
                [Colors.green.shade400, Colors.green.shade600],
              ),
            ];

            final grafikMingguan = summary.grafikMingguan;

            return RefreshIndicator(
              onRefresh: () async =>
                  context.read<DashboardBloc>().add(LoadDashboardData()),
              color: Colors.orange.shade600,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        // ignore: deprecated_member_use
                        Colors.orange.shade50.withOpacity(0.3),
                        Colors.white,
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile
                          ? 16
                          : isTablet
                          ? 24
                          : 32,
                      isMobile ? 16 : 20,
                      isMobile
                          ? 16
                          : isTablet
                          ? 24
                          : 32,
                      isMobile ? 24 : 40,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Welcome Header
                        _buildWelcomeHeader(
                          isMobile: isMobile,
                          isTablet: isTablet,
                          isDesktop: isDesktop,
                        ),
                        SizedBox(height: isMobile ? 16 : 24),

                        // Summary Cards
                        LayoutBuilder(
                          builder: (context, constraints) {
                            int crossAxisCount;
                            double childAspectRatio;

                            if (isMobile) {
                              crossAxisCount = 2;
                              childAspectRatio = 1.1;
                            } else if (isTablet) {
                              crossAxisCount = constraints.maxWidth > 600
                                  ? 4
                                  : 2;
                              childAspectRatio = constraints.maxWidth > 600
                                  ? 1.3
                                  : 1.2;
                            } else {
                              crossAxisCount = 4;
                              childAspectRatio = 1.4;
                            }

                            return GridView.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: isMobile ? 12 : 16,
                                    mainAxisSpacing: isMobile ? 12 : 16,
                                    childAspectRatio: childAspectRatio,
                                  ),
                              itemCount: cards.length,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemBuilder: (context, index) => cards[index],
                            );
                          },
                        ),
                        const SizedBox(height: 32),

                        // Chart Section
                        Container(
                          padding: EdgeInsets.all(isMobile ? 16 : 24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(
                              isMobile ? 16 : 20,
                            ),
                            boxShadow: [
                              BoxShadow(
                                // ignore: deprecated_member_use
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: isMobile ? 12 : 20,
                                offset: Offset(0, isMobile ? 4 : 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(isMobile ? 6 : 8),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.orange.shade400,
                                          Colors.orange.shade600,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        isMobile ? 8 : 10,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.bar_chart_rounded,
                                      color: Colors.white,
                                      size: isMobile ? 16 : 20,
                                    ),
                                  ),
                                  SizedBox(width: isMobile ? 8 : 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Grafik Pendapatan Mingguan',
                                          style: GoogleFonts.poppins(
                                            fontSize: isMobile ? 14 : 18,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey.shade800,
                                          ),
                                        ),
                                        if (grafikMingguan.isNotEmpty)
                                          Text(
                                            _getChartUnitLabel(grafikMingguan),
                                            style: GoogleFonts.poppins(
                                              fontSize: isMobile ? 10 : 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isMobile ? 16 : 24),

                              grafikMingguan.isEmpty
                                  ? _buildEmptyChart(isMobile: isMobile)
                                  : _buildChart(
                                      grafikMingguan,
                                      isMobile: isMobile,
                                      isTablet: isTablet,
                                    ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Recent Transactions
                        Container(
                          padding: EdgeInsets.all(isMobile ? 16 : 24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(
                              isMobile ? 16 : 20,
                            ),
                            boxShadow: [
                              BoxShadow(
                                // ignore: deprecated_member_use
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: isMobile ? 12 : 20,
                                offset: Offset(0, isMobile ? 4 : 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(isMobile ? 6 : 8),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.blue.shade400,
                                          Colors.blue.shade600,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        isMobile ? 8 : 10,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.receipt_long_rounded,
                                      color: Colors.white,
                                      size: isMobile ? 16 : 20,
                                    ),
                                  ),
                                  SizedBox(width: isMobile ? 8 : 12),
                                  Text(
                                    'Transaksi Terbaru',
                                    style: GoogleFonts.poppins(
                                      fontSize: isMobile ? 14 : 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isMobile ? 12 : 20),
                              Builder(
                                builder: (context) {
                                  try {
                                    if (summary.recentTransactions != null &&
                                        summary
                                            .recentTransactions!
                                            .isNotEmpty) {
                                      // ignore: unused_local_variable
                                      for (var tx
                                          in summary.recentTransactions!) {}
                                    }
                                    return Column(
                                      children: _buildLatestTransactions(
                                        summary.recentTransactions ?? [],
                                        currencyFormatter,
                                        isMobile: isMobile,
                                        isTablet: isTablet,
                                      ),
                                    );
                                  } catch (e) {
                                    return Center(
                                      child: Text(
                                        'Error memuat transaksi terbaru',
                                        style: GoogleFonts.poppins(
                                          color: Colors.grey,
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          if (state is DashboardFailure) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: isMobile ? 48 : 64,
                    color: Colors.red.shade300,
                  ),
                  SizedBox(height: isMobile ? 12 : 16),
                  Text(
                    'Gagal memuat data',
                    style: GoogleFonts.poppins(
                      fontSize: isMobile ? 16 : 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  SizedBox(height: isMobile ? 6 : 8),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 24 : 32,
                    ),
                    child: Text(
                      state.error,
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                        fontSize: isMobile ? 12 : 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  SizedBox(height: isMobile ? 16 : 24),
                  ElevatedButton.icon(
                    onPressed: () {
                      context.read<DashboardBloc>().add(LoadDashboardData());
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba Lagi'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade600,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 16 : 24,
                        vertical: isMobile ? 10 : 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildWelcomeHeader({
    bool isMobile = false,
    bool isTablet = false,
    bool isDesktop = false,
  }) {
    final hour = DateTime.now().hour;
    String greeting = 'Selamat Pagi';
    IconData greetingIcon = Icons.wb_sunny_rounded;

    if (hour >= 12 && hour < 15) {
      greeting = 'Selamat Siang';
      greetingIcon = Icons.wb_sunny_rounded;
    } else if (hour >= 15 && hour < 18) {
      greeting = 'Selamat Sore';
      greetingIcon = Icons.wb_twilight_rounded;
    } else if (hour >= 18 || hour < 4) {
      greeting = 'Selamat Malam';
      greetingIcon = Icons.nights_stay_rounded;
    }

    return Container(
      padding: EdgeInsets.all(
        isMobile
            ? 16
            : isTablet
            ? 20
            : 24,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade400, Colors.orange.shade600],
        ),
        borderRadius: BorderRadius.circular(isMobile ? 16 : 20),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.orange.shade300.withOpacity(0.5),
            blurRadius: isMobile ? 10 : 15,
            offset: Offset(0, isMobile ? 3 : 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 10 : 12),
            decoration: BoxDecoration(
              // ignore: deprecated_member_use
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
            ),
            child: Icon(
              greetingIcon,
              color: Colors.white,
              size: isMobile ? 24 : 32,
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: GoogleFonts.poppins(
                    fontSize: isMobile ? 14 : 16,
                    // ignore: deprecated_member_use
                    color: Colors.white.withOpacity(0.9),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: isMobile ? 2 : 4),
                Text(
                  'Dashboard',
                  style: GoogleFonts.poppins(
                    fontSize: isMobile
                        ? 18
                        : isTablet
                        ? 20
                        : 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: colors.first.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  // ignore: deprecated_member_use
                  colors: colors.map((c) => c.withOpacity(0.1)).toList(),
                ),
                shape: BoxShape.circle,
              ),
            ),
          ),

          ScreenTypeLayout.builder(
            mobile: (context) => Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: colors),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          // ignore: deprecated_member_use
                          color: colors.first.withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            tablet: (context) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: colors),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          // ignore: deprecated_member_use
                          color: colors.first.withOpacity(0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        value,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            desktop: (context) => Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: colors),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          // ignore: deprecated_member_use
                          color: colors.first.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChart({bool isMobile = false}) {
    return Container(
      height: isMobile ? 250 : 300,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.insert_chart_outlined_rounded,
            size: isMobile ? 48 : 64,
            color: Colors.grey.shade300,
          ),
          SizedBox(height: isMobile ? 12 : 16),
          Text(
            'Data grafik belum tersedia',
            style: GoogleFonts.poppins(
              fontSize: isMobile ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChart(
    List grafikMingguan, {
    bool isMobile = false,
    bool isTablet = false,
  }) {
    return SizedBox(
      height: isMobile ? 280 : 320,
      child: Builder(
        builder: (context) {
          try {
            final maxValue = grafikMingguan.isNotEmpty
                ? grafikMingguan
                      .map((e) => e.value ?? 0.0)
                      .reduce((a, b) => a > b ? a : b)
                : 0.0;

            double scaleFactor = 1.0;
            double displayMax = maxValue;

            if (maxValue >= 1000) {
              scaleFactor = 1000.0;
              displayMax = maxValue / 1000;
            }

            final backgroundMax = displayMax * 1.2;

            return BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: backgroundMax,
                barGroups: grafikMingguan.asMap().entries.map((entry) {
                  return makeGroupData(
                    entry.key,
                    (entry.value.value ?? 0.0) / scaleFactor,
                    backgroundMax,
                  );
                }).toList(),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 70,
                      interval: displayMax > 10
                          ? 2.0
                          : (displayMax > 5 ? 1.0 : 0.5),
                      getTitlesWidget: (v, m) {
                        final amount =
                            (v * (scaleFactor == 1.0 ? 1000000 : 1000000000))
                                .toInt();
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            NumberFormat.currency(
                              locale: 'id_ID',
                              symbol: '',
                              decimalDigits: 0,
                            ).format(amount),
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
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
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              grafikMingguan[v.toInt()].day,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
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
                    bottom: BorderSide(color: Colors.grey.shade300, width: 1),
                    left: BorderSide(color: Colors.grey.shade300, width: 1),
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
                      color: Colors.grey.shade200,
                      strokeWidth: 1,
                      dashArray: [5, 5],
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
    );
  }

  String _getChartUnitLabel(List grafikMingguan) {
    final maxValue = grafikMingguan.isNotEmpty
        ? grafikMingguan
              .map((e) => e.value ?? 0.0)
              .reduce((a, b) => a > b ? a : b)
        : 0.0;
    return maxValue >= 1000 ? "Miliar Rupiah" : "Juta Rupiah";
  }

  List<Widget> _buildLatestTransactions(
    List<RecentTransaction> transactions,
    NumberFormat currencyFormatter, {
    bool isMobile = false,
    bool isTablet = false,
  }) {
    if (transactions.isEmpty) {
      return [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 64,
                  color: Colors.grey.shade300,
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
      IconData statusIcon;

      switch (transaction.status?.toLowerCase()) {
        case 'success':
        case 'sukses':
        case 'paid':
        case 'completed':
          statusColor = Colors.green;
          statusIcon = Icons.check_circle_rounded;
          break;
        case 'pending':
        case 'process':
          statusColor = Colors.orange;
          statusIcon = Icons.hourglass_empty_rounded;
          break;
        case 'failed':
        case 'cancelled':
        case 'gagal':
          statusColor = Colors.red;
          statusIcon = Icons.cancel_rounded;
          break;
        default:
          statusColor = Colors.grey;
          statusIcon = Icons.info_outline_rounded;
      }

      return Container(
        margin: EdgeInsets.only(bottom: isMobile ? 8 : 12),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
            onTap: () {},
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          statusIcon,
                          color: statusColor,
                          size: isMobile ? 16 : 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.orderId ?? 'Order ID tidak tersedia',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: isMobile ? 12 : 14,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            SizedBox(height: isMobile ? 1 : 2),
                            if (transaction.createdAt != null)
                              Text(
                                DateFormat(
                                  'dd MMM yyyy, HH:mm',
                                  'id_ID',
                                ).format(transaction.createdAt!.toLocal()),
                                style: GoogleFonts.poppins(
                                  fontSize: isMobile ? 10 : 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 8 : 12,
                          vertical: isMobile ? 4 : 6,
                        ),
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _getStatusText(transaction.status),
                          style: GoogleFonts.poppins(
                            fontSize: isMobile ? 10 : 11,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (transaction.event?.name != null ||
                      transaction.location != null) ...[
                    SizedBox(height: isMobile ? 8 : 12),
                    Container(
                      padding: EdgeInsets.all(isMobile ? 8 : 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(isMobile ? 8 : 10),
                      ),
                      child: Column(
                        children: [
                          if (transaction.event?.name != null)
                            Row(
                              children: [
                                Icon(
                                  Icons.event_rounded,
                                  size: isMobile ? 14 : 16,
                                  color: Colors.orange.shade600,
                                ),
                                SizedBox(width: isMobile ? 6 : 8),
                                Expanded(
                                  child: Text(
                                    transaction.event!.name!.isNotEmpty
                                        ? transaction.event!.name!
                                        : 'Event tidak ditemukan',
                                    style: GoogleFonts.poppins(
                                      fontSize: isMobile ? 11 : 12,
                                      color: Colors.grey.shade700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          if (transaction.event?.name != null &&
                              transaction.location != null)
                            SizedBox(height: isMobile ? 6 : 8),
                          if (transaction.location != null)
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: isMobile ? 14 : 16,
                                  color: Colors.red.shade400,
                                ),
                                SizedBox(width: isMobile ? 6 : 8),
                                Expanded(
                                  child: Text(
                                    transaction.location!.isNotEmpty
                                        ? transaction.location!
                                        : 'Lokasi tidak ditemukan',
                                    style: GoogleFonts.poppins(
                                      fontSize: isMobile ? 11 : 12,
                                      color: Colors.grey.shade700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          // Customer info section
                          if (transaction.customerName != null ||
                              transaction.customerPhone != null) ...[
                            if (transaction.event?.name != null ||
                                transaction.location != null)
                              SizedBox(height: isMobile ? 6 : 8),
                            if (transaction.customerName != null)
                              Row(
                                children: [
                                  Icon(
                                    Icons.person_rounded,
                                    size: isMobile ? 14 : 16,
                                    color: Colors.blue.shade600,
                                  ),
                                  SizedBox(width: isMobile ? 6 : 8),
                                  Expanded(
                                    child: Text(
                                      transaction.customerName!.isNotEmpty
                                          ? transaction.customerName!
                                          : 'Customer tidak ditemukan',
                                      style: GoogleFonts.poppins(
                                        fontSize: isMobile ? 11 : 12,
                                        color: Colors.grey.shade700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            if (transaction.customerName != null &&
                                transaction.customerPhone != null)
                              SizedBox(height: isMobile ? 4 : 6),
                            if (transaction.customerPhone != null)
                              Row(
                                children: [
                                  Icon(
                                    Icons.phone_rounded,
                                    size: isMobile ? 14 : 16,
                                    color: Colors.green.shade600,
                                  ),
                                  SizedBox(width: isMobile ? 6 : 8),
                                  Expanded(
                                    child: Text(
                                      transaction.customerPhone!.isNotEmpty
                                          ? transaction.customerPhone!
                                          : 'No HP tidak tersedia',
                                      style: GoogleFonts.poppins(
                                        fontSize: isMobile ? 11 : 12,
                                        color: Colors.grey.shade700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  SizedBox(height: isMobile ? 8 : 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 8 : 12,
                            vertical: isMobile ? 4 : 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(
                              isMobile ? 6 : 8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.confirmation_number_rounded,
                                size: isMobile ? 14 : 16,
                                color: Colors.blue.shade700,
                              ),
                              SizedBox(width: isMobile ? 4 : 6),
                              Flexible(
                                child: Text(
                                  '${transaction.ticketQuantity ?? 0} Tiket${transaction.companionQuantity != null && transaction.companionQuantity! > 0 ? ' +${transaction.companionQuantity} Pendamping' : ''}',
                                  style: GoogleFonts.poppins(
                                    fontSize: isMobile ? 11 : 12,
                                    color: Colors.blue.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: isMobile ? 6 : 8),
                      Flexible(
                        child: Text(
                          transaction.totalAmount != null
                              ? currencyFormatter.format(
                                  transaction.totalAmount,
                                )
                              : 'Total tidak tersedia',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: isMobile ? 14 : 16,
                            color: Colors.green.shade700,
                          ),
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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
          width: 32,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
          ),
          borderSide: BorderSide(color: Colors.orange.shade700, width: 2),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: backgroundMax,
            color: Colors.grey.shade100,
          ),
        ),
      ],
    );
  }
}
