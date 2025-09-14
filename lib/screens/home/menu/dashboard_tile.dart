import 'package:flutter/material.dart';

class DashboardTile extends StatelessWidget {
  final bool isSelected;
  final VoidCallback onTap;

  const DashboardTile({
    super.key,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.dashboard, color: Colors.blue),
      title: const Text("Dashboard"),
      selected: isSelected,
      selectedColor: Colors.white,
      selectedTileColor: Colors.orange,
      onTap: onTap,
    );
  }
}
