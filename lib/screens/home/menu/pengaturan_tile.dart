import 'package:flutter/material.dart';

class PengaturanTile extends StatelessWidget {
  final String selectedMenu;
  final Function(String) onSelect;
  final String? userRole;
  final bool isDisabled; // ✅ Untuk menonaktifkan menu

  const PengaturanTile({
    super.key,
    required this.selectedMenu,
    required this.onSelect,
    this.userRole,
    this.isDisabled = false, // Default: tidak dinonaktifkan
  });

  bool get _isKasir => (userRole ?? '').toLowerCase().trim() == 'kasir';

  @override
  Widget build(BuildContext context) {
    // ✅ Jika dinonaktifkan, tampilkan dalam keadaan disabled (warna abu-abu)
    final bool isDisabledHere = isDisabled || _isKasir;
    
    // Untuk kasir: Pengaturan punya submenu (Pengaturan, Ganti password, Term & Condition)
    if (_isKasir) {
      final bool isPengaturanSelected = selectedMenu == "Pengaturan";
      final bool isGantiPasswordSelected = selectedMenu == "Ganti password";
      final bool isTermSelected = selectedMenu == "Term & Condition";
      final bool isAnySelected =
          isPengaturanSelected || isGantiPasswordSelected || isTermSelected;

      return Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDisabledHere 
                  ? Colors.grey.shade300 
                  : (isAnySelected ? Colors.orange : Colors.blue.shade100),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.settings,
              color: isDisabledHere 
                  ? Colors.grey.shade600 
                  : (isAnySelected ? Colors.white : Colors.blue),
              size: 20,
            ),
          ),
          title: Text(
            "Pengaturan",
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isDisabledHere ? Colors.grey.shade500 : Colors.black87,
            ),
          ),
          trailing: Icon(Icons.expand_more, color: isDisabledHere ? Colors.grey.shade400 : Colors.black54),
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
                    icon: Icons.settings,
                    title: "Pengaturan",
                    isSelected: isPengaturanSelected,
                    onTap: isDisabledHere ? null : () => onSelect("Pengaturan"),
                    isDisabled: isDisabledHere,
                  ),
                  _buildSubTile(
                    icon: Icons.lock,
                    title: "Ganti password",
                    isSelected: isGantiPasswordSelected,
                    onTap: isDisabledHere ? null : () => onSelect("Ganti password"),
                    isDisabled: isDisabledHere,
                  ),
                  _buildSubTile(
                    icon: Icons.description,
                    title: "Term & Condition",
                    isSelected: isTermSelected,
                    onTap: isDisabledHere ? null : () => onSelect("Term & Condition"),
                    isDisabled: isDisabledHere,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Untuk non-kasir: Pengaturan adalah menu biasa (tanpa submenu)
    final bool isSelected = selectedMenu == "Pengaturan";
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: isDisabledHere 
            ? Colors.grey.shade200 
            : (isSelected ? Colors.orange.shade100 : Colors.white),
        boxShadow: isSelected && !isDisabledHere
            // ignore: deprecated_member_use
            ? [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 8)]
            // ignore: deprecated_member_use
            : [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 4)],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isDisabledHere 
                ? Colors.grey.shade300 
                : (isSelected ? Colors.orange : Colors.blue.shade100),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.settings,
            color: isDisabledHere 
                ? Colors.grey.shade600 
                : (isSelected ? Colors.white : Colors.blue),
            size: 20,
          ),
        ),
        title: Text(
          "Pengaturan",
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: isDisabledHere ? Colors.grey.shade500 : null,
          ),
        ),
        selected: isSelected && !isDisabledHere,
        selectedColor: Colors.white,
        selectedTileColor: Colors.transparent,
        onTap: isDisabledHere ? null : () => onSelect("Pengaturan"),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildSubTile({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback? onTap,
    bool isDisabled = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: isDisabled ? Colors.grey.shade100 : (isSelected ? Colors.orange.shade100 : Colors.transparent),
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isDisabled ? Colors.grey.shade400 : (isSelected ? Colors.orange : Colors.grey.shade600),
          size: 18,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: isDisabled ? Colors.grey.shade400 : (isSelected ? Colors.orange : Colors.black87),
          ),
        ),
        selected: isSelected && !isDisabled,
        selectedColor: Colors.white,
        selectedTileColor: Colors.transparent,
        onTap: onTap,
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
