import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/campus_time.dart';
import '../../core/format.dart';
import '../calendar/calendar_models.dart';
import 'reminder_models.dart';
import 'reminder_notifications.dart';
import 'reminder_storage.dart';

/// Cihazdaki hatırlatıcılar, tarih sırasıyla.
class RemindersController extends AsyncNotifier<List<Reminder>> {
  /// Değişiklikler sırayla yazılır; art arda işlemler birbirini ezmesin.
  Future<void> _queue = Future.value();

  ReminderNotifications get _notifications =>
      ref.read(reminderNotificationsProvider);

  @override
  Future<List<Reminder>> build() async =>
      _sorted(await ref.read(reminderStorageProvider).read());

  static List<Reminder> _sorted(Iterable<Reminder> items) =>
      items.toList()..sort((a, b) => a.at.compareTo(b.at));

  Future<void> _serialized(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _write(Iterable<Reminder> items) async {
    final sorted = _sorted(items);
    await ref.read(reminderStorageProvider).write(sorted);
    state = AsyncData(sorted);
  }

  /// [id] verilirse o hatırlatıcı değişir, verilmezse yenisi eklenir.
  Future<void> save({
    int? id,
    required String title,
    required DateTime at,
    ReminderSource? source,
  }) => _serialized(() async {
    final items = await future;
    final reminder = Reminder(
      id: id ?? items.fold(0, (max, r) => r.id > max ? r.id : max) + 1,
      title: title.trim(),
      at: at,
      source: source,
    );
    // Önce bildirim: kurulamazsa çalışmayan bir hatırlatıcı kaydedilmez
    await _notifications.schedule(reminder);
    await _write([...items.where((r) => r.id != reminder.id), reminder]);
  });

  Future<void> delete(int id) => _serialized(() async {
    await _notifications.cancel(id);
    await _write((await future).where((r) => r.id != id));
  });

  /// Bekleyen bildirimleri yeniden kurar (zorla durdurma alarmları siler).
  Future<void> reschedule() => _serialized(() async {
    final now = campusNow();
    for (final reminder in await future) {
      if (reminder.isPending(now)) await _notifications.schedule(reminder);
    }
  });

  /// Takvim yenilenince bağlı hatırlatıcıları karşılaştırır. Hatırlatma
  /// zamanını kendi değiştirmez; kullanıcı düzenleyene kadar uyarı bırakır.
  Future<void> reconcile(AcademicCalendar calendar) => _serialized(() async {
    if (calendar.entries.isEmpty) return;
    final now = campusNow();
    final updated = <Reminder>[];
    var changed = false;
    for (final reminder in await future) {
      final source = reminder.source;
      final entry = source == null
          ? null
          : matchEntry(source, calendar.entries);
      if (source == null ||
          source.academicYear != calendar.academicYear ||
          !reminder.isPending(now) ||
          (entry?.id == source.entryId && source.hasDatesOf(entry!))) {
        updated.add(reminder);
        continue;
      }
      changed = true;
      final next = Reminder(
        id: reminder.id,
        title: reminder.title,
        at: reminder.at,
        source: entry == null ? null : ReminderSource.fromEntry(entry),
        warning: entry == null
            ? 'Bu kayıt artık akademik takvimde yok.'
            : source.hasDatesOf(entry)
            ? reminder.warning
            : 'Takvimdeki tarih değişti: '
                  '${formatDateRange(entry.startDate, entry.endDate)}.',
      );
      await _notifications.schedule(next); // Bildirim metni de güncellensin
      updated.add(next);
    }
    if (changed) await _write(updated);
  });

  /// Kaynak yenilenince kayıt numarası değişebilir; o zaman dönem ve başlıkla,
  /// aynı başlık tekrarlanıyorsa tarihle eşleştirilir.
  static CalendarEntry? matchEntry(
    ReminderSource source,
    List<CalendarEntry> entries,
  ) {
    for (final entry in entries) {
      if (entry.id == source.entryId) return entry;
    }
    final sameTitle = entries
        .where((e) => e.term == source.term && e.title == source.title)
        .toList();
    for (final entry in sameTitle) {
      if (source.hasDatesOf(entry)) return entry;
    }
    return sameTitle.length == 1 ? sameTitle.single : null;
  }
}

final remindersProvider =
    AsyncNotifierProvider<RemindersController, List<Reminder>>(
      RemindersController.new,
      retry: (_, _) => null,
    );
