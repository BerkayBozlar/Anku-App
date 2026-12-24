import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

/// Haritadaki işaret türleri (docs/api-sozlesmesi.md, 7. hafta).
enum LocationType {
  academic('Academic', 'Akademik', Icons.school, Color(0xFF1D4ED8)),
  administrative('Administrative', 'İdari', Icons.apartment, Color(0xFF52525B)),
  library('Library', 'Kütüphane', Icons.local_library, Color(0xFF7E22CE)),
  food('Food', 'Yeme içme', Icons.restaurant, Color(0xFFC2410C)),
  sports('Sports', 'Spor', Icons.sports_soccer, Color(0xFF15803D)),
  culture('Culture', 'Kültür', Icons.museum, Color(0xFFBE185D)),
  service('Service', 'Hizmet', Icons.atm, Color(0xFF0F766E)),
  other('', 'Diğer', Icons.place, Color(0xFF3F3F46));

  const LocationType(this.apiName, this.label, this.icon, this.color);

  final String apiName;
  final String label;
  final IconData icon;
  final Color color;

  static LocationType fromApi(String? value) => values.firstWhere(
    (type) => type.apiName == value,
    orElse: () => LocationType.other,
  );
}

enum WheelchairAccess {
  yes('Yes', 'Tekerlekli sandalyeye uygun'),
  limited('Limited', 'Tekerlekli sandalyeyle kısmen erişilebilir'),
  no('No', 'Tekerlekli sandalyeye uygun değil'),
  unknown('Unknown', '');

  const WheelchairAccess(this.apiName, this.label);

  final String apiName;
  final String label;

  static WheelchairAccess fromApi(String? value) => values.firstWhere(
    (access) => access.apiName == value,
    orElse: () => WheelchairAccess.unknown,
  );
}

/// `/api/campus-locations` kaydı.
class CampusLocation {
  const CampusLocation({
    required this.id,
    required this.name,
    required this.type,
    required this.position,
    this.description,
    this.wheelchairAccess = WheelchairAccess.unknown,
    this.accessibilityInfo,
  });

  /// Koordinatı olmayan (haritada gösterilemeyen) kayıtlarda `null` döner.
  static CampusLocation? fromJson(Map<String, dynamic> json) {
    final latitude = json['latitude'] as num?;
    final longitude = json['longitude'] as num?;
    if (latitude == null || longitude == null) return null;
    return CampusLocation(
      id: json['id'] as int,
      name: json['name'] as String,
      type: LocationType.fromApi(json['type'] as String?),
      description: json['description'] as String?,
      position: LatLng(latitude.toDouble(), longitude.toDouble()),
      wheelchairAccess: WheelchairAccess.fromApi(
        json['wheelchairAccess'] as String?,
      ),
      accessibilityInfo: json['accessibilityInfo'] as String?,
    );
  }

  final int id;
  final String name;
  final LocationType type;
  final String? description;
  final LatLng position;
  final WheelchairAccess wheelchairAccess;
  final String? accessibilityInfo;

  /// Aranan her kelime ad, tür veya açıklamada geçmelidir; büyük/küçük harf
  /// ve Türkçe harf farkı gözetilmez (`kutuphane` = `KÜTÜPHANE`).
  bool matches(String search) {
    final target = _fold('$name ${type.label} ${description ?? ''}');
    return _fold(search).split(RegExp(r'\s+')).every(target.contains);
  }
}

const _turkishLetters = {
  'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', //
  'â': 'a', 'î': 'i', 'û': 'u',
};

String _fold(String text) => text
    // Dart'ta 'İ' küçültülünce iki karaktere ayrılır
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAllMapped(
      RegExp('[${_turkishLetters.keys.join()}]'),
      (match) => _turkishLetters[match[0]]!,
    );
