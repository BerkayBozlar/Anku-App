import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'campus_location.dart';
import 'campus_locations_repository.dart';
import 'campus_map_view.dart';
import 'campus_route.dart';
import 'device_location.dart';

/// Tandoğan haritası: bina/tesis işaretleri, arama, GPS konumu ve yürüyüş yolu.
class CampusMapScreen extends ConsumerStatefulWidget {
  const CampusMapScreen({super.key});

  @override
  ConsumerState<CampusMapScreen> createState() => _CampusMapScreenState();
}

class _CampusMapScreenState extends ConsumerState<CampusMapScreen> {
  static const _firstFixTimeout = Duration(seconds: 20);

  /// Hedefe bu kadar yaklaşınca varılmış sayılır (bina merkezleri için).
  static const _arrivalDistance = 25.0;

  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  CampusMapCamera? _camera;
  StreamSubscription<DevicePosition>? _positions;
  Completer<DevicePosition>? _firstFix;

  LocationType? _type;
  int? _selectedId;
  DevicePosition? _position;
  WalkwayGraph? _graph;
  CampusRoute? _route;

  /// Kullanıcı konumunu açtı; ekran görünürken GPS dinlenir.
  bool _tracking = false;
  bool _visible = true;
  bool _inForeground = true;
  bool _locating = false;
  bool _is3D = true;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
    _lifecycle = AppLifecycleListener(
      onHide: () => _updateTracking(inForeground: false),
      onShow: () => _updateTracking(inForeground: true),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Başka sekmeye geçilince bu ekran açık kalır; GPS pili tüketmesin
    _updateTracking(visible: TickerMode.valuesOf(context).enabled);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _positions?.cancel();
    _searchText.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _updateTracking({bool? visible, bool? inForeground}) {
    _visible = visible ?? _visible;
    _inForeground = inForeground ?? _inForeground;
    // İzin penceresi uygulamayı arka plana alabilir; ilk konum beklenirken kesme
    if (_tracking && _visible && _inForeground) {
      _positions ??= ref
          .read(deviceLocationProvider)
          .watch()
          .listen(_onPosition, onError: _onPositionError);
    } else {
      _positions?.cancel();
      _positions = null;
    }
  }

  void _onPosition(DevicePosition position) {
    if (!mounted) return;
    setState(() {
      _position = position;
      if (_route != null) _route = _routeTo(_selected);
    });
    final firstFix = _firstFix;
    if (firstFix != null && !firstFix.isCompleted) firstFix.complete(position);
  }

  void _onPositionError(Object error) {
    _stopTracking();
    final firstFix = _firstFix;
    if (firstFix != null && !firstFix.isCompleted) {
      firstFix.completeError(error);
    } else if (mounted) {
      // Kullanıcı gezerken konumu kapattı: eski nokta güncelmiş gibi kalmasın
      setState(() {
        _position = null;
        _route = null;
      });
      _showProblem(LocationProblem.unavailable);
    }
  }

  void _stopTracking() {
    _tracking = false;
    _positions?.cancel();
    _positions = null;
  }

  /// İzni alır ve konum gelene kadar bekler; olmazsa nedenini gösterir.
  Future<DevicePosition?> _locate() async {
    if (_tracking && _position != null) return _position;
    if (_locating) return null;
    setState(() => _locating = true);
    try {
      await ref.read(deviceLocationProvider).ensureAllowed();
      if (!mounted) return null;
      final firstFix = _firstFix = Completer<DevicePosition>();
      _tracking = true;
      _updateTracking();
      return await firstFix.future.timeout(_firstFixTimeout);
    } on LocationException catch (error) {
      _stopTracking();
      _showProblem(error.problem);
    } on Object {
      // Zaman aşımı veya konum servisinin hatası
      _stopTracking();
      _showProblem(LocationProblem.unavailable);
    } finally {
      _firstFix = null;
      if (mounted) setState(() => _locating = false);
    }
    return null;
  }

  void _showProblem(LocationProblem problem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(problem.message),
          action: problem.opensSettings
              ? SnackBarAction(
                  label: 'Ayarlar',
                  onPressed: () =>
                      ref.read(deviceLocationProvider).openSettings(problem),
                )
              : null,
        ),
      );
  }

  List<CampusLocation> get _locations =>
      ref.read(campusLocationsProvider).value ?? const [];

  CampusLocation? get _selected {
    for (final location in _locations) {
      if (location.id == _selectedId) return location;
    }
    return null;
  }

  CampusRoute? _routeTo(CampusLocation? target) {
    final position = _position;
    if (target == null || position == null) return null;
    return _graph?.route(position.point, target.position) ??
        CampusRoute.direct(position.point, target.position);
  }

  Future<void> _showMyLocation() async {
    final position = await _locate();
    if (position != null) _camera?.moveTo(position.point, zoom: 17);
  }

  Future<void> _startRoute() async {
    final targetId = _selectedId;
    final position = await _locate();
    if (position == null || !mounted) return;
    try {
      _graph ??= await ref.read(walkwayGraphProvider.future);
    } on Object {
      // Yol verisi okunamazsa düz çizgiyle yön gösterilir
    }
    if (!mounted || _selectedId != targetId) return;
    final route = _routeTo(_selected);
    if (route == null) return;
    setState(() => _route = route);
    _camera?.fit(route.points);
  }

  void _select(CampusLocation? location) {
    _searchFocus.unfocus();
    setState(() {
      if (location?.id != _selectedId) _route = null;
      _selectedId = location?.id;
      // Aramadan seçilen yer, tür süzgeci yüzünden gizli kalmasın
      if (_type != null && location != null && location.type != _type) {
        _type = null;
      }
    });
    if (location != null) _camera?.moveTo(location.position, zoom: 17);
  }

  void _setType(LocationType? type) => setState(() {
    _type = type;
    if (type != null && _selected?.type != type) {
      _selectedId = null;
      _route = null;
    }
  });

  @override
  Widget build(BuildContext context) {
    final locations = ref.watch(campusLocationsProvider);
    final all = locations.value ?? const <CampusLocation>[];
    final search = _searchText.text.trim();
    final searching = _searchFocus.hasFocus && search.isNotEmpty;
    final selected = _selected;

    return Scaffold(
      appBar: AppBar(title: const Text('Tandoğan Kampüsü')),
      body: Stack(
        children: [
          Positioned.fill(
            child: ref.watch(campusMapBuilderProvider)(
              data: CampusMapData(
                locations: [
                  for (final location in all)
                    if (_type == null || location.type == _type) location,
                ],
                selectedId: _selectedId,
                userPosition: _position?.point,
                route: _route,
                is3D: _is3D,
              ),
              onLocationTap: (id) {
                for (final location in _locations) {
                  if (location.id == id) _select(location);
                }
              },
              onMapTap: _searchFocus.unfocus,
              onReady: (camera) => _camera = camera,
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _searchField(),
                    const SizedBox(height: 8),
                    if (searching)
                      Flexible(child: _searchResults(all, search))
                    else ...[
                      // Yatay ekranda yer konum kartına kalsın
                      if (selected == null || constraints.maxHeight > 420)
                        _typeFilter(all),
                      if (locations.isLoading) const LinearProgressIndicator(),
                      if (locations.hasError && !locations.isLoading)
                        _loadError(locations.error!),
                      Expanded(child: _bottomArea(selected)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() => Material(
    elevation: 2,
    borderRadius: BorderRadius.circular(28),
    color: Theme.of(context).colorScheme.surface,
    child: TextField(
      controller: _searchText,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Bina, bölüm veya tesis ara',
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchText.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                icon: const Icon(Icons.clear),
                onPressed: () => setState(_searchText.clear),
              ),
      ),
    ),
  );

  Widget _searchResults(List<CampusLocation> all, String search) {
    final results = all.where((l) => l.matches(search)).toList();
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: results.isEmpty
          ? const ListTile(title: Text('Aramanıza uygun yer bulunamadı.'))
          : ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: results.length,
              itemBuilder: (context, index) {
                final location = results[index];
                return ListTile(
                  leading: Icon(location.type.icon, color: location.type.color),
                  title: Text(location.name),
                  subtitle: Text(
                    location.description ?? location.type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _select(location),
                );
              },
            ),
    );
  }

  Widget _typeFilter(List<CampusLocation> all) {
    final present = {for (final location in all) location.type};
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final type in LocationType.values)
            if (present.contains(type))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(type.label),
                  avatar: Icon(type.icon, color: type.color, size: 18),
                  showCheckmark: false,
                  selected: _type == type,
                  onSelected: (selected) => _setType(selected ? type : null),
                ),
              ),
        ],
      ),
    );
  }

  Widget _loadError(Object error) => Card(
    child: ListTile(
      leading: const Icon(Icons.cloud_off_outlined),
      title: Text(error.toString()),
      trailing: TextButton(
        onPressed: () => ref.invalidate(campusLocationsProvider),
        child: const Text('Tekrar dene'),
      ),
    ),
  );

  Widget _bottomArea(CampusLocation? selected) => LayoutBuilder(
    builder: (context, constraints) => Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Klavye veya yatay ekran yer bırakmazsa düğmeler gizlenir
        if (constraints.maxHeight > 260 ||
            (selected == null && constraints.maxHeight > 130))
          _mapButtons(
            with3D: constraints.maxHeight > (selected == null ? 190 : 320),
          ),
        if (selected != null)
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _LocationCard(
                location: selected,
                route: _route,
                accuracy: _position?.accuracy ?? 0,
                arrived:
                    _route != null &&
                    distanceBetween(_position!.point, selected.position) <
                        _arrivalDistance,
                locating: _locating,
                onRoute: _startRoute,
                onEndRoute: () => setState(() => _route = null),
                onClose: () => _select(null),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _mapButtons({required bool with3D}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Expanded(
          child: Align(alignment: Alignment.bottomLeft, child: _Attribution()),
        ),
        const SizedBox(width: 8),
        Column(
          children: [
            if (with3D) ...[
              FloatingActionButton.small(
                heroTag: 'campus-3d',
                tooltip: _is3D ? 'Düz haritaya geç' : '3B haritaya geç',
                onPressed: () => setState(() => _is3D = !_is3D),
                child: Text(_is3D ? '2B' : '3B'),
              ),
              const SizedBox(height: 8),
            ],
            FloatingActionButton.small(
              heroTag: 'campus-center',
              tooltip: 'Kampüse dön',
              onPressed: () => _camera?.showCampus(),
              child: const Icon(Icons.school_outlined),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              heroTag: 'campus-my-location',
              tooltip: 'Konumumu göster',
              onPressed: _locating ? null : _showMyLocation,
              child: _locating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ],
        ),
      ],
    ),
  );
}

