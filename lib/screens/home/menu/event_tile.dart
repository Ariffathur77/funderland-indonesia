import 'package:flutter/material.dart';

class EventTile extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onSelect;

  const EventTile({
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
          "Event",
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
                  title: const Text("Kategori Event"),
                  selected: selectedMenu == "Kategori Event",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Kategori Event"),
                ),
                ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.orange),
                  title: const Text("Lokasi Event"),
                  selected: selectedMenu == "Lokasi Event",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Lokasi Event"),
                ),
                ListTile(
                  leading: const Icon(Icons.list, color: Colors.orange),
                  title: const Text("Management Event"),
                  selected: selectedMenu == "Management Event",
                  selectedColor: Colors.white,
                  selectedTileColor: Colors.orange,
                  onTap: () => onSelect("Management Event"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
