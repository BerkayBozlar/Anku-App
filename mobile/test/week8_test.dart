import 'dart:typed_data';

import 'package:anku_app/app.dart';
import 'package:anku_app/core/network/api_client.dart';
import 'package:anku_app/core/network/api_exception.dart';
import 'package:anku_app/features/auth/auth_models.dart';
import 'package:anku_app/features/auth/auth_repository.dart';
import 'package:anku_app/features/auth/session_storage.dart';
import 'package:anku_app/features/health/api_health.dart';
import 'package:anku_app/features/notifications/notifications_controller.dart';
import 'package:anku_app/features/participation/document_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

/// Kulüp takibi, başvuru ve bildirimleri bellekte tutan sahte API.
class _Api {
  bool following = false;
  Map<String, Object?>? application;
  String? refusal;
  bool failApplication = false;
  bool failNotifications = false;
  List<Map<String, Object?>> notifications = [];
  int unread = 0;
  late final adapter = RecordingAdapter(_respond);

  final _date = DateTime.now().toUtc().add(const Duration(days: 3));

  Iterable<RequestOptions> calls(String method, String path) =>
      adapter.requests.where((r) => r.method == method && r.path == path);

  Map<String, Object?> applicationWith(String status, {String? document}) => {
    'id': 7,
    'eventId': 1,
    'eventTitle': 'Kampüs Konseri',
    'clubId': 1,
    'clubName': 'Müzik Topluluğu',
    'eventDate': _date.toIso8601String(),
    'eventStatus': 'Published',
    'status': status,
    'note': null,
    'documentName': document,
    'appliedAt': DateTime.now().toUtc().toIso8601String(),
    'decidedAt': null,
  };

  bool get _holdsSeat =>
      application?['status'] == 'Pending' ||
      application?['status'] == 'Approved';

  (int, Object?) _respond(RequestOptions o) {
    final club = {
      'id': 1,
      'name': 'Müzik Topluluğu',
      'description': 'Birlikte müzik yapıyoruz.',
      'followerCount': following ? 5 : 4,
      'isFollowing': following,
    };
    final event = {
      'id': 1,
      'clubId': 1,
      'clubName': 'Müzik Topluluğu',
      'title': 'Kampüs Konseri',
      'eventDate': _date.toIso8601String(),
      'capacity': 40,
      'occupied': _holdsSeat ? 3 : 2,
      'status': 'Published',
    };
    switch ((o.method, o.path)) {
      case ('GET', '/api/clubs'):
        return (
          200,
          [
            club,
            {'id': 2, 'name': 'Satranç Kulübü'},
          ],
        );
      case ('GET', '/api/clubs/1'):
        return (200, club);
      case ('PUT', '/api/clubs/1/follow'):
        following = true;
        return (204, null);
      case ('DELETE', '/api/clubs/1/follow'):
        following = false;
        return (204, null);
      case ('GET', '/api/events'):
        return (
          200,
          {
            'items': [event],
            'page': 1,
            'pageSize': 20,
            'totalCount': 1,
          },
        );
      case ('GET', '/api/events/1'):
        return (200, event);
      case ('GET', '/api/events/1/participation'):
        if (failApplication) return (503, null);
        final open = !_holdsSeat && refusal == null;
        return (
          200,
          {
            'capacity': 40,
            'occupied': 2,
            'remaining': 38,
            'canApply': open,
            'message': open ? null : refusal ?? 'Zaten başvurdunuz.',
            'application': application,
          },
        );
      case ('POST', '/api/events/1/participation'):
        if (refusal != null) return (409, {'message': refusal});
        application = applicationWith('Pending');
        application!['note'] = (o.data as Map)['note'];
        return (201, application);
      case ('DELETE', '/api/events/1/participation'):
        application = applicationWith('Cancelled');
        return (204, null);
      case ('PUT', '/api/events/1/participation/document'):
        final file = (o.data as FormData).files.single;
        application = applicationWith('Pending', document: file.value.filename);
        return (204, null);
      case ('DELETE', '/api/events/1/participation/document'):
        application = applicationWith('Pending');
        return (204, null);
      case ('GET', '/api/participations'):
        return (
          200,
          {
            'items': [?application],
          },
        );
      case ('GET', '/api/notifications'):
        if (failNotifications) return (503, null);
        return (200, {'items': notifications, 'unreadCount': unread});
      case ('PUT', '/api/notifications/seen'):
        unread = 0;
        return (204, null);
    }
    return (404, null);
  }
}

