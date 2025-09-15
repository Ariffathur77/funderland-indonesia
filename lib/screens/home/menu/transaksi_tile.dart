import 'package:flutter/material.dart';

class TransaksiTile extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onSelect;

  const TransaksiTile({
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
          "Transaksi",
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
                  title: const Text("Penjualan Tiket"),
                  selected: selectedMenu == "Penjualan Tiket",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Penjualan Tiket"),
                ),
                ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.orange),
                  title: const Text("Riwayat Penjualan"),
                  selected: selectedMenu == "Riwayat Penjualan",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Riwayat Penjualan"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
