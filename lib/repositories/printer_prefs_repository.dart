import 'package:shared_preferences/shared_preferences.dart';

class PrinterPrefsRepository {
  static const _kPrinterName = 'printer_selected_name';

  Future<String?> getSelectedPrinterName() async {
    final sp = await SharedPreferences.getInstance();
    final v = sp.getString(_kPrinterName);
    if (v == null || v.trim().isEmpty) return null;
    return v;
  }

  Future<void> setSelectedPrinterName(String name) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kPrinterName, name);
  }

  Future<void> clearSelectedPrinter() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kPrinterName);
  }
}