/// OSM lisansı kaynağın haritada görünmesini ister.
class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Color(0xCCFFFFFF)),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        '© OpenStreetMap katkıcıları',
        style: TextStyle(fontSize: 11, color: Color(0xFF18181B)),
      ),
    ),
  );
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.location,
    required this.route,
    required this.accuracy,
    required this.arrived,
    required this.locating,
    required this.onRoute,
    required this.onEndRoute,
    required this.onClose,
  });

  final CampusLocation location;
  final CampusRoute? route;
  final double accuracy;
  final bool arrived;
  final bool locating;
  final VoidCallback onRoute;
  final VoidCallback onEndRoute;
  final VoidCallback onClose;

  static String _distance(double meters) => meters < 1000
      ? '${meters.round()} m'
      : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = this.route;
    final accessibility = [
      if (location.wheelchairAccess != WheelchairAccess.unknown)
        location.wheelchairAccess.label,
      ?location.accessibilityInfo,
    ].join('. ');

    return Card(
      margin: EdgeInsets.zero,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(location.type.icon, color: location.type.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    location.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (route == null) ...[
                    Text(location.description ?? location.type.label),
                    if (accessibility.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.accessible, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              accessibility,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ] else ...[
                    Text(
                      arrived
                          ? 'Hedefe ulaştınız.'
                          : route.isDirect
                          ? 'Kuş uçuşu ${_distance(route.meters)}'
                          : '${_distance(route.meters)} · yaklaşık '
                                '${route.minutes} dk yürüyüş',
                      style: theme.textTheme.titleSmall,
                    ),
                    if (route.isDirect && !arrived)
                      const Text(
                        'Kampüs çevresinin dışındasınız; çizgi yalnızca yönü '
                        'gösterir. Yaklaşınca yürüyüş yolu çizilir.',
                      ),
                    if (route.hasSteps) const Text('Bu yolda merdiven var.'),
                    if (accuracy > 50)
                      Text(
                        'Konumunuz yaklaşık (±${accuracy.round()} m).',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                  const SizedBox(height: 12),
                  if (route == null)
                    FilledButton.icon(
                      onPressed: locating ? null : onRoute,
                      icon: const Icon(Icons.directions_walk),
                      label: Text(locating ? 'Konum alınıyor…' : 'Yol tarifi'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: onEndRoute,
                      icon: const Icon(Icons.close),
                      label: const Text('Yol tarifini bitir'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
