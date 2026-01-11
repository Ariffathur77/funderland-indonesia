import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class TzHelper {
  static bool _inited = false;

  static void ensureInited() {
    if (_inited) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    _inited = true;
  }

  static tz.Location jakarta() {
    ensureInited();
    return tz.getLocation('Asia/Jakarta');
  }

  /// Convert DateTime dari API jadi WIB
  /// - kalau dt.isUtc => ok
  /// - kalau dt bukan UTC => anggap itu UTC (kasus string tanpa Z dari server)
  static tz.TZDateTime toWib(DateTime dt) {
    ensureInited();
    final loc = jakarta();

    final DateTime utc = dt.isUtc
        ? dt
        : DateTime.utc(
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
            dt.millisecond,
            dt.microsecond,
          );

    return tz.TZDateTime.from(utc, loc);
  }
}
