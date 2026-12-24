import 'package:anku_app/app.dart';
import 'package:anku_app/core/campus_time.dart';
import 'package:anku_app/core/format.dart';
import 'package:anku_app/core/network/api_client.dart';
import 'package:anku_app/core/router/app_router.dart';
import 'package:anku_app/features/auth/auth_models.dart';
import 'package:anku_app/features/auth/login_screen.dart';
import 'package:anku_app/features/auth/session_controller.dart';
import 'package:anku_app/features/auth/session_storage.dart';
import 'package:anku_app/features/calendar/academic_calendar_screen.dart';
import 'package:anku_app/features/health/api_health.dart';
import 'package:anku_app/features/reminders/reminder_notifications.dart';
import 'package:anku_app/features/reminders/reminder_storage.dart';
import 'package:anku_app/features/reminders/reminders_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';
import 'week6_helpers.dart';

void main() {
  final today = dayOf(campusNow());
  String day(int offset) => formatApiDate(today.add(Duration(days: offset)));

  late MemoryReminderStorage storage;
  late FakeReminderNotifications notifications;
  late List<Map<String, Object?>> entries;
  late bool fail;

  setUp(() {
    storage = MemoryReminderStorage();
    notifications = FakeReminderNotifications();
    fail = false;
    entries = [
      calendarJson(1, 'Ders kayıtları', day(-40), day(-35)),
      calendarJson(2, 'Güz final sınavları', day(10), day(20)),
      calendarJson(3, 'Bahar dersleri', day(40), day(90), term: 'Spring'),
    ];
  });

  Future<void> open(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adapter = RecordingAdapter((options) {
      if (fail) return (503, {'message': 'Takvime ulaşılamıyor.'});
      if (options.path.endsWith('/years')) return (200, ['2026-2027']);
      return (
        200,
        {
          'items': entries,
          'totalCount': entries.length,
          'academicYear': '2026-2027',
        },
      );
    });
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..httpClientAdapter = adapter;
    addTearDown(dio.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          reminderStorageProvider.overrideWithValue(storage),
          reminderNotificationsProvider.overrideWithValue(notifications),
          sessionStorageProvider.overrideWithValue(
            MemorySessionStorage(sessionFor(UserRole.ogrenci)),
          ),
          apiHealthProvider.overrideWith(
            (ref) async => const ApiHealth(status: 'ok', application: 'test'),
          ),
        ],
        child: const AnkuApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Akademik Takvim'), 100);
    await tester.tap(find.text('Akademik Takvim'));
    await tester.pumpAndSettle();
  }

  testWidgets('geçmiş gizlidir, dönem süzülür', (tester) async {
    await open(tester);
    expect(find.text('Ders kayıtları'), findsNothing);
    expect(find.text('Güz final sınavları'), findsOneWidget);
    expect(find.textContaining('10 gün kaldı'), findsOneWidget);

    await tester.tap(find.text('Bahar'));
    await tester.pumpAndSettle();
    expect(find.text('Güz final sınavları'), findsNothing);
    expect(find.text('Bahar dersleri'), findsOneWidget);

    await tester.tap(find.text('Tümü'));
    await tester.tap(find.text('Geçmiş tarihler'));
    await tester.pumpAndSettle();
    expect(find.text('Ders kayıtları'), findsOneWidget);
  });

  testWidgets('takvimden hatırlatıcı kurulur, listede görünür ve silinir', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Hatırlatıcı ekle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 hafta önce'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    final saved = storage.items.single;
    expect(saved.at, today.add(const Duration(days: 3, hours: 9)));
    expect(saved.source!.entryId, 2);
    expect(notifications.scheduled.keys, [saved.id]);
    expect(find.textContaining('Hatırlatıcı kuruldu'), findsOneWidget);
    expect(find.byTooltip('Hatırlatıcı kurulu; yeni ekle'), findsOneWidget);

    await tester.tap(find.byTooltip('Hatırlatıcılar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hatırlatıcıyı sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(storage.items, isEmpty);
    expect(notifications.scheduled, isEmpty);
    expect(find.textContaining('Henüz hatırlatıcı yok'), findsOneWidget);
  });

  testWidgets('kişisel hatırlatıcı başlık ister, izin kapalıysa uyarır', (
    tester,
  ) async {
    notifications.allowed = false;
    await open(tester);
    await tester.tap(find.byTooltip('Hatırlatıcılar'));
    await tester.pumpAndSettle();
    expect(find.text('Bildirim izni kapalı'), findsOneWidget);

    await tester.tap(find.text('Yeni hatırlatıcı'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Hatırlatıcı başlığını yazın.'), findsOneWidget);
    expect(storage.items, isEmpty);

    await tester.enterText(find.byType(TextFormField), 'Proje teslimi');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(storage.items.single.title, 'Proje teslimi');
    expect(storage.items.single.source, isNull);
    expect(find.textContaining('bildirim izni kapalı'), findsOneWidget);
  });

  testWidgets('hata sonrası tekrar denenir; yenileme hatası listeyi korur', (
    tester,
  ) async {
    fail = true;
    await open(tester);
    expect(find.text('Takvime ulaşılamıyor.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Güz final sınavları'), findsOneWidget);

    fail = true;
    await tester.fling(
      find.descendant(
        of: find.byType(AcademicCalendarScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Güz final sınavları'), findsOneWidget);
    expect(find.text('Takvime ulaşılamıyor.'), findsOneWidget);
  });

  testWidgets('bildirim kurulamazsa form açık kalır ve tekrar denenir', (
    tester,
  ) async {
    notifications.failSchedule = true;
    await open(tester);
    await tester.tap(find.byTooltip('Hatırlatıcı ekle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hatırlatıcı kurulamadı'), findsOneWidget);

    notifications.failSchedule = false;
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    // Varsayılan gün başlangıçtan bir gün önce
    expect(
      storage.items.single.at,
      today.add(const Duration(days: 9, hours: 9)),
    );
  });

  testWidgets('tarih seçilince klavye yeniden açılmaz', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Hatırlatıcı ekle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextFormField));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('bugün biten kayıt için yarın önerilmez', (tester) async {
    entries = [calendarJson(1, 'Son başvuru', day(-3), day(0))];
    await open(tester);
    await tester.tap(find.byTooltip('Hatırlatıcı ekle'));
    await tester.pumpAndSettle();
    expect(find.text(formatDate(today)), findsOneWidget);
  });

  testWidgets('oturumu bitmiş kullanıcı girişten sonra hatırlatıcılara döner', (
    tester,
  ) async {
    await open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AcademicCalendarScreen)),
    );
    await container.read(sessionProvider.notifier).logout();
    await tester.pumpAndSettle();
    container.read(routerProvider).go(remindersLocation);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await container
        .read(sessionStorageProvider)
        .write(sessionFor(UserRole.ogrenci));
    container.invalidate(sessionProvider);
    await tester.pumpAndSettle();
    expect(find.byType(RemindersScreen), findsOneWidget);
  });

  testWidgets('dar ekran ve tablet taşma üretmez', (tester) async {
    for (final width in [320.0, 900.0]) {
      await open(tester, width: width);
      await tester.tap(find.byTooltip('Hatırlatıcı ekle').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
