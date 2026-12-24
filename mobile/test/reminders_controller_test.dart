import 'package:anku_app/core/campus_time.dart';
import 'package:anku_app/features/calendar/calendar_models.dart';
import 'package:anku_app/features/reminders/reminder_models.dart';
import 'package:anku_app/features/reminders/reminder_notifications.dart';
import 'package:anku_app/features/reminders/reminder_storage.dart';
import 'package:anku_app/features/reminders/reminders_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'week6_helpers.dart';

CalendarEntry _entry(int id, String title, DateTime start, {DateTime? end}) =>
    CalendarEntry(
      id: id,
      academicYear: '2026-2027',
      scope: 'genel',
      term: CalendarTerm.fall,
      title: title,
      startDate: start,
      endDate: end ?? start,
    );

AcademicCalendar _calendar(List<CalendarEntry> entries) =>
    AcademicCalendar(academicYear: '2026-2027', entries: entries);

void main() {
  final today = dayOf(campusNow());
  final start = today.add(const Duration(days: 20));
  final at = start.subtract(const Duration(hours: 15));

  late MemoryReminderStorage storage;
  late FakeReminderNotifications notifications;
  late ProviderContainer container;
  late RemindersController controller;

  setUp(() {
    storage = MemoryReminderStorage();
    notifications = FakeReminderNotifications();
    container = ProviderContainer(
      overrides: [
        reminderStorageProvider.overrideWithValue(storage),
        reminderNotificationsProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    controller = container.read(remindersProvider.notifier);
  });

  Future<void> saveFor(CalendarEntry entry) => controller.save(
    title: entry.title,
    at: at,
    source: ReminderSource.fromEntry(entry),
  );

  test('ekleme, düzenleme ve silme bildirimle birlikte yürür', () async {
    await Future.wait([
      controller.save(title: ' Vize ', at: at),
      controller.save(title: 'Ödev', at: at.subtract(const Duration(days: 1))),
    ]);
    expect(storage.items.map((r) => r.title), ['Ödev', 'Vize']);
    expect(notifications.scheduled.keys, unorderedEquals([1, 2]));

    await controller.save(id: 1, title: 'Final', at: at);
    expect(storage.items, hasLength(2));
    expect(notifications.scheduled[1]!.title, 'Final');

    await controller.delete(1);
    expect(storage.items.single.title, 'Ödev');
    expect(notifications.scheduled.keys, [2]);
  });

  test('bildirim kurulamazsa hatırlatıcı kaydedilmez', () async {
    notifications.failSchedule = true;
    await expectLater(
      controller.save(title: 'Vize', at: at),
      throwsArgumentError,
    );
    expect(storage.items, isEmpty);

    // Hata sonraki işlemleri kilitlemez
    notifications.failSchedule = false;
    await controller.save(title: 'Vize', at: at);
    expect(storage.items, hasLength(1));
  });

  test('yalnız bekleyen bildirimler yeniden kurulur', () async {
    storage.items = [
      Reminder(
        id: 1,
        title: 'Eski',
        at: today.subtract(const Duration(days: 1)),
      ),
      Reminder(id: 2, title: 'Yeni', at: at),
    ];
    container.invalidate(remindersProvider);
    await controller.reschedule();
    expect(notifications.scheduled.keys, [2]);
  });

  test('takvim tarihi değişince uyarı düzenlenene kadar kalır', () async {
    await saveFor(_entry(5, 'Final sınavları', start));
    final moved = _entry(
      5,
      'Final sınavları',
      start.add(const Duration(days: 3)),
    );

    await controller.reconcile(_calendar([moved]));
    await controller.reconcile(_calendar([moved]));

    final reminder = storage.items.single;
    expect(reminder.warning, contains('tarih değişti'));
    expect(reminder.at, at);
    expect(reminder.source!.startDate, moved.startDate);

    await controller.save(
      id: reminder.id,
      title: reminder.title,
      at: at,
      source: reminder.source,
    );
    await controller.reconcile(_calendar([moved]));
    expect(storage.items.single.warning, isNull);
  });

  test('kayıt numarası değişse de başlık ve tarihle eşleşir', () async {
    await saveFor(_entry(5, 'Danışman onayı', start));
    await controller.reconcile(
      _calendar([
        _entry(40, 'Danışman onayı', start.add(const Duration(days: 60))),
        _entry(41, 'Danışman onayı', start),
      ]),
    );
    expect(storage.items.single.source!.entryId, 41);
    expect(storage.items.single.warning, isNull);
  });

  test(
    'takvimden kalkan kayıt için uyarı verilir, hatırlatıcı kalır',
    () async {
      await saveFor(_entry(5, 'Final sınavları', start));

      await controller.reconcile(_calendar([]));
      expect(
        storage.items.single.warning,
        isNull,
        reason: 'boş takvim atlanır',
      );

      await controller.reconcile(_calendar([_entry(9, 'Başka', start)]));
      expect(storage.items.single.warning, contains('artık akademik takvimde'));
      expect(storage.items.single.source, isNull);
      expect(notifications.scheduled, contains(1));
    },
  );

  test('cihaz deposu kaydı aynen geri okur, bozuk kaydı atlar', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final device = ReminderStorage();
    expect(await device.read(), isEmpty);

    await device.write([
      Reminder(
        id: 3,
        title: 'Final',
        at: at,
        source: ReminderSource.fromEntry(_entry(5, 'Final sınavları', start)),
        warning: 'Uyarı',
      ),
    ]);
    final read = (await device.read()).single;
    expect(read.at, at);
    expect(read.source!.startDate, start);
    expect(read.source!.term, CalendarTerm.fall);
    expect(read.warning, 'Uyarı');

    await SharedPreferencesAsync().setString('reminders', '{bozuk');
    expect(await device.read(), isEmpty);
  });
}
