import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'campus_location.dart';
import 'campus_route.dart';

/// Haritada gösterilecekler; ekran bunu verir, görünüm çizer.
class CampusMapData {
  const CampusMapData({
    this.locations = const [],
    this.selectedId,
    this.userPosition,
    this.route,
    this.is3D = true,
  });

  final List<CampusLocation> locations;
  final int? selectedId;
  final LatLng? userPosition;
  final CampusRoute? route;

  /// Binalar yükseltilir, kamera eğik bakar; kapalıyken harita düzdür.
  final bool is3D;
}

/// Ekranın harita kamerasına verdiği komutlar.
abstract class CampusMapCamera {
  void moveTo(LatLng target, {double? zoom});

  /// Kampüsün tamamına, kuzey yukarıda olacak şekilde döner.
  void showCampus();

  /// Bütün [points] görünecek şekilde yaklaşır.
  void fit(List<LatLng> points);
}

typedef CampusMapBuilder = Widget Function({
  required CampusMapData data,
  required ValueChanged<int> onLocationTap,
  required VoidCallback onMapTap,
  required ValueChanged<CampusMapCamera> onReady,
});

/// Testlerde yerel harita yerine sahte görünüm konabilsin diye sağlayıcıdır.
final campusMapBuilderProvider = Provider<CampusMapBuilder>(
  (ref) =>
      ({
        required data,
        required onLocationTap,
        required onMapTap,
        required onReady,
      }) => CampusMapView(
        data: data,
        onLocationTap: onLocationTap,
        onMapTap: onMapTap,
        onReady: onReady,
      ),
);

/// Tandoğan haritası: OSM karoları üzerinde işaretler, rota ve GPS konumu.
class CampusMapView extends StatefulWidget {
  const CampusMapView({
    super.key,
    required this.data,
    required this.onLocationTap,
    required this.onMapTap,
    required this.onReady,
  });

  static const tandogan = LatLng(39.9365, 32.8305);
  static const initialZoom = 15.5;
  static const tilt = 55.0;

  final CampusMapData data;
  final ValueChanged<int> onLocationTap;
  final VoidCallback onMapTap;
  final ValueChanged<CampusMapCamera> onReady;

  @override
  State<CampusMapView> createState() => _CampusMapViewState();
}

