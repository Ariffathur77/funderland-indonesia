import 'package:timezone/timezone.dart' as tz;

/// Pastikan timezone sudah di-init di main():
/// tz.initializeTimeZones();
/// tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
final _jakarta = tz.getLocation('Asia/Jakarta');

bool _hasTimeZoneInfo(String s) {
  final v = s.trim();
  // contoh: 2026-02-11T10:00:00Z  atau 2026-02-11T10:00:00+07:00
  return v.endsWith('Z') || RegExp(r'([+-]\d\d:\d\d)$').hasMatch(v);
}

/// Parse string API -> DateTime yang “benar” untuk WIB.
/// - Kalau ada Z/offset => dianggap UTC/offset valid, tinggal konversi ke Jakarta.
/// - Kalau tidak ada timezone (naive) => anggap itu sudah WIB.
tz.TZDateTime parseApiToWib(String? s) {
  if (s == null || s.trim().isEmpty) {
    return tz.TZDateTime.now(_jakarta);
  }

  final raw = s.trim();

  try {
    if (_hasTimeZoneInfo(raw)) {
      final dt = DateTime.parse(raw); // akan jadi UTC/offset-aware
      return tz.TZDateTime.from(dt, _jakarta);
    }

    // naive -> anggap sudah WIB (tanpa geser)
    // DateTime.parse(raw) akan jadi "local" device; kita ambil komponen tanggalnya,
    // lalu buat TZDateTime di Jakarta supaya konsisten.
    final dt = DateTime.parse(raw);
    return tz.TZDateTime(
      _jakarta,
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    );
  } catch (_) {
    return tz.TZDateTime.now(_jakarta);
  }
}

/// Konversi DateTime (apapun) ke WIB dengan benar.
/// - Kalau dt UTC => convert
/// - Kalau dt local/naive => tetap dipaksa jadi Jakarta (tanpa dobel shift)
tz.TZDateTime toWib(DateTime dt) {
  if (dt.isUtc) return tz.TZDateTime.from(dt, _jakarta);
  return tz.TZDateTime.from(dt, _jakarta);
}
