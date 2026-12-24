import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/router/app_router.dart';
import 'features/auth/session_controller.dart';
import 'features/reminders/reminder_notifications.dart';
import 'features/reminders/reminders_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  runApp(
    UncontrolledProviderScope(container: container, child: const AnkuApp()),
  );
  _startReminders(container).ignore();
}

/// Bildirime dokununca hatırlatıcılar açılır; bekleyen bildirimler tazelenir.
Future<void> _startReminders(ProviderContainer container) async {
  await container.read(reminderNotificationsProvider).listenOpened(() async {
    // Uygulama bildirimle açıldıysa önce oturumun okunması beklenir
    await container.read(sessionProvider.future);
    final router = container.read(routerProvider);
    // Tam ekran görsel veya açık pencere hatırlatıcıların üstünde kalmasın
    router.routerDelegate.navigatorKey.currentState?.popUntil(
      (route) => route.settings is Page,
    );
    router.go(remindersLocation);
  });
  await container.read(remindersProvider.notifier).reschedule();
}
