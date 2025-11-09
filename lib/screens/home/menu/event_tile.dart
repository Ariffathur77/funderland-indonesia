import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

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
        leading: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.event_note, color: Colors.orange, size: 20),
          ),
        ),
        title: const Text(
          "Event",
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
                  icon: Icons.category,
                  title: "Kategori Event",
                  isSelected: selectedMenu == "Kategori Event",
                  onTap: () => onSelect("Kategori Event"),
                ),
                _buildSubTile(
                  icon: Icons.location_on,
                  title: "Lokasi Event",
                  isSelected: selectedMenu == "Lokasi Event",
                  onTap: () => onSelect("Lokasi Event"),
                ),
                _buildSubTile(
                  icon: Icons.event_available,
                  title: "Management Event",
                  isSelected: selectedMenu == "Management Event",
                  onTap: () => onSelect("Management Event"),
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
        color: isSelected ? Colors.orange.shade100 : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? Colors.orange : Colors.grey.shade600,
          size: 18,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.orange : Colors.black87,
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
