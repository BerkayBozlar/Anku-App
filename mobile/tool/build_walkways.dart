// Kampüs yürüyüş yollarını OpenStreetMap verisinden üretir:
//   dart run tool/build_walkways.dart overpass.json assets/map/walkways.json
//
// overpass.json, https://overpass-api.de/api/interpreter adresinden şu sorguyla alınır:
//   [out:json];way["highway"](39.9322,32.8232,39.9402,32.8368);out body geom;
import 'dart:convert';
import 'dart:io';

// Yaya yolu olmayan ana yollar; özel alanlardaki (kışla, Darphane) yollar da alınmaz
const _excluded = {'motorway', 'trunk', 'trunk_link', 'construction'};

// Yerleşkenin kendi nizamiye yolları: OSM'de araçlara özel (access=private)
// işaretlidir, ama kampüsün içini dışarıya bağlayan yollar bunlardır.
const _campusGates = {
  225364961, // Dögol Caddesi, Rektörlük girişi
  225369010, // Dögol Caddesi, Eczacılık tarafı
  1499529710, 1499529851, 1500254112, // Diş Hekimliği, kuzey
  1499532088, // Diş Hekimliği, batı
};

void main(List<String> args) {
  final data = jsonDecode(File(args[0]).readAsStringSync()) as Map;
  final positions = <int, List<double>>{};
  final edges = <(int, int, bool)>[];
  for (final way in data['elements'] as List) {
    final tags = way['tags'] as Map?;
    if (way['type'] != 'way' ||
        _excluded.contains(tags!['highway']) ||
        (tags['access'] == 'private' && !_campusGates.contains(way['id'])) ||
        tags['access'] == 'no' ||
        tags['foot'] == 'no') {
      continue;
    }
    final ids = (way['nodes'] as List).cast<int>();
    final geometry = way['geometry'] as List;
    for (var i = 0; i < ids.length; i++) {
      positions[ids[i]] = [
        for (final key in ['lat', 'lon'])
          double.parse((geometry[i][key] as num).toStringAsFixed(6)),
      ];
      if (i > 0) edges.add((ids[i - 1], ids[i], tags['highway'] == 'steps'));
    }
  }

  // Yalnızca birbirine bağlı en büyük parça: kopuk yollara rota çizilemez
  final neighbours = <int, List<int>>{};
  for (final (a, b, _) in edges) {
    (neighbours[a] ??= []).add(b);
    (neighbours[b] ??= []).add(a);
  }
  final seen = <int>{};
  var largest = <int>{};
  for (final start in neighbours.keys) {
    if (seen.contains(start)) continue;
    final part = {start};
    final queue = [start];
    while (queue.isNotEmpty) {
      for (final next in neighbours[queue.removeLast()]!) {
        if (part.add(next)) queue.add(next);
      }
    }
    seen.addAll(part);
    if (part.length > largest.length) largest = part;
  }

  final index = {for (final (i, id) in largest.indexed) id: i};
  final kept = edges.where((e) => largest.contains(e.$1)).toList();
  File(args[1]).writeAsStringSync(
    jsonEncode({
      'source': '© OpenStreetMap contributors (ODbL)',
      'nodes': [for (final id in largest) positions[id]],
      'edges': [
        for (final (a, b, steps) in kept) [index[a], index[b], steps ? 1 : 0],
      ],
    }),
  );
  stdout.writeln(
    '${largest.length}/${neighbours.length} düğüm, ${kept.length} yol parçası',
  );
}
