import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class GantiPasswordTile extends StatelessWidget {
  final bool isSelected;
  final VoidCallback onTap;

  const GantiPasswordTile({
    super.key,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: isSelected ? Colors.orange.shade100 : Colors.white,
        boxShadow: isSelected
            // ignore: deprecated_member_use
            ? [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 8)]
            // ignore: deprecated_member_use
            : [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 4)],
      ),
      child: ListTile(
        leading: Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected ? Colors.orange : Colors.blue.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.lock,
              color: isSelected ? Colors.white : Colors.blue,
              size: 20,
            ),
          ),
        ),
        title: const Text(
          "Ganti Password",
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        selected: isSelected,
        selectedColor: Colors.white,
        selectedTileColor: Colors.transparent,
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
