import 'package:anku_app/features/reminders/reminder_models.dart';
import 'package:anku_app/features/reminders/reminder_notifications.dart';
import 'package:anku_app/features/reminders/reminder_storage.dart';

class MemoryReminderStorage implements ReminderStorage {
  MemoryReminderStorage([this.items = const []]);

  List<Reminder> items;

  @override
  Future<List<Reminder>> read() async => items;

  @override
  Future<void> write(List<Reminder> reminders) async => items = reminders;
}

/// Kurulan bildirimleri numarasına göre tutar.
class FakeReminderNotifications implements ReminderNotifications {
  final scheduled = <int, Reminder>{};
  bool allowed = true;
  bool failSchedule = false;

  @override
  Future<void> schedule(Reminder reminder) async {
    // Eklenti geçmiş zaman için Exception değil ArgumentError fırlatır
    if (failSchedule) throw ArgumentError('alarm kurulamadı');
    scheduled[reminder.id] = reminder;
  }

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> listenOpened(void Function() onOpened) async {}
}

Map<String, Object?> calendarJson(
  int id,
  String title,
  String start,
  String end, {
  String term = 'Fall',
  String year = '2026-2027',
}) => {
  'id': id,
  'academicYear': year,
  'scope': 'Ön lisans ve lisans (genel takvim)',
  'term': term,
  'title': title,
  'description': null,
  'startDate': start,
  'endDate': end,
  'sourceName': 'Ankara Üniversitesi Öğrenci İşleri',
  'sourceUrl': 'https://oidb.ankara.edu.tr/takvim.pdf',
  'sourcePage': 1,
  'uniqueKey': 'K$id',
  'retrievedAt': '2026-11-15T12:00:00Z',
  'isManual': false,
};
