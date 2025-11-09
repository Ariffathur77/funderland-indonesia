import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class LaporanTile extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onSelect;

  const LaporanTile({
    super.key,
    required this.selectedMenu,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.purple.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.bar_chart, color: Colors.purple, size: 20),
          ),
        ),
        title: const Text(
          "Laporan",
          style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        trailing: const Icon(Icons.expand_more, color: Colors.black54),
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _buildSubTile(
                  icon: Icons.trending_up,
                  title: "Laporan Penjualan",
                  isSelected: selectedMenu == "Laporan Penjualan",
                  onTap: () => onSelect("Laporan Penjualan"),
                ),
                _buildSubTile(
                  icon: Icons.schedule,
                  title: "Laporan Per Shift",
                  isSelected: selectedMenu == "Laporan Per Shift",
                  onTap: () => onSelect("Laporan Per Shift"),
                ),
                _buildSubTile(
                  icon: Icons.summarize,
                  title: "Laporan Rekap",
                  isSelected: selectedMenu == "Laporan Rekap",
                  onTap: () => onSelect("Laporan Rekap"),
                ),
                _buildSubTile(
                  icon: Icons.person,
                  title: "Laporan Per Kasir",
                  isSelected: selectedMenu == "Laporan Per Kasir",
                  onTap: () => onSelect("Laporan Per Kasir"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubTile({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: isSelected ? Colors.purple.shade100 : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? Colors.purple : Colors.grey.shade600,
          size: 18,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.purple : Colors.black87,
          ),
        ),
        selected: isSelected,
        selectedColor: Colors.white,
        selectedTileColor: Colors.transparent,
        onTap: onTap,
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
