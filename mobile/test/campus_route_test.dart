import 'dart:convert';
import 'dart:io';

import 'package:anku_app/features/map/campus_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

/// Yaklaşık 111 m kenarlı kare: 0-1-2-3 yolu var, 0-3 arası kapalı.
WalkwayGraph _square({bool steps = false}) => WalkwayGraph(
  nodes: const [
    LatLng(39.936, 32.830),
    LatLng(39.937, 32.830),
    LatLng(39.937, 32.8313),
    LatLng(39.936, 32.8313),
  ],
  edges: [(0, 1, false), (1, 2, steps), (2, 3, false)],
);

void main() {
  test('uzaklık metre cinsindendir', () {
    expect(
      distanceBetween(const LatLng(39.936, 32.83), const LatLng(39.937, 32.83)),
      closeTo(111.2, 0.5),
    );
  });

  test('rota yolu izler, kapalı kenardan geçmez', () {
    final route = _square().route(
      const LatLng(39.936, 32.830),
      const LatLng(39.936, 32.8313),
    );
    expect(route.isDirect, isFalse);
    expect(route.hasSteps, isFalse);
    expect(route.meters, closeTo(333, 3));
    expect(route.minutes, 5);
    expect(route.points, contains(const LatLng(39.937, 32.830)));
    expect(route.points, contains(const LatLng(39.937, 32.8313)));
  });

  test('merdiven bulunan rota işaretlenir', () {
    final route = _square(steps: true)
        .route(const LatLng(39.936, 32.830), const LatLng(39.936, 32.8313));
    expect(route.hasSteps, isTrue);
  });

  test('aynı yol parçasındaki iki nokta köşeye uğramaz', () {
    final route = _square().route(
      const LatLng(39.9362, 32.83),
      const LatLng(39.9368, 32.83),
    );
    expect(route.meters, closeTo(67, 1));
  });

  test('kampüsten uzaktaki kullanıcıya düz çizgi gösterilir', () {
    final route = _square().route(
      const LatLng(39.92, 32.85),
      const LatLng(39.936, 32.8313),
    );
    expect(route.isDirect, isTrue);
    expect(route.points, hasLength(2));
  });

  test('gerçek yol ağında kapıdan 22 konumun hepsine rota vardır', () {
    final graph = WalkwayGraph.fromJson(
      jsonDecode(File('assets/map/walkways.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    // Konumlar sunucudaki hazır listeden okunur
    final source = File(
      '../backend/AnkuApp.Api/Migrations/TandoganLocations.cs',
    ).readAsStringSync();
    final rows = RegExp(r'new\("([^"]+)".*?(39\.\d+), (32\.\d+)')
        .allMatches(source)
        .toList();
    expect(rows, hasLength(22));
    const gate = LatLng(39.93406, 32.83256); // Dögol Caddesi, Rektörlük girişi
    for (final row in rows) {
      final to = LatLng(double.parse(row[2]!), double.parse(row[3]!));
      final route = graph.route(gate, to);
      final direct = distanceBetween(gate, to);
      expect(route.isDirect, isFalse, reason: row[1]);
      expect(route.meters, greaterThanOrEqualTo(direct - 1), reason: row[1]);
      expect(route.meters, lessThan(direct * 2.5 + 100), reason: row[1]);
      final last = route.points[route.points.length - 2];
      expect(distanceBetween(last, to), lessThan(80), reason: row[1]);
    }
  });
}
