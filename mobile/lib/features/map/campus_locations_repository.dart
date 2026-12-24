import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'campus_location.dart';

/// `/api/campus-locations` okuma uç noktası. Hatalar [ApiException] olarak
/// döner.
class CampusLocationsRepository {
  CampusLocationsRepository(this._dio);

  final Dio _dio;

  /// Haritada gösterilebilen bütün konumlar, ada göre sıralı.
  Future<List<CampusLocation>> list() => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/campus-locations',
    );
    return [
      for (final item in response.data!['items'] as List<dynamic>)
        ?CampusLocation.fromJson(item as Map<String, dynamic>),
    ];
  }, notFound: 'Kampüs konumları bulunamadı.');
}

final campusLocationsRepositoryProvider = Provider<CampusLocationsRepository>(
  (ref) => CampusLocationsRepository(ref.watch(dioProvider)),
);

final campusLocationsProvider =
    FutureProvider.autoDispose<List<CampusLocation>>(
      (ref) => ref.watch(campusLocationsRepositoryProvider).list(),
      retry: (_, _) => null,
    );
