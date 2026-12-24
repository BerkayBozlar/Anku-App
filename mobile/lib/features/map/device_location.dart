import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

class DevicePosition {
  const DevicePosition(this.point, {this.accuracy = 0});

  final LatLng point;

  /// Olası sapma, metre.
  final double accuracy;
}

enum LocationProblem {
  serviceOff('Telefonun konum özelliği kapalı.', opensSettings: true),
  denied('Konumunuzu göstermek için konum izni gerekiyor.'),
  deniedForever(
    'Konum izni kapalı. Uygulama ayarlarından açabilirsiniz.',
    opensSettings: true,
  ),
  unavailable('Konumunuz alınamadı. Açık alanda yeniden deneyin.');

  const LocationProblem(this.message, {this.opensSettings = false});

  final String message;

  /// Sorun ancak telefon ayarlarından çözülebilir.
  final bool opensSettings;
}

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;
}

/// Telefonun GPS konumu. Konum yalnızca cihazda kullanılır, sunucuya gitmez.
class DeviceLocation {
  /// Konum açık değilse veya izin verilmezse [LocationException] fırlatır.
  Future<void> ensureAllowed() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationProblem.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(LocationProblem.deniedForever);
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw const LocationException(LocationProblem.denied);
    }
  }

  /// Google'ın "Konum doğruluğu" önerisi reddedildi; yalnız telefonun GPS'i.
  bool _gpsOnly = false;

  Stream<DevicePosition> watch() {
    StreamSubscription<Position>? positions;
    late final StreamController<DevicePosition> controller;

    void listen() {
      positions =
          Geolocator.getPositionStream(
            locationSettings: defaultTargetPlatform == TargetPlatform.android
                ? AndroidSettings(
                    accuracy: LocationAccuracy.high,
                    distanceFilter: 5,
                    forceLocationManager: _gpsOnly,
                  )
                : const LocationSettings(
                    accuracy: LocationAccuracy.high,
                    distanceFilter: 5,
                  ),
          ).listen(
            (position) => controller.add(
              DevicePosition(
                LatLng(position.latitude, position.longitude),
                accuracy: position.accuracy,
              ),
            ),
            onError: (Object error) async {
              await positions?.cancel();
              positions = null;
              if (error is LocationServiceDisabledException &&
                  !_gpsOnly &&
                  await Geolocator.isLocationServiceEnabled()) {
                _gpsOnly = true;
                if (controller.hasListener) listen();
              } else if (controller.hasListener) {
                controller.addError(error);
              }
            },
          );
    }

    controller = StreamController<DevicePosition>(
      onListen: listen,
      onCancel: () => positions?.cancel(),
    );
    return controller.stream;
  }

  Future<void> openSettings(LocationProblem problem) async {
    if (problem == LocationProblem.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}

final deviceLocationProvider = Provider<DeviceLocation>(
  (ref) => DeviceLocation(),
);
