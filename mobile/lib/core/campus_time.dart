import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Kampüs saati (Europe/Istanbul). Akademik günler ve hatırlatıcı saatleri
/// saat dilimsiz "duvar saati" olarak `DateTime.utc` içinde taşınır; böylece
/// cihazın saat dilimi günü kaydırmaz ve gün farkları tam çıkar.
final tz.Location _istanbul = () {
  tz_data.initializeTimeZones();
  return tz.getLocation('Europe/Istanbul');
}();

/// Kampüsteki şu anki duvar saati.
DateTime campusNow() {
  final now = tz.TZDateTime.now(_istanbul);
  return DateTime.utc(now.year, now.month, now.day, now.hour, now.minute);
}

/// [value] gününün başlangıcı.
DateTime dayOf(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

/// Duvar saatinin karşılık geldiği gerçek an.
tz.TZDateTime campusInstant(DateTime wall) => tz.TZDateTime(
  _istanbul,
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
);
