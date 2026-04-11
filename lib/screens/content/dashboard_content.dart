import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_bloc.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_event.dart';
import 'package:funderland_indonesia/bloc/dashboard/dashboard_state.dart';
import 'package:funderland_indonesia/models/dashboard.dart';
import 'package:funderland_indonesia/widgets/shimmer_widgets.dart';
import 'package:funderland_indonesia/widgets/app_responsive.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  DateTime? _lastPressedAt;

  // ✅ Ambil lokasi Asia/Jakarta sekali saja
  late final tz.Location _jakarta;

  @override
  void initState() {
    super.initState();
    _jakarta = tz.getLocation('Asia/Jakarta');
    context.read<DashboardBloc>().add(LoadDashboardData());
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);

    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    final double padX = sizes.cardPadding;
    final double padTop = sizes.gapMd;
    final double padBottom = sizes.gapLg;

    return WillPopScope(
      onWillPop: () async {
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
        return true;
      },
      child: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          // =========================
          // LOADING
          // =========================
          if (state is DashboardLoading || state is DashboardInitial) {
            return RefreshIndicator(
              onRefresh: () async =>
                  context.read<DashboardBloc>().add(LoadDashboardData()),
              color: Colors.orange.shade600,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: _bgWrapper(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(padX, padTop, padX, padBottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerWidgets.dashboardWelcomeHeaderShimmer(isMobile),
                        SizedBox(height: sizes.gapMd),
                        _summarySection(
                          context,
                          sizes: sizes,
                          isMobileSmall: isMobileSmall,
                          children: List.generate(4, (index) {
                            final colors = [
                              [Colors.orange.shade400, Colors.orange.shade600],
                              [Colors.blue.shade400, Colors.blue.shade600],
                              [Colors.purple.shade400, Colors.purple.shade600],
                              [Colors.green.shade400, Colors.green.shade600],
                            ][index];
                            return ShimmerWidgets.dashboardCardShimmer(colors);
                          }),
                        ),
                        SizedBox(height: sizes.gapLg),
                        ShimmerWidgets.chartSectionShimmer(isMobile),
                        SizedBox(height: sizes.gapLg),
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

          // =========================
          // LOADED
          // =========================
          if (state is DashboardLoaded) {
            final summary = state.summary;

            final currencyFormatter = NumberFormat.currency(
              locale: 'id_ID',
              symbol: 'Rp ',
              decimalDigits: 0,
            );

            final cards = [
              _dashboardCard(
                context,
                sizes: sizes,
                title: 'Pendapatan Hari Ini',
                value: currencyFormatter.format(summary.pendapatanHariIni ?? 0),
                icon: Icons.account_balance_wallet_rounded,
                colors: [Colors.orange.shade400, Colors.orange.shade600],
              ),
              _dashboardCard(
                context,
                sizes: sizes,
                title: 'Total Transaksi',
                value: '${summary.totalTransaksi ?? 0} Transaksi',
                icon: Icons.shopping_bag_rounded,
                colors: [Colors.blue.shade400, Colors.blue.shade600],
              ),
              _dashboardCard(
                context,
                sizes: sizes,
                title: 'Event Aktif',
                value: '${summary.eventAktif ?? 0} Event',
                icon: Icons.event_available_rounded,
                colors: [Colors.purple.shade400, Colors.purple.shade600],
              ),
              _dashboardCard(
                context,
                sizes: sizes,
                title: 'Pengguna',
                value: '${summary.totalPengguna ?? 0} User',
                icon: Icons.people_rounded,
                colors: [Colors.green.shade400, Colors.green.shade600],
              ),
            ];

            final grafikMingguan = summary.grafikMingguan;

            return RefreshIndicator(
              onRefresh: () async =>
                  context.read<DashboardBloc>().add(LoadDashboardData()),
              color: Colors.orange.shade600,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: _bgWrapper(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(padX, padTop, padX, padBottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildWelcomeHeader(context, sizes: sizes),
                        SizedBox(height: sizes.gapMd),

                        // ✅ summary anti overflow semua ukuran
                        _summarySection(
                          context,
                          sizes: sizes,
                          isMobileSmall: isMobileSmall,
                          children: cards,
                        ),

                        SizedBox(height: sizes.gapLg),

                        // ===== Chart Section
                        _sectionCard(
                          sizes: sizes,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionHeader(
                                context,
                                sizes: sizes,
                                icon: Icons.bar_chart_rounded,
                                colors: [
                                  Colors.orange.shade400,
                                  Colors.orange.shade600,
                                ],
                                title: 'Grafik Pendapatan Mingguan',
                                subtitle: grafikMingguan.isNotEmpty
                                    ? _getChartUnitLabel(grafikMingguan)
                                    : null,
                              ),
                              SizedBox(height: sizes.gapMd),
                              grafikMingguan.isEmpty
                                  ? _buildEmptyChart(context, sizes: sizes)
                                  : _buildChart(
                                      context,
                                      grafikMingguan,
                                      sizes: sizes,
                                    ),
                            ],
                          ),
                        ),

                        SizedBox(height: sizes.gapLg),

                        // ===== Recent Transactions
                        _sectionCard(
                          sizes: sizes,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionHeader(
                                context,
                                sizes: sizes,
                                icon: Icons.receipt_long_rounded,
                                colors: [
                                  Colors.blue.shade400,
                                  Colors.blue.shade600,
                                ],
                                title: 'Transaksi Terbaru',
                              ),
                              SizedBox(height: sizes.gapMd),
                              Builder(
                                builder: (_) {
                                  try {
                                    return Column(
                                      children: _buildLatestTransactions(
                                        summary.recentTransactions ?? [],
                                        currencyFormatter,
                                        sizes: sizes,
                                      ),
                                    );
                                  } catch (_) {
                                    return Center(
                                      child: Text(
                                        'Error memuat transaksi terbaru',
                                        style: GoogleFonts.poppins(
                                          fontSize: sizes.body,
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

          // =========================
          // ERROR
          // =========================
          if (state is DashboardFailure) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: ResponsiveHelper.isMobile(context) ? 48 : 64,
                      color: Colors.red.shade300,
                    ),
                    SizedBox(height: sizes.gapMd),
                    Text(
                      'Gagal memuat data',
                      style: GoogleFonts.poppins(
                        fontSize: sizes.h3,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: sizes.gapSm),
                    Text(
                      state.error,
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                        fontSize: sizes.caption,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: sizes.gapMd),
                    ElevatedButton.icon(
                      onPressed: () => context.read<DashboardBloc>().add(
                        LoadDashboardData(),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba Lagi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade600,
                        foregroundColor: Colors.white,
                        padding: sizes.buttonPadding,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(sizes.radius),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  // =============================================================
  // WRAPPERS
  // =============================================================
  Widget _bgWrapper({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.orange.shade50.withOpacity(0.3), Colors.white],
        ),
      ),
      child: child,
    );
  }

  // =============================================================
  // ✅ SUMMARY SECTION (GRID DI MOBILE, LIST DI MOBILE SMALL)
  // =============================================================
  Widget _summarySection(
    BuildContext context, {
    required AppSizes sizes,
    required bool isMobileSmall,
    required List<Widget> children,
  }) {
    if (isMobileSmall) {
      return Column(
        children: children
            .map(
              (w) => Padding(
                padding: EdgeInsets.only(bottom: sizes.gapMd),
                child: w,
              ),
            )
            .toList(),
      );
    }

    return _summaryGrid(context, sizes: sizes, children: children);
  }

  // =============================================================
  // GRID (untuk non mobileSmall)
  // =============================================================
  Widget _summaryGrid(
    BuildContext context, {
    required AppSizes sizes,
    required List<Widget> children,
  }) {
    final device = ResponsiveHelper.deviceSize(context);

    int crossAxisCount = sizes.gridColumn;

    double childAspectRatio;
    final double crossSpacing = sizes.gapSm;
    final double mainSpacing = sizes.gapMd;

    switch (device) {
      case DeviceSize.mobileSmall:
        childAspectRatio = 2.0;
        crossAxisCount = 1;
        break;
      case DeviceSize.mobile:
        childAspectRatio = 1.00;
        break;
      case DeviceSize.tablet:
        childAspectRatio = 1.25;
        break;
      case DeviceSize.desktop:
        childAspectRatio = 1.40;
        break;
    }

    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: crossSpacing,
        mainAxisSpacing: mainSpacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: children.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (_, i) => children[i],
    );
  }

  // =============================================================
  // SECTION CARD + HEADER
  // =============================================================
  Widget _sectionCard({required AppSizes sizes, required Widget child}) {
    return Container(
      padding: EdgeInsets.all(sizes.cardPadding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(sizes.radius + 4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required AppSizes sizes,
    required IconData icon,
    required List<Color> colors,
    required String title,
    String? subtitle,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;

        final double iconSize = (w * 0.030).clamp(16.0, 24.0).toDouble();
        final double padIcon = (w * 0.018).clamp(6.0, 10.0).toDouble();
        final double radiusIcon = (w * 0.018).clamp(10.0, 14.0).toDouble();

        final double titleFont = isMobile
            ? (isMobileSmall ? (sizes.h3 - 2) : sizes.h3)
            : (sizes.h3 + 3);

        final double subtitleFont = isMobileSmall
            ? (sizes.caption - 1)
            : sizes.caption;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(padIcon),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
                borderRadius: BorderRadius.circular(radiusIcon),
              ),
              child: Icon(icon, color: Colors.white, size: iconSize),
            ),
            SizedBox(width: sizes.gapSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: titleFont,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                      height: 1.15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: subtitleFont,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // =============================================================
  // ✅ WELCOME HEADER — JAM MENGGUNAKAN ASIA/JAKARTA
  // =============================================================
  Widget _buildWelcomeHeader(BuildContext context, {required AppSizes sizes}) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;

    // ✅ Gunakan timezone Asia/Jakarta, bukan DateTime.now()
    final nowJakarta = tz.TZDateTime.now(_jakarta);
    final hour = nowJakarta.hour;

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
        isMobileSmall ? (sizes.cardPadding - 2) : sizes.cardPadding,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade400, Colors.orange.shade600],
        ),
        borderRadius: BorderRadius.circular(sizes.radius + 4),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.shade300.withOpacity(0.5),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isMobileSmall ? 8.0 : 10.0),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(sizes.radius),
            ),
            child: Icon(
              greetingIcon,
              color: Colors.white,
              size: isMobileSmall ? 22.0 : 26.0,
            ),
          ),
          SizedBox(width: sizes.gapSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: GoogleFonts.poppins(
                    fontSize: isMobileSmall ? (sizes.body - 1) : sizes.body,
                    color: Colors.white.withOpacity(0.9),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Dashboard',
                  style: GoogleFonts.poppins(
                    fontSize: isMobileSmall ? (sizes.h2 - 6) : sizes.h2,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // ✅ SUMMARY CARD (AMAN DI GRID DAN LIST)
  // =============================================================
  Widget _dashboardCard(
    BuildContext context, {
    required AppSizes sizes,
    required String title,
    required String value,
    required IconData icon,
    required List<Color> colors,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double w = constraints.maxWidth;

        double _fs(double base, double min, double max) =>
            (w * base).clamp(min, max).toDouble();

        final double pad = _fs(0.055, 10.0, 16.0);

        final double titleSize = _fs(0.055, 10.0, 12.5);
        final double valueSize = _fs(0.070, 13.0, 17.5);

        final double iconSize = _fs(0.15, 16.0, 26.0);
        final double padIcon = _fs(0.060, 7.0, 11.0);
        final double iconRadius = _fs(0.055, 10.0, 16.0);

        final double orb = _fs(0.38, 72.0, 110.0);

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(sizes.radius + 6),
            boxShadow: [
              BoxShadow(
                color: colors.first.withOpacity(0.10),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -orb * 0.18,
                top: -orb * 0.18,
                child: Container(
                  width: orb,
                  height: orb,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: colors.map((c) => c.withOpacity(0.10)).toList(),
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.all(padIcon),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: colors),
                        borderRadius: BorderRadius.circular(iconRadius),
                        boxShadow: [
                          BoxShadow(
                            color: colors.first.withOpacity(0.30),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(icon, color: Colors.white, size: iconSize),
                    ),
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade600,
                        height: 1.10,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: GoogleFonts.poppins(
                            fontSize: valueSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                            height: 1.05,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =============================================================
  // EMPTY CHART
  // =============================================================
  Widget _buildEmptyChart(BuildContext context, {required AppSizes sizes}) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    return SizedBox(
      height: sizes.sectionImageHeight,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.insert_chart_outlined_rounded,
              size: isMobile ? 48.0 : 64.0,
              color: Colors.grey.shade300,
            ),
            SizedBox(height: sizes.gapSm),
            Text(
              'Data grafik belum tersedia',
              style: GoogleFonts.poppins(
                fontSize: sizes.body,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // CHART (ANTI OVERFLOW MOBILE SMALL)
  // =============================================================
  Widget _buildChart(
    BuildContext context,
    List grafikMingguan, {
    required AppSizes sizes,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    final double chartH = sizes.sectionImageHeight;

    return SizedBox(
      height: chartH,
      child: LayoutBuilder(
        builder: (_, constraints) {
          try {
            final double maxValue = grafikMingguan.isNotEmpty
                ? grafikMingguan
                      .map((e) => (e.value ?? 0.0).toDouble())
                      .reduce((a, b) => a > b ? a : b)
                : 0.0;

            double scaleFactor = 1.0;
            double displayMax = maxValue;

            if (maxValue >= 1000.0) {
              scaleFactor = 1000.0;
              displayMax = maxValue / 1000.0;
            }

            final double backgroundMax = (displayMax == 0.0)
                ? 1.0
                : (displayMax * 1.2);

            final double reservedLeft = isMobileSmall
                ? 44.0
                : (isMobile ? 54.0 : 70.0);

            final int n = math.max(1, grafikMingguan.length);
            final double availableW = math.max(
              0.0,
              constraints.maxWidth - reservedLeft - 18.0,
            );
            final double perBar = availableW / n;

            final double barWidth = (perBar * (isMobileSmall ? 0.55 : 0.45))
                .clamp(isMobileSmall ? 9.0 : 12.0, isMobileSmall ? 16.0 : 26.0)
                .toDouble();

            final double interval = displayMax > 10.0
                ? 2.0
                : (displayMax > 5.0 ? 1.0 : 0.5);

            final double labelFont = isMobileSmall
                ? 8.5
                : (isMobile ? 10.0 : 11.0);
            final double bottomFont = isMobileSmall ? 9.5 : 12.0;

            return BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: backgroundMax,
                barGroups: grafikMingguan.asMap().entries.map((entry) {
                  final double y =
                      ((entry.value.value ?? 0.0).toDouble()) / scaleFactor;

                  return makeGroupData(
                    entry.key,
                    y,
                    backgroundMax,
                    barWidth: barWidth,
                    radius: isMobileSmall ? 8.0 : 12.0,
                  );
                }).toList(),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: reservedLeft,
                      interval: interval,
                      getTitlesWidget: (v, _) {
                        final int amount =
                            (v *
                                    (scaleFactor == 1.0
                                        ? 1000000.0
                                        : 1000000000.0))
                                .toInt();

                        final String text = NumberFormat.currency(
                          locale: 'id_ID',
                          symbol: '',
                          decimalDigits: 0,
                        ).format(amount);

                        return Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              text,
                              style: GoogleFonts.poppins(
                                fontSize: labelFont,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: isMobileSmall ? 22.0 : 28.0,
                      getTitlesWidget: (v, _) {
                        final int i = v.toInt();
                        if (i < 0 || i >= grafikMingguan.length) {
                          return const SizedBox.shrink();
                        }
                        String label = (grafikMingguan[i].day ?? '').toString();
                        if (isMobileSmall && label.length > 3) {
                          label = label.substring(0, 3);
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text(
                            label,
                            style: GoogleFonts.poppins(
                              fontSize: bottomFont,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                        );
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
                    bottom: BorderSide(color: Colors.grey.shade300, width: 1.0),
                    left: BorderSide(color: Colors.grey.shade300, width: 1.0),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: interval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: Colors.grey.shade200,
                    strokeWidth: 1.0,
                    dashArray: [5, 5],
                  ),
                ),
              ),
            );
          } catch (_) {
            return Center(
              child: Text(
                'Error memuat grafik',
                style: GoogleFonts.poppins(
                  fontSize: sizes.body,
                  color: Colors.grey,
                ),
              ),
            );
          }
        },
      ),
    );
  }

  String _getChartUnitLabel(List grafikMingguan) {
    final double maxValue = grafikMingguan.isNotEmpty
        ? grafikMingguan
              .map((e) => (e.value ?? 0.0).toDouble())
              .reduce((a, b) => a > b ? a : b)
        : 0.0;

    return maxValue >= 1000.0 ? "Miliar Rupiah" : "Juta Rupiah";
  }

  // =============================================================
  // ✅ TRANSACTIONS — FORMAT TANGGAL PAKAI ASIA/JAKARTA
  // =============================================================
  List<Widget> _buildLatestTransactions(
    List<RecentTransaction> transactions,
    NumberFormat currencyFormatter, {
    required AppSizes sizes,
  }) {
    final device = ResponsiveHelper.deviceSize(context);
    final bool isMobileSmall = device == DeviceSize.mobileSmall;
    final bool isMobile = device == DeviceSize.mobile || isMobileSmall;

    if (transactions.isEmpty) {
      return [
        Center(
          child: Padding(
            padding: EdgeInsets.all(sizes.gapLg),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: isMobile ? 56.0 : 64.0,
                  color: Colors.grey.shade300,
                ),
                SizedBox(height: sizes.gapMd),
                Text(
                  'Belum ada transaksi terbaru',
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade600,
                    fontSize: sizes.body,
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

      final String orderId = transaction.orderId ?? 'Order ID tidak tersedia';

      final String eventName = (transaction.event?.name ?? '').trim();
      final String location = (transaction.location ?? '').trim();

      final String ticketText =
          '${transaction.ticketQuantity ?? 0} Tiket'
          '${(transaction.companionQuantity ?? 0) > 0 ? ' +${transaction.companionQuantity} Pendamping' : ''}';

      final String totalText = transaction.totalAmount != null
          ? currencyFormatter.format(transaction.totalAmount)
          : 'Total tidak tersedia';

      // ✅ Konversi waktu transaksi ke Asia/Jakarta
      String? formattedDate;
      if (transaction.createdAt != null) {
        final jakartaTime = tz.TZDateTime.from(
          transaction.createdAt!,
          _jakarta,
        );
        formattedDate = DateFormat(
          'dd MMM yyyy, HH:mm',
          'id_ID',
        ).format(jakartaTime);
      }

      return Container(
        margin: EdgeInsets.only(bottom: sizes.gapSm),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(sizes.radius + 2),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(sizes.radius + 2),
            onTap: () {},
            child: Padding(
              padding: EdgeInsets.all(sizes.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(isMobileSmall ? 8.0 : 10.0),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(sizes.radius),
                        ),
                        child: Icon(
                          statusIcon,
                          color: statusColor,
                          size: isMobileSmall ? 16.0 : 20.0,
                        ),
                      ),
                      SizedBox(width: sizes.gapSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              orderId,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: isMobileSmall ? 12.0 : 13.0,
                                color: Colors.grey.shade800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            // ✅ Tampilkan tanggal yang sudah dikonversi ke WIB
                            if (formattedDate != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                formattedDate,
                                style: GoogleFonts.poppins(
                                  fontSize: isMobileSmall ? 9.5 : 10.5,
                                  color: Colors.grey.shade600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobileSmall ? 8.0 : 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _getStatusText(transaction.status),
                          style: GoogleFonts.poppins(
                            fontSize: isMobileSmall ? 10.0 : 11.0,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (eventName.isNotEmpty || location.isNotEmpty) ...[
                    SizedBox(height: sizes.gapSm),
                    Container(
                      padding: EdgeInsets.all(isMobileSmall ? 8.0 : 10.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(sizes.radius),
                      ),
                      child: Column(
                        children: [
                          if (eventName.isNotEmpty)
                            Row(
                              children: [
                                Icon(
                                  Icons.event_rounded,
                                  size: 16,
                                  color: Colors.orange.shade600,
                                ),
                                SizedBox(width: sizes.gapSm),
                                Expanded(
                                  child: Text(
                                    eventName,
                                    style: GoogleFonts.poppins(
                                      fontSize: isMobileSmall ? 10.5 : 11.5,
                                      color: Colors.grey.shade700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          if (location.isNotEmpty) ...[
                            if (eventName.isNotEmpty)
                              SizedBox(height: sizes.gapSm),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 16,
                                  color: Colors.red.shade400,
                                ),
                                SizedBox(width: sizes.gapSm),
                                Expanded(
                                  child: Text(
                                    location,
                                    style: GoogleFonts.poppins(
                                      fontSize: isMobileSmall ? 10.5 : 11.5,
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

                  SizedBox(height: sizes.gapSm),

                  LayoutBuilder(
                    builder: (context, c) {
                      final bool narrow = c.maxWidth < 360;

                      final ticketBox = Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(sizes.radius),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.confirmation_number_rounded,
                              size: 16,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                ticketText,
                                style: GoogleFonts.poppins(
                                  fontSize: isMobileSmall ? 10.5 : 11.5,
                                  color: Colors.blue.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );

                      final price = Text(
                        totalText,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: isMobileSmall ? 13.0 : 14.0,
                          color: Colors.green.shade700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      );

                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ticketBox,
                            SizedBox(height: sizes.gapSm),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 220,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: price,
                                ),
                              ),
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.min(520.0, c.maxWidth * 0.68),
                                ),
                                child: ticketBox,
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          Align(
                            alignment: Alignment.centerRight,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 260),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: price,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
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

  // =============================================================
  // BAR GROUP
  // =============================================================
  BarChartGroupData makeGroupData(
    int x,
    double y,
    double backgroundMax, {
    required double barWidth,
    required double radius,
  }) {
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
          width: barWidth,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(radius),
            topRight: Radius.circular(radius),
          ),
          borderSide: BorderSide(color: Colors.orange.shade700, width: 2.0),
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
