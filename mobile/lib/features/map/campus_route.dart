import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

const _metersPerDegree = 111320.0;

/// İki nokta arasındaki kuş uçuşu uzaklık (metre).
double distanceBetween(LatLng a, LatLng b) {
  double rad(double degree) => degree * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLng = rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) *
          math.cos(rad(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371000 * math.asin(math.min(1, math.sqrt(h)));
}

/// Kullanıcıdan hedefe çizilecek yol.
class CampusRoute {
  const CampusRoute({
    required this.points,
    required this.meters,
    this.hasSteps = false,
    this.isDirect = false,
  });

  /// Yol ağı kullanılamadığında yalnızca yönü gösteren düz çizgi.
  CampusRoute.direct(LatLng from, LatLng to)
    : this(
        points: [from, to],
        meters: distanceBetween(from, to),
        isDirect: true,
      );

  final List<LatLng> points;
  final double meters;
  final bool hasSteps;
  final bool isDirect;

  /// Yaklaşık yürüme süresi (dakikada 80 metre).
  int get minutes => math.max(1, (meters / 80).ceil());
}

/// Kampüs çevresindeki yürünebilir yollar (OpenStreetMap). Rota internet ve
/// harici servis kullanılmadan cihazda hesaplanır.
class WalkwayGraph {
  WalkwayGraph({
    required List<LatLng> nodes,
    required List<(int, int, bool)> edges,
  }) : _nodes = nodes,
       _edges = edges,
       _neighbours = List.generate(nodes.length, (_) => []) {
    for (final (a, b, steps) in edges) {
      final meters = distanceBetween(nodes[a], nodes[b]);
      _neighbours[a].add((b, meters, steps));
      _neighbours[b].add((a, meters, steps));
    }
  }

  /// `{ "nodes": [[enlem, boylam]], "edges": [[a, b, merdivense 1]] }`
  factory WalkwayGraph.fromJson(Map<String, dynamic> json) => WalkwayGraph(
    nodes: [
      for (final node in json['nodes'] as List<dynamic>)
        LatLng(
          ((node as List<dynamic>)[0] as num).toDouble(),
          (node[1] as num).toDouble(),
        ),
    ],
    edges: [
      for (final edge in json['edges'] as List<dynamic>)
        ((edge as List<dynamic>)[0] as int, edge[1] as int, edge[2] == 1),
    ],
  );

  /// Yola bundan uzak bir başlangıç, kampüs çevresinin dışında sayılır.
  static const maxStartDistance = 150.0;

  /// Merdivenin yalnızca ucuna değen rota merdivenli sayılmaz (metre).
  static const _touching = 1.0;

  final List<LatLng> _nodes;
  final List<(int, int, bool)> _edges;
  final List<List<(int, double, bool)>> _neighbours;

  /// En kısa yürüyüş yolu; [from] yol ağından uzaksa düz çizgi döner.
  CampusRoute route(LatLng from, LatLng to) {
    final start = _snap(from);
    final end = _snap(to);
    if (start == null || end == null || start.distance > maxStartDistance) {
      return CampusRoute.direct(from, to);
    }

    final (startA, startB, startSteps) = _edges[start.edge];
    final (endA, endB, endSteps) = _edges[end.edge];
    final cost = List.filled(_nodes.length, double.infinity);
    final previous = List.filled(_nodes.length, -1);
    final viaSteps = List.filled(_nodes.length, false);
    final done = List.filled(_nodes.length, false);
    for (final node in [startA, startB]) {
      cost[node] = distanceBetween(start.point, _nodes[node]);
      viaSteps[node] = startSteps && cost[node] > _touching;
    }

    // Ağ birkaç yüz düğüm olduğundan basit Dijkstra yeterlidir
    while (true) {
      var current = -1;
      for (var i = 0; i < cost.length; i++) {
        if (!done[i] &&
            cost[i] < double.infinity &&
            (current < 0 || cost[i] < cost[current])) {
          current = i;
        }
      }
      if (current < 0) break;
      done[current] = true;
      if (done[endA] && done[endB]) break;
      for (final (next, meters, steps) in _neighbours[current]) {
        final total = cost[current] + meters;
        if (total < cost[next]) {
          cost[next] = total;
          previous[next] = current;
          viaSteps[next] = steps;
        }
      }
    }

    final viaA = cost[endA] + distanceBetween(_nodes[endA], end.point);
    final viaB = cost[endB] + distanceBetween(_nodes[endB], end.point);
    final last = viaA <= viaB ? endA : endB;
    var walked = math.min(viaA, viaB);
    var path = <LatLng>[];
    var hasSteps =
        endSteps && distanceBetween(_nodes[last], end.point) > _touching;
    if (start.edge == end.edge) {
      // İkisi de aynı yol parçasında: köşelere gitmeden doğrudan yürünür
      walked = distanceBetween(start.point, end.point);
      hasSteps = startSteps;
    } else if (walked == double.infinity) {
      return CampusRoute.direct(from, to);
    } else {
      for (var node = last; node >= 0; node = previous[node]) {
        path.add(_nodes[node]);
        hasSteps = hasSteps || viaSteps[node];
      }
      path = path.reversed.toList();
    }

    return CampusRoute(
      points: [from, start.point, ...path, end.point, to],
      meters: start.distance + walked + end.distance,
      hasSteps: hasSteps,
    );
  }

  /// [point]'in en yakın yol parçası üzerindeki izdüşümü.
  ({int edge, LatLng point, double distance})? _snap(LatLng point) {
    final scale = math.cos(point.latitude * math.pi / 180);
    ({int edge, LatLng point, double distance})? best;
    for (var i = 0; i < _edges.length; i++) {
      final a = _nodes[_edges[i].$1];
      final b = _nodes[_edges[i].$2];
      // Kısa mesafede düzlem yaklaşımı (metre)
      final dx = (b.longitude - a.longitude) * _metersPerDegree * scale;
      final dy = (b.latitude - a.latitude) * _metersPerDegree;
      final px = (point.longitude - a.longitude) * _metersPerDegree * scale;
      final py = (point.latitude - a.latitude) * _metersPerDegree;
      final length = dx * dx + dy * dy;
      final t = length == 0
          ? 0.0
          : ((px * dx + py * dy) / length).clamp(0.0, 1.0);
      final distance = math.sqrt(
        math.pow(px - t * dx, 2) + math.pow(py - t * dy, 2),
      );
      if (best == null || distance < best.distance) {
        best = (
          edge: i,
          point: LatLng(
            a.latitude + t * (b.latitude - a.latitude),
            a.longitude + t * (b.longitude - a.longitude),
          ),
          distance: distance,
        );
      }
    }
    return best;
  }
}

final walkwayGraphProvider = FutureProvider<WalkwayGraph>((ref) async {
  final text = await rootBundle.loadString('assets/map/walkways.json');
  return WalkwayGraph.fromJson(jsonDecode(text) as Map<String, dynamic>);
}, retry: (_, _) => null);