class _CampusMapViewState extends State<CampusMapView>
    implements CampusMapCamera {
  static const _places = 'campus-places';
  static const _route = 'campus-route';
  static const _user = 'campus-user';
  static const _buildings = 'campus-buildings';
  static const _icons = 'campus-place-icons';
  static const _labels = 'campus-place-labels';

  MapLibreMapController? _controller;
  final _labelImages = <String>{};
  bool _ready = false;
  bool _syncing = false;
  bool _syncAgain = false;

  @override
  void didUpdateWidget(CampusMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) _sync();
    if (_ready && oldWidget.data.is3D != widget.data.is3D) {
      unawaited(_applyDimension());
    }
  }

  Future<void> _applyDimension() async {
    final controller = _controller!;
    final route = widget.data.route;
    await controller.setLayerVisibility(_buildings, widget.data.is3D);
    final tilt = CameraUpdate.tiltTo(_tilt);
    if (route == null) {
      await controller.animateCamera(tilt);
    } else {
      // Açı değişince rotanın ucu düğmelerin altında kalmasın
      await controller.moveCamera(tilt);
      if (mounted) fit(route.points);
    }
  }

  double get _tilt => widget.data.is3D ? CampusMapView.tilt : 0;

  CameraPosition get _campusCamera => CameraPosition(
    target: CampusMapView.tandogan,
    zoom: CampusMapView.initialZoom,
    tilt: _tilt,
  );

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
    controller.onFeatureTapped.add((_, _, id, layerId, _) {
      final locationId = int.tryParse(id);
      if (locationId != null && (layerId == _icons || layerId == _labels)) {
        widget.onLocationTap(locationId);
      }
    });
  }

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    _ready = false;
    _labelImages.clear();

    for (final type in LocationType.values) {
      for (final selected in [false, true]) {
        await controller.addImage(
          _iconName(type, selected),
          await _drawIcon(type, selected, ratio),
        );
      }
    }
    final buildings = await rootBundle.loadString('assets/map/buildings.json');
    await controller.addGeoJsonSource(
      _buildings,
      jsonDecode(buildings) as Map<String, dynamic>,
    );
    await controller.addFillExtrusionLayer(
      _buildings,
      _buildings,
      const FillExtrusionLayerProperties(
        fillExtrusionColor: [
          'case', ['get', 'campus'], '#E8B77D', '#D6D3CE', //
        ],
        fillExtrusionHeight: ['get', 'height'],
        fillExtrusionOpacity: 0.9,
      ),
      minzoom: 14,
      enableInteraction: false,
    );
    for (final source in [_route, _user, _places]) {
      await controller.addGeoJsonSource(source, _collection(const []));
    }
    await controller.addLineLayer(
      _route,
      'campus-route-border',
      const LineLayerProperties(
        lineColor: '#FFFFFF',
        lineWidth: 9,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      _route,
      'campus-route-line',
      const LineLayerProperties(
        lineColor: '#2563EB',
        lineWidth: 5,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      enableInteraction: false,
    );
    await controller.addSymbolLayer(
      _places,
      _icons,
      const SymbolLayerProperties(
        iconImage: ['get', 'icon'],
        iconAllowOverlap: true,
        iconSize: [
          'interpolate', ['linear'], ['zoom'], //
          14, 0.55, 16.5, 1,
        ],
        symbolSortKey: ['get', 'order'],
      ),
    );
    // Adlar resim olarak çizilir: harici yazı tipi sunucusu gerekmez. Çakışan
    // adlar gizlenir, yaklaştıkça görünür.
    await controller.addSymbolLayer(
      _places,
      _labels,
      const SymbolLayerProperties(
        iconImage: ['get', 'label'],
        iconAnchor: 'top',
        iconOffset: [0, 19],
      ),
      minzoom: 16,
    );
    await controller.addCircleLayer(
      _user,
      'campus-user-dot',
      const CircleLayerProperties(
        circleColor: '#2563EB',
        circleRadius: 8,
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 3,
      ),
      enableInteraction: false,
    );
    if (!mounted) return;
    await controller.setLayerVisibility(_buildings, widget.data.is3D);
    if (!mounted) return;
    _ready = true;
    await _sync();
    if (mounted) widget.onReady(this);
  }

  /// Son [CampusMapData]'yı haritaya yazar; üst üste gelen istekler birleşir.
  Future<void> _sync() async {
    if (!_ready) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        await _write(widget.data);
      } while (_syncAgain && mounted);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _write(CampusMapData data) async {
    final controller = _controller!;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    for (final location in data.locations) {
      if (_labelImages.add(location.name)) {
        await controller.addImage(
          'label-${location.name}',
          await _drawLabel(location.name, ratio),
        );
      }
    }
    await controller.setGeoJsonSource(
      _places,
      _collection([
        for (final location in data.locations)
          _feature(
            'Point',
            _coordinates(location.position),
            id: location.id,
            properties: {
              'icon': _iconName(location.type, location.id == data.selectedId),
              'label': 'label-${location.name}',
              'order': location.id == data.selectedId ? 1 : 0,
            },
          ),
      ]),
    );
    await controller.setGeoJsonSource(
      _route,
      _collection([
        if (data.route case final route?)
          _feature('LineString', [
            for (final point in route.points) _coordinates(point),
          ]),
      ]),
    );
    await controller.setGeoJsonSource(
      _user,
      _collection([
        if (data.userPosition case final position?)
          _feature('Point', _coordinates(position)),
      ]),
    );
  }

  static List<double> _coordinates(LatLng point) => [
    point.longitude,
    point.latitude,
  ];

  static Map<String, dynamic> _collection(List<Map<String, dynamic>> items) => {
    'type': 'FeatureCollection',
    'features': items,
  };

  static Map<String, dynamic> _feature(
    String type,
    List<Object> coordinates, {
    int? id,
    Map<String, Object> properties = const {},
  }) => {
    'type': 'Feature',
    'id': ?id,
    'properties': properties,
    'geometry': {'type': type, 'coordinates': coordinates},
  };

  @override
  void moveTo(LatLng target, {double? zoom}) {
    _controller?.animateCamera(
      zoom == null
          ? CameraUpdate.newLatLng(target)
          : CameraUpdate.newLatLngZoom(target, zoom),
    );
  }

  @override
  void showCampus() =>
      _controller?.animateCamera(CameraUpdate.newCameraPosition(_campusCamera));

  @override
  void fit(List<LatLng> points) {
    final latitudes = points.map((p) => p.latitude);
    final longitudes = points.map((p) => p.longitude);
    _controller?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            latitudes.reduce(math.min),
            longitudes.reduce(math.min),
          ),
          northeast: LatLng(
            latitudes.reduce(math.max),
            longitudes.reduce(math.max),
          ),
        ),
        // Üstte arama, altta konum kartı durur
        left: 48,
        right: 72,
        top: 150,
        bottom: 260,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MapLibreMap(
    styleString: 'assets/map/osm_style.json',
    initialCameraPosition: _campusCamera,
    minMaxZoomPreference: const MinMaxZoomPreference(11, 19),
    compassEnabled: false,
    // Kaynak yazısı ekranda sürekli görünür (campus_map_screen.dart)
    attributionButtonPosition: AttributionButtonPosition.bottomLeft,
    onMapCreated: _onMapCreated,
    onStyleLoadedCallback: () => unawaited(_onStyleLoaded()),
    onMapClick: (_, _) => widget.onMapTap(),
  );
}

String _iconName(LocationType type, bool selected) =>
    'place-${type.name}${selected ? '-selected' : ''}';

Future<Uint8List> _drawImage(
  Size size,
  double ratio,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder)..scale(ratio));
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * ratio).ceil(),
    (size.height * ratio).ceil(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Türün renginde daire içinde simge; seçili olan daha büyüktür.
Future<Uint8List> _drawIcon(LocationType type, bool selected, double ratio) {
  final size = selected ? 46.0 : 34.0;
  final center = Offset(size / 2, size / 2);
  final icon = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(type.icon.codePoint),
      style: TextStyle(
        fontFamily: type.icon.fontFamily,
        fontSize: size * 0.52,
        color: Colors.white,
      ),
    ),
  )..layout();
  return _drawImage(Size.square(size), ratio, (canvas) {
    canvas
      ..drawCircle(center, size / 2, Paint()..color = Colors.white)
      ..drawCircle(center, size / 2 - 2.5, Paint()..color = type.color);
    icon.paint(canvas, center - Offset(icon.width / 2, icon.height / 2));
  });
}

Future<Uint8List> _drawLabel(String name, double ratio) {
  TextPainter painter(Paint? outline) => TextPainter(
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 2,
    ellipsis: '…',
    text: TextSpan(
      text: name,
      style: TextStyle(
        fontSize: 12,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: outline == null ? const Color(0xFF18181B) : null,
        foreground: outline,
      ),
    ),
  )..layout(maxWidth: 116);
  final text = painter(null);
  final halo = painter(
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white,
  );
  return _drawImage(Size(text.width + 4, text.height + 4), ratio, (canvas) {
    halo.paint(canvas, const Offset(2, 2));
    text.paint(canvas, const Offset(2, 2));
  });
}
