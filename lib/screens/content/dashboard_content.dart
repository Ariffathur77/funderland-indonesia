import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DashboardContent extends StatelessWidget {
  const DashboardContent({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 🔹 Kotak ringkasan dengan gradient
            LayoutBuilder(
              builder: (context, constraints) {
                // Tentukan kapan layout dianggap desktop, misalnya saat lebar > 900
                // Anda bisa sesuaikan angka ini
                bool isDesktop = constraints.maxWidth > 900;

                final cards = [
                  dashboardCard(
                    'Pendapatan Hari Ini',
                    'Rp 2.000.000',
                    Icons.attach_money,
                    [Colors.orange, Colors.deepOrange],
                  ),
                  dashboardCard(
                    'Total Transaksi',
                    '120 Transaksi',
                    Icons.shopping_cart,
                    [Colors.blue, Colors.lightBlueAccent],
                  ),
                  dashboardCard('Event Aktif', '5 Event', Icons.event, [
                    Colors.purple,
                    Colors.deepPurpleAccent,
                  ]),
                  dashboardCard('Pengguna', '320 User', Icons.people, [
                    Colors.green,
                    Colors.teal,
                  ]),
                ];

                // JIKA TAMPILAN DESKTOP: Gunakan Row + Expanded
                if (isDesktop) {
                  return Row(
                    children: cards.map((card) {
                      // Setiap kartu dibungkus Expanded agar meregang
                      return Expanded(
                        child: Padding(
                          // Beri jarak antar kartu
                          padding: const EdgeInsets.symmetric(horizontal: 8.0),
                          child: card,
                        ),
                      );
                    }).toList(),
                  );
                }
                // JIKA TAMPILAN MOBILE/TABLET: Gunakan Wrap seperti biasa
                else {
                  return Wrap(spacing: 16, runSpacing: 16, children: cards);
                }
              },
            ),

            const SizedBox(height: 20),

            // 🔹 Grafik pendapatan
            Text(
              "Grafik Pendapatan Mingguan",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 220,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  barGroups: [
                    makeGroupData(0, 2),
                    makeGroupData(1, 4),
                    makeGroupData(2, 3),
                    makeGroupData(3, 5),
                    makeGroupData(4, 1),
                    makeGroupData(5, 6),
                    makeGroupData(6, 4),
                  ],
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          const days = [
                            "Sen",
                            "Sel",
                            "Rab",
                            "Kam",
                            "Jum",
                            "Sab",
                            "Min",
                          ];
                          if (value.toInt() < days.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                days[value.toInt()],
                                style: const TextStyle(fontSize: 10),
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
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(show: true),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 🔹 Transaksi terbaru
            Text(
              "Transaksi Terbaru",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: const [
                  ListTile(
                    leading: Icon(Icons.receipt, color: Colors.orange),
                    title: Text("Order #1024 - Rp 150.000"),
                    subtitle: Text("13 Sep 2025, 10:30"),
                    trailing: Text(
                      "Selesai",
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Divider(),
                  ListTile(
                    leading: Icon(Icons.receipt, color: Colors.orange),
                    title: Text("Order #1023 - Rp 75.000"),
                    subtitle: Text("13 Sep 2025, 09:45"),
                    trailing: Text(
                      "Selesai",
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Divider(),
                  ListTile(
                    leading: Icon(Icons.receipt, color: Colors.orange),
                    title: Text("Order #1022 - Rp 200.000"),
                    subtitle: Text("12 Sep 2025, 20:15"),
                    trailing: Text(
                      "Pending",
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Divider(),
                  ListTile(
                    leading: Icon(Icons.receipt, color: Colors.orange),
                    title: Text("Order #1021 - Rp 90.000"),
                    subtitle: Text("12 Sep 2025, 19:10"),
                    trailing: Text(
                      "Batal",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 🔹 Widget card ringkasan dengan gradient + icon
  Widget dashboardCard(
    String title,
    String value,
    IconData icon,
    List<Color> colors,
  ) {
    return Container(
      height: 110,
      width: 160,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(20),
          bottomLeft: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withOpacity(0.4),
            blurRadius: 8,
            offset: const Offset(2, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 28, color: Colors.white),
          const SizedBox(height: 6),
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
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // 🔹 Helper bikin data batang grafik
  static BarChartGroupData makeGroupData(int x, double y) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: Colors.orange,
          width: 16,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }
}
