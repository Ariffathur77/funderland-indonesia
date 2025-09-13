import 'package:flutter/material.dart';

class LogoutTile extends StatelessWidget {
  final VoidCallback onTap;

  const LogoutTile({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.dashboard, color: Colors.blue),
      title: const Text("Logout"),
      selectedColor: Colors.white,
      selectedTileColor: Colors.orange,
      onTap: onTap,
    );
  }
}
