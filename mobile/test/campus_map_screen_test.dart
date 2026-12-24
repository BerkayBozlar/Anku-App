import 'dart:async';

import 'package:anku_app/core/network/api_client.dart';
import 'package:anku_app/core/network/api_exception.dart';
import 'package:anku_app/features/map/campus_location.dart';
import 'package:anku_app/features/map/campus_locations_repository.dart';
import 'package:anku_app/features/map/campus_map_screen.dart';
import 'package:anku_app/features/map/campus_map_view.dart';
import 'package:anku_app/features/map/campus_route.dart';
import 'package:anku_app/features/map/device_location.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import 'test_helpers.dart';

Map<String, Object?> _json(
  int id,
  String name,
  String type,
  double? latitude,
  double? longitude, {
  String? description,
  String access = 'Unknown',
}) => {
  'id': id,
  'name': name,
  'campus': 'Tandoğan',
  'type': type,
  'description': description,
  'latitude': latitude,
  'longitude': longitude,
  'wheelchairAccess': access,
  'accessibilityInfo': null,
  'sourceUrl': null,
};

class _FakeLocation implements DeviceLocation {
  LocationProblem? problem;
  LocationProblem? openedSettings;
  int listeners = 0;
  late final controller = StreamController<DevicePosition>.broadcast(
    onListen: () => listeners++,
    onCancel: () => listeners--,
  );

  @override
  Future<void> ensureAllowed() async {
    if (problem case final problem?) throw LocationException(problem);
  }

  @override
  Stream<DevicePosition> watch() => controller.stream;

  @override
  Future<void> openSettings(LocationProblem problem) async =>
      openedSettings = problem;
}

class _FakeCamera implements CampusMapCamera {
  LatLng? target;
  List<LatLng>? fitted;
  bool campusShown = false;

  @override
  void moveTo(LatLng target, {double? zoom}) => this.target = target;

  @override
  void showCampus() => campusShown = true;

  @override
  void fit(List<LatLng> points) => fitted = points;
}

