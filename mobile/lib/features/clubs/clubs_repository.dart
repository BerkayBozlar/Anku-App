import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'club_models.dart';

class ClubsRepository {
  ClubsRepository(this._dio);

  final Dio _dio;

  Future<List<Club>> list() async {
    final response = await _dio.get<List<dynamic>>('/api/clubs');
    return [
      for (final item in response.data ?? const [])
        Club.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<Club> get(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/api/clubs/$id');
    return Club.fromJson(response.data!);
  }

  /// Yalnız öğrenci; aynı istek yinelenirse sonuç değişmez.
  Future<void> setFollowing(int id, {required bool following}) => guardApi(
    () => _dio.request<void>(
      '/api/clubs/$id/follow',
      options: Options(method: following ? 'PUT' : 'DELETE'),
    ),
    notFound: 'Kulüp bulunamadı. Kaldırılmış olabilir.',
  );
}

final clubsRepositoryProvider = Provider<ClubsRepository>(
  (ref) => ClubsRepository(ref.watch(dioProvider)),
);

/// Keşfet ekranındaki liste ve etkinlik formundaki kulüp seçimi için.
final clubsProvider = FutureProvider.autoDispose<List<Club>>(
  (ref) => ref.watch(clubsRepositoryProvider).list(),
  retry: (_, _) => null,
);

final clubDetailsProvider = FutureProvider.autoDispose.family<Club, int>(
  (ref, id) => ref.watch(clubsRepositoryProvider).get(id),
  retry: (_, _) => null,
);
