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
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.teal.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.people, color: Colors.teal, size: 20),
        ),
        title: const Text(
          "Pengguna",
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
                  icon: Icons.admin_panel_settings,
                  title: "Level Akses",
                  isSelected: selectedMenu == "Level Akses",
                  onTap: () => onSelect("Level Akses"),
                ),
                _buildSubTile(
                  icon: Icons.security,
                  title: "Hak Akses",
                  isSelected: selectedMenu == "Hak Akses",
                  onTap: () => onSelect("Hak Akses"),
                ),
                _buildSubTile(
                  icon: Icons.lock,
                  title: "Ganti password",
                  isSelected: selectedMenu == "Ganti password",
                  onTap: () => onSelect("Ganti password"),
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
        color: isSelected ? Colors.teal.shade100 : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? Colors.teal : Colors.grey.shade600,
          size: 18,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.teal : Colors.black87,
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
