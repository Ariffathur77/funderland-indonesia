import 'package:shared_preferences/shared_preferences.dart';

class SessionTime {
  static const _kCustomerLastLoginMs = 'customer_last_login_ms';
  static const _kAdminLastLoginMs = 'admin_last_login_ms';

  static Future<void> setCustomerLastLoginNow() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(
      _kCustomerLastLoginMs,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  static Future<DateTime?> getCustomerLastLogin() async {
    final sp = await SharedPreferences.getInstance();
    final ms = sp.getInt(_kCustomerLastLoginMs);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static Future<void> clearCustomerLastLogin() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kCustomerLastLoginMs);
  }

  // Kalau kamu juga mau untuk admin (jual tiket)
  static Future<void> setAdminLastLoginNow() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_kAdminLastLoginMs, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<DateTime?> getAdminLastLogin() async {
    final sp = await SharedPreferences.getInstance();
    final ms = sp.getInt(_kAdminLastLoginMs);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static Future<void> clearAdminLastLogin() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kAdminLastLoginMs);
  }

  static bool isFresh(
    DateTime? lastLogin, {
    Duration maxAge = const Duration(days: 1),
  }) {
    if (lastLogin == null) return false;
    final diff = DateTime.now().difference(lastLogin);
    return diff >= Duration.zero && diff <= maxAge;
  }
}