void main() {
  late _FakeLocation location;
  late _FakeCamera camera;
  late CampusMapData shown;
  late ValueChanged<int> tapMarker;
  late bool fail;

  setUp(() {
    location = _FakeLocation();
    camera = _FakeCamera();
    fail = false;
  });

  Dio dio() => Dio(BaseOptions(baseUrl: 'http://api.test'))
    ..httpClientAdapter = RecordingAdapter((_) {
      if (fail) return (503, {'message': 'Konumlara ulaşılamıyor.'});
      return (
        200,
        {
          'items': [
            _json(1, '[Demo] Buluşma Alanı', 'Demo alanı', null, null),
            _json(
              2,
              'Fen Fakültesi A Blok',
              'Academic',
              39.936,
              32.8313,
              description: 'Kimya ve Biyoloji',
            ),
            _json(3, 'Merkez Kantin', 'Food', 39.937, 32.8313, access: 'No'),
            _json(4, 'Öğrenme Merkezi', 'Library', 39.9365, 32.83),
          ],
          'totalCount': 4,
          'message': null,
        },
      );
    });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    ValueNotifier<bool>? visible,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = visible ?? ValueNotifier(true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio()),
          deviceLocationProvider.overrideWithValue(location),
          walkwayGraphProvider.overrideWith(
            (ref) async => WalkwayGraph(
              nodes: const [
                LatLng(39.936, 32.830),
                LatLng(39.937, 32.830),
                LatLng(39.937, 32.8313),
                LatLng(39.936, 32.8313),
              ],
              edges: [(0, 1, false), (1, 2, true), (2, 3, false)],
            ),
          ),
          campusMapBuilderProvider.overrideWithValue(({
            required data,
            required onLocationTap,
            required onMapTap,
            required onReady,
          }) {
            shown = data;
            tapMarker = onLocationTap;
            onReady(camera);
            return const ColoredBox(color: Colors.white);
          }),
        ],
        child: MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: notifier,
            builder: (context, enabled, _) =>
                TickerMode(enabled: enabled, child: const CampusMapScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> move(WidgetTester tester, double lat, double lng) async {
    location.controller.add(DevicePosition(LatLng(lat, lng)));
    await tester.pumpAndSettle();
  }

  Future<void> startRoute(WidgetTester tester, double lat, double lng) async {
    tapMarker(2);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Yol tarifi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yol tarifi'));
    await tester.pump();
    await tester.pump();
    await move(tester, lat, lng);
  }

  testWidgets('işaretler gelir, koordinatsız demo kaydı gösterilmez', (
    tester,
  ) async {
    await open(tester);
    expect(shown.locations.map((l) => l.id), [2, 3, 4]);
    expect(find.text('© OpenStreetMap katkıcıları'), findsOneWidget);

    tapMarker(3);
    await tester.pumpAndSettle();
    expect(shown.selectedId, 3);
    expect(find.text('Merkez Kantin'), findsOneWidget);
    expect(find.text('Tekerlekli sandalyeye uygun değil'), findsOneWidget);

    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(shown.selectedId, isNull);
  });

  testWidgets('bilinmeyen erişilebilirlik kartta yer kaplamaz', (tester) async {
    await open(tester);
    tapMarker(2);
    await tester.pumpAndSettle();
    expect(find.text('Kimya ve Biyoloji'), findsOneWidget);
    expect(find.byIcon(Icons.accessible), findsNothing);
  });

  testWidgets('3B ve düz harita arasında geçilir, kampüse dönülür', (
    tester,
  ) async {
    await open(tester);
    expect(shown.is3D, isTrue);
    await tester.tap(find.text('2B'));
    await tester.pumpAndSettle();
    expect(shown.is3D, isFalse);
    await tester.tap(find.text('3B'));
    await tester.pumpAndSettle();
    expect(shown.is3D, isTrue);
    await tester.tap(find.byTooltip('Kampüse dön'));
    expect(camera.campusShown, isTrue);
  });

  testWidgets('arama Türkçe harf farkını yok sayar ve seçileni gösterir', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'OGRENME');
    await tester.pumpAndSettle();
    expect(find.text('Öğrenme Merkezi'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'biyoloji');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fen Fakültesi A Blok'));
    await tester.pumpAndSettle();
    expect(shown.selectedId, 2);
    expect(camera.target, const LatLng(39.936, 32.8313));
    expect(find.text('Yol tarifi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'yokboyle');
    await tester.pumpAndSettle();
    expect(find.text('Aramanıza uygun yer bulunamadı.'), findsOneWidget);
  });

  testWidgets('tür süzgeci işaretleri daraltır', (tester) async {
    await open(tester);
    final chip = find.widgetWithText(FilterChip, 'Yeme içme');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(shown.locations.single.id, 3);

    // Süzgeç dışındaki bir yer aramadan seçilince görünür kalır
    await tester.enterText(find.byType(TextField), 'kimya');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fen Fakültesi A Blok'));
    await tester.pumpAndSettle();
    expect(shown.locations, hasLength(3));
  });

  testWidgets('yol tarifi yolu izler, konum değiştikçe güncellenir', (
    tester,
  ) async {
    await open(tester);
    await startRoute(tester, 39.936, 32.830);

    expect(shown.userPosition, const LatLng(39.936, 32.830));
    expect(shown.route!.isDirect, isFalse);
    expect(find.textContaining('yaklaşık 5 dk'), findsOneWidget);
    expect(find.text('Bu yolda merdiven var.'), findsOneWidget);
    expect(camera.fitted, isNotEmpty);

    await move(tester, 39.937, 32.8313);
    expect(find.textContaining('111 m · yaklaşık 2 dk'), findsOneWidget);
    expect(find.text('Bu yolda merdiven var.'), findsNothing);
    await move(tester, 39.93605, 32.8313);
    expect(find.text('Hedefe ulaştınız.'), findsOneWidget);

    await tester.tap(find.text('Yol tarifini bitir'));
    await tester.pumpAndSettle();
    expect(shown.route, isNull);
    expect(find.text('Yol tarifi'), findsOneWidget);
  });

  testWidgets('kampüs dışında yalnızca yön ve uzaklık gösterilir', (
    tester,
  ) async {
    await open(tester);
    await startRoute(tester, 39.92, 32.85);
    expect(shown.route!.isDirect, isTrue);
    expect(find.textContaining('Kuş uçuşu 2,4 km'), findsOneWidget);
    expect(find.textContaining('dışındasınız'), findsOneWidget);
  });

  testWidgets('izin yoksa neden söylenir ve ayarlar açılır', (tester) async {
    location.problem = LocationProblem.deniedForever;
    await open(tester);
    await tester.tap(find.byTooltip('Konumumu göster'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Konum izni kapalı'), findsOneWidget);
    expect(shown.userPosition, isNull);
    await tester.tap(find.text('Ayarlar'));
    expect(location.openedSettings, LocationProblem.deniedForever);
  });

  testWidgets('konum gelmezse bekleme biter', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Konumumu göster'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    await tester.pumpAndSettle();
    expect(find.textContaining('Konumunuz alınamadı'), findsOneWidget);
    expect(location.listeners, 0);
  });

  testWidgets('başka sekmedeyken GPS dinlenmez', (tester) async {
    final visible = ValueNotifier(true);
    await open(tester, visible: visible);
    await tester.tap(find.byTooltip('Konumumu göster'));
    await tester.pump();
    await tester.pump();
    await move(tester, 39.936, 32.830);
    expect(camera.target, const LatLng(39.936, 32.830));
    expect(location.listeners, 1);

    visible.value = false;
    await tester.pumpAndSettle();
    expect(location.listeners, 0);
    visible.value = true;
    await tester.pumpAndSettle();
    expect(location.listeners, 1);
  });

  testWidgets('sunucu hatasında yeniden denenir', (tester) async {
    fail = true;
    await open(tester);
    expect(find.text('Konumlara ulaşılamıyor.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(shown.locations, hasLength(3));
  });

  for (final size in const [Size(320, 480), Size(740, 320), Size(1024, 768)]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()} ekranda taşmaz', (
      tester,
    ) async {
      await open(tester, size: size);
      await startRoute(tester, 39.936, 32.830);
      expect(find.text('Yol tarifini bitir'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField), 'e');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('bozuk yanıt Türkçe hataya çevrilir', () {
    final broken = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..httpClientAdapter = RecordingAdapter((_) => (200, {'items': null}));
    expect(
      CampusLocationsRepository(broken).list(),
      throwsA(isA<ApiException>()),
    );
  });

  test('bilinmeyen tür ve erişim değeri haritayı bozmaz', () {
    final parsed = CampusLocation.fromJson(
      _json(9, 'Yeni', 'Garden', 39.9, 32.8, access: 'Maybe'),
    )!;
    expect(parsed.type, LocationType.other);
    expect(parsed.wheelchairAccess, WheelchairAccess.unknown);
  });
}
