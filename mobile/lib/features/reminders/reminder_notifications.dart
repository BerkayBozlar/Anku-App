import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/campus_time.dart';
import '../../core/format.dart';
import 'reminder_models.dart';

/// Hatırlatıcıların cihaz bildirimleri (flutter_local_notifications).
class ReminderNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  void Function()? _onOpened;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Hatırlatıcılar',
      channelDescription: 'Akademik takvim ve kişisel hatırlatıcılar',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      // İzin, ilk hatırlatıcı kurulurken istenir
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: (_) => _onOpened?.call(),
  );

  /// Bildirime dokununca [onOpened] çalışır; uygulama bildirimle açıldıysa da.
  Future<void> listenOpened(void Function() onOpened) async {
    _onOpened = onOpened;
    await _init();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) onOpened();
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<bool> isAllowed() async {
    await _init();
    return await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
  }

  Future<bool> requestPermission() async {
    await _init();
    return await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  /// Aynı numaralı bildirimin yerine geçer. Tam zamanlı alarm izni yoksa
  /// (Android 12'de kapatılabilir) bildirim bir saate kadar gecikebilir.
  Future<void> schedule(Reminder reminder) async {
    await _init();
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    final source = reminder.source;
    await _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: source == null
          ? 'AnküApp hatırlatıcısı'
          : 'Akademik takvim: '
                '${formatDateRange(source.startDate, source.endDate)}',
      scheduledDate: campusInstant(reminder.at),
      notificationDetails: _details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancel(int id) async {
    await _init();
    await _plugin.cancel(id: id);
  }
}

final reminderNotificationsProvider = Provider<ReminderNotifications>(
  (ref) => ReminderNotifications(),
);

/// Bildirim izni açık mı.
final notificationsAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(reminderNotificationsProvider).isAllowed(),
  retry: (_, _) => null,
);
