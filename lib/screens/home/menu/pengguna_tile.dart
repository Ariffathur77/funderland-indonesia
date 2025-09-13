import 'package:flutter/material.dart';

class PenggunaTile extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onSelect;

  const PenggunaTile({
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
          "Pengguna",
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
                  title: const Text("Level Akses"),
                  selected: selectedMenu == "Level Akses",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Level Akses"),
                ),
                ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.orange),
                  title: const Text("Hak Akses"),
                  selected: selectedMenu == "Hak Akses",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Hak Akses"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
