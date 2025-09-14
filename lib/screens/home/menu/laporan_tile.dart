import 'package:flutter/material.dart';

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
        leading: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.event, color: Colors.orange),
        ),
        title: const Text(
          "Laporan",
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        trailing: const Icon(Icons.expand_more, color: Colors.black54),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.grid_view, color: Colors.orange),
                  title: const Text("Laporan Penjualan"),
                  selected: selectedMenu == "Laporan Penjualan",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Laporan Penjualan"),
                ),
                ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.orange),
                  title: const Text("Laporan Per Shift"),
                  selected: selectedMenu == "Laporan Per Shift",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Laporan Per Shift"),
                ),
                ListTile(
                  leading: const Icon(Icons.list, color: Colors.orange),
                  title: const Text("Laporan Rekap"),
                  selected: selectedMenu == "Laporan Rekap",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Laporan Rekap"),
                ),
                ListTile(
                  leading: const Icon(Icons.list, color: Colors.orange),
                  title: const Text("Laporan Per Kasir"),
                  selected: selectedMenu == "Laporan Per Kasir",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Laporan Per Kasir"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