class _FakePicker extends DocumentPicker {
  PickedDocument? document;
  ApiException? error;

  @override
  Future<PickedDocument?> pick() async {
    if (error case final error?) throw error;
    return document;
  }
}

Finder _tab(String text) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(text));

Future<void> _open(
  WidgetTester tester,
  _Api api, {
  UserRole role = UserRole.ogrenci,
  DocumentPicker? picker,
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
    ..httpClientAdapter = api.adapter;
  addTearDown(dio.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        sessionStorageProvider.overrideWithValue(
          MemorySessionStorage(sessionFor(role)),
        ),
        documentPickerProvider.overrideWithValue(picker ?? _FakePicker()),
        apiHealthProvider.overrideWith(
          (ref) async => const ApiHealth(status: 'ok', application: 'test'),
        ),
      ],
      child: const AnkuApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openEvent(WidgetTester tester) async {
  await _tap(tester, _tab('Keşfet'));
  await _tap(tester, find.text('Kampüs Konseri'));
}

Map<String, Object?> _notification(
  String type,
  String title, {
  int? eventId,
  int? announcementId,
  bool isNew = true,
}) => {
  'type': type,
  'title': title,
  'source': 'Müzik Topluluğu',
  'date': '2026-12-28T10:00:00.123456Z',
  'eventId': eventId,
  'announcementId': announcementId,
  'isNew': isNew,
};

void main() {
  group('kulüp takibi', () {
    testWidgets('takip edilir, süzülür ve bırakılır', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await _tap(tester, _tab('Keşfet'));
      await _tap(tester, find.text('Kulüpler'));
      await _tap(tester, find.text('Takip ettiklerim'));
      expect(find.text('Henüz bir kulübü takip etmiyorsunuz.'), findsOneWidget);
      await _tap(tester, find.text('Takip ettiklerim'));

      await _tap(tester, find.text('Müzik Topluluğu'));
      expect(find.text('4 takipçi'), findsOneWidget);
      await _tap(tester, find.text('Takip et'));
      expect(find.text('Takip ediliyor'), findsOneWidget);
      expect(find.text('5 takipçi'), findsOneWidget);

      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.text('Takip ettiklerim'));
      expect(find.text('Müzik Topluluğu'), findsOneWidget);
      expect(find.text('Satranç Kulübü'), findsNothing);

      await _tap(tester, find.text('Müzik Topluluğu'));
      await _tap(tester, find.text('Takip ediliyor'));
      expect(find.text('Takip et'), findsOneWidget);
      expect(api.calls('DELETE', '/api/clubs/1/follow'), hasLength(1));
    });

    testWidgets('öğrenci olmayan takip ve başvuru düğmesi görmez', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api, role: UserRole.kulupYetkilisi);
      await _openEvent(tester);
      expect(find.text('2 / 40 dolu'), findsOneWidget);
      expect(find.text('Başvuru'), findsNothing);
      await _tap(tester, find.text('Müzik Topluluğu'));
      expect(find.text('4 takipçi'), findsOneWidget);
      expect(find.text('Takip et'), findsNothing);
      expect(api.calls('GET', '/api/events/1/participation'), isEmpty);
    });
  });

  group('etkinlik başvurusu', () {
    testWidgets('notla başvurulur, listede görünür ve geri çekilir', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      await _openEvent(tester);
      expect(find.textContaining('38 kişilik yer var'), findsOneWidget);
      await _tap(tester, find.text('Başvur'));
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '  Gitar çalıyorum ',
      );
      await _tap(tester, find.text('Gönder'));
      final body = api.calls('POST', '/api/events/1/participation').single.data;
      expect(body, {'note': 'Gitar çalıyorum'});
      expect(find.text('Bekliyor'), findsOneWidget);
      expect(find.text('Notunuz: Gitar çalıyorum'), findsOneWidget);
      expect(find.text('3 / 40 dolu'), findsOneWidget);

      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.byTooltip('Başvurularım'));
      expect(find.text('Bekliyor'), findsOneWidget);
      await _tap(tester, find.text('Kampüs Konseri'));

      await _tap(tester, find.text('Başvuruyu geri çek'));
      await _tap(tester, find.text('Geri çek'));
      expect(find.text('Başvur'), findsOneWidget);
    });

    testWidgets('vazgeçilirse istek gitmez', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await _openEvent(tester);
      await _tap(tester, find.text('Başvur'));
      await _tap(tester, find.text('Vazgeç'));
      expect(api.calls('POST', '/api/events/1/participation'), isEmpty);
    });

    testWidgets('bu sırada dolan kontenjanın nedeni gösterilir', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      await _openEvent(tester);
      await _tap(tester, find.text('Başvur'));
      api.refusal = 'Etkinliğin kontenjanı dolu.';
      await _tap(tester, find.text('Gönder'));
      // Hem bildirim çubuğunda hem yenilenen bölümde
      expect(find.text('Etkinliğin kontenjanı dolu.'), findsNWidgets(2));
      expect(find.text('Başvur'), findsNothing);
    });

    testWidgets('belge yüklenir, uygun olmayan reddedilir ve kaldırılır', (
      tester,
    ) async {
      final api = _Api()..application = null;
      api.application = api.applicationWith('Pending');
      final picker = _FakePicker()
        ..error = const ApiException('Belge en fazla 5 MB olabilir.');
      await _open(tester, api, picker: picker);
      await _openEvent(tester);
      const path = '/api/events/1/participation/document';
      await _tap(tester, find.text('Belge ekle'));
      expect(find.text('Belge en fazla 5 MB olabilir.'), findsOneWidget);
      picker.error = null; // Seçimden vazgeçme
      await _tap(tester, find.text('Belge ekle'));
      expect(api.calls('PUT', path), isEmpty);

      picker.document = PickedDocument(
        name: 'öğrenci belgesi.pdf',
        bytes: Uint8List.fromList('%PDF-1.4'.codeUnits),
      );
      await _tap(tester, find.text('Belge ekle'));
      final form = api.calls('PUT', path).single.data as FormData;
      expect(form.files.single.key, 'file');
      expect(find.text('öğrenci belgesi.pdf'), findsOneWidget);
      expect(find.text('Belgeyi değiştir'), findsOneWidget);
      await _tap(tester, find.byTooltip('Belgeyi kaldır'));
      expect(find.text('Belge ekle'), findsOneWidget);
    });

    testWidgets('onaylanınca belge değişmez, reddedilince işlem kalmaz', (
      tester,
    ) async {
      final api = _Api();
      api.application = api.applicationWith('Approved', document: 'a.pdf');
      await _open(tester, api);
      await _openEvent(tester);
      expect(find.text('Onaylandı'), findsOneWidget);
      expect(find.byTooltip('Belgeyi kaldır'), findsNothing);
      expect(find.text('Belgeyi değiştir'), findsNothing);
      expect(find.text('Başvuruyu geri çek'), findsOneWidget);

      api.application = api.applicationWith('Rejected');
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.text('Kampüs Konseri'));
      expect(find.text('Reddedildi'), findsOneWidget);
      expect(find.text('Başvuruyu geri çek'), findsNothing);
      expect(find.text('Başvur'), findsNothing);
    });

    testWidgets('başvuru yüklenemezse etkinlik yine görünür', (tester) async {
      final api = _Api()..failApplication = true;
      await _open(tester, api);
      await _openEvent(tester);
      expect(find.text('Hizmet şu anda kullanılamıyor.'), findsOneWidget);
      api.failApplication = false;
      await _tap(tester, find.text('Başvuruyu yeniden yükle'));
      expect(find.text('Başvur'), findsOneWidget);
    });

    testWidgets('dar ekranda büyük yazıyla taşmaz', (tester) async {
      final api = _Api();
      api.application = api.applicationWith(
        'Pending',
        document: '${'uzun-dosya-adi-' * 8}.pdf',
      );
      await _open(tester, api, width: 320, textScale: 1.6);
      await _tap(tester, _tab('Keşfet'));
      await _tap(tester, find.byTooltip('Başvurularım'));
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('Kampüs Konseri'));
      expect(find.text('Belgeyi değiştir'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('bildirimler', () {
    testWidgets('sayaç görünür, ekran açılınca sıfırlanır, etkinliğe gider', (
      tester,
    ) async {
      final api = _Api()
        ..unread = 2
        ..notifications = [
          _notification('NewEvent', 'Kampüs Konseri', eventId: 1),
          _notification('Announcement', 'Kayıt duyurusu', announcementId: 9),
          _notification('Bilinmeyen', 'Gösterilmez'),
        ];
      await _open(tester, api);
      expect(find.text('2'), findsOneWidget);
      await _tap(tester, find.byTooltip('Bildirimler, 2 yeni'));
      expect(find.text('Yeni etkinlik · Yeni'), findsOneWidget);
      expect(find.text('Kayıt duyurusu'), findsOneWidget);
      expect(find.text('Gösterilmez'), findsNothing);
      // API'nin verdiği an kırpılmadan geri gönderilir
      expect(api.calls('PUT', '/api/notifications/seen').single.data, {
        'until': '2026-12-28T10:00:00.123456Z',
      });
      await _tap(tester, find.text('Kampüs Konseri'));
      expect(find.text('Etkinlik ayrıntısı'), findsOneWidget);
      await _tap(tester, _tab('Ana Sayfa'));
      await _tap(tester, find.byType(BackButton));
      expect(find.byTooltip('Bildirimler'), findsOneWidget);
    });

    testWidgets('açık uygulamada dakikada bir yenilenir', (tester) async {
      final api = _Api();
      await _open(tester, api);
      expect(find.byTooltip('Bildirimler'), findsOneWidget);
      api
        ..unread = 1
        ..notifications = [
          _notification('ApplicationApproved', 'Kampüs Konseri', eventId: 1),
        ];
      await tester.pump(NotificationsController.interval);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bildirimler, 1 yeni'), findsOneWidget);
      // Geçici hata sayacı silmez
      api.failNotifications = true;
      await tester.pump(NotificationsController.interval);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bildirimler, 1 yeni'), findsOneWidget);
    });

    testWidgets('boş ve hatalı durum açıklanır', (tester) async {
      final api = _Api()..failNotifications = true;
      await _open(tester, api);
      await _tap(tester, find.byTooltip('Bildirimler'));
      expect(find.text('Hizmet şu anda kullanılamıyor.'), findsOneWidget);
      api.failNotifications = false;
      await _tap(tester, find.text('Tekrar dene'));
      expect(find.textContaining('Son 30 günde bildirim yok'), findsOneWidget);
      expect(api.calls('PUT', '/api/notifications/seen'), isEmpty);
    });
  });

  test('boş ve 5 MB üstü belge reddedilir', () {
    expect(() => DocumentPicker.checkSize(0), throwsA(isA<ApiException>()));
    expect(
      () => DocumentPicker.checkSize(DocumentPicker.maxBytes + 1),
      throwsA(isA<ApiException>()),
    );
    DocumentPicker.checkSize(DocumentPicker.maxBytes);
  });

  test('kilitlenen hesapta API mesajı gösterilir', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..httpClientAdapter = RecordingAdapter(
        (_) => (429, {'message': 'Çok fazla hatalı deneme yapıldı.'}),
      );
    await expectLater(
      AuthRepository(dio).login(email: 'a@b.c', password: 'x'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.message,
          'message',
          'Çok fazla hatalı deneme yapıldı.',
        ),
      ),
    );
  });
}
