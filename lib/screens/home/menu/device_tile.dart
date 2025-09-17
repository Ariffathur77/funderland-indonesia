import 'package:flutter/material.dart';

class DeviceTile extends StatelessWidget {
  final bool isSelected;
  final VoidCallback onTap;

  const DeviceTile({super.key, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.devices, color: Colors.blue),
      title: const Text("Device"),
      selected: isSelected,
      selectedColor: Colors.white,
      selectedTileColor: Colors.orange,
      onTap: onTap,
    );
  }
}
