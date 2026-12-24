// Haritadaki 3B binaları OpenStreetMap bina sınırlarından üretir:
//   dart run tool/build_buildings.dart overpass.json assets/map/buildings.json
//
// overpass.json, https://overpass-api.de/api/interpreter adresinden şu sorguyla alınır:
//   [out:json];(way[building](39.930,32.822,39.943,32.840);
//   relation[building](39.930,32.822,39.943,32.840);
//   way["building:part"](39.930,32.822,39.943,32.840););out geom;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

const _metersPerLevel = 3.3;

// Uygulamadaki kampüs konumlarının binaları; haritada farklı renkte görünür
const _campus = {
  418645282, 418645256, 419040734, 6231132, 419244174, 419040765, // Fen, F Blok
  419040729, 1116355088, // Eczacılık, Diş Hekimliği
  419244186, 419230093, 419230095, 419244149,
};

void main(List<String> args) {
  final data = jsonDecode(utf8.decode(File(args[0]).readAsBytesSync())) as Map;
  final found = <int>{};
  var estimated = 0;
  final features = <Map<String, Object>>[];
  for (final element in data['elements'] as List) {
    final tags = element['tags'] as Map;
    final rings = element['type'] == 'way'
        ? [_ring(element['geometry'] as List)]
        : [
            // Dış sınır önce gelir, iç avlular sonra
            for (final role in ['outer', 'inner'])
              for (final member in element['members'] as List)
                if (member['role'] == role) _ring(member['geometry'] as List),
          ];
    if (rings.any((r) => r.length < 4 || '${r.first}' != '${r.last}')) {
      stderr.writeln('Kapalı olmayan sınır atlandı: ${element['id']}');
      continue;
    }
    final known = _knownHeight(tags);
    if (known == null) estimated++;
    final isCampus = _campus.contains(element['id']);
    if (isCampus) found.add(element['id'] as int);
    features.add({
      'type': 'Feature',
      'properties': {
        'height': known ?? _estimate(tags, _area(rings.first)),
        'campus': isCampus,
      },
      'geometry': {'type': 'Polygon', 'coordinates': rings},
    });
  }
  File(args[1]).writeAsStringSync(
    jsonEncode({
      'type': 'FeatureCollection',
      'source': '© OpenStreetMap contributors (ODbL)',
      'features': features,
    }),
  );
  stdout.writeln(
    '${features.length} bina, $estimated tanesinin yüksekliği tahmini; '
    'bulunamayan kampüs binaları: ${_campus.difference(found)}',
  );
}

List<List<double>> _ring(List geometry) => [
  for (final point in geometry)
    [
      for (final key in ['lon', 'lat'])
        double.parse((point[key] as num).toStringAsFixed(6)),
    ],
];

double? _knownHeight(Map tags) {
  final height = double.tryParse('${tags['height']}');
  if (height != null) return height;
  final levels = double.tryParse('${tags['building:levels']}');
  return levels == null
      ? null
      : double.parse((levels * _metersPerLevel).toStringAsFixed(1));
}

/// OSM'de kat bilgisi olmayan bina: kulübeler alçak, diğerleri 4 kat sayılır.
double _estimate(Map tags, double area) => area < 40
    ? 3
    : area < 120 && tags['building'] != 'apartments'
    ? 6.6
    : 13.2;

/// Metrekare cinsinden yaklaşık taban alanı.
double _area(List<List<double>> ring) {
  final x = 111320 * math.cos(ring.first[1] * math.pi / 180);
  const y = 110950.0;
  var sum = 0.0;
  for (var i = 1; i < ring.length; i++) {
    final a = ring[i - 1], b = ring[i], o = ring.first;
    sum +=
        (a[0] - o[0]) * x * (b[1] - o[1]) * y -
        (b[0] - o[0]) * x * (a[1] - o[1]) * y;
  }
  return sum.abs() / 2;
}
