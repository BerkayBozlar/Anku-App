import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'document_picker.dart';
import 'participation_models.dart';

/// Öğrencinin etkinlik başvuruları (docs/api-sozlesmesi.md, 8. hafta).
class ParticipationRepository {
  ParticipationRepository(this._dio);

  final Dio _dio;

  static const _notFound = 'Etkinlik veya başvuru bulunamadı.';

  String _path(int eventId) => '/api/events/$eventId/participation';

  Future<List<EventApplication>> mine() => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/participations',
    );
    return [
      for (final item in response.data!['items'] as List<dynamic>)
        EventApplication.fromJson(item as Map<String, dynamic>),
    ];
  }, notFound: _notFound);

  Future<EventParticipation> get(int eventId) => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>(_path(eventId));
    return EventParticipation.fromJson(response.data!);
  }, notFound: _notFound);

  Future<void> apply(int eventId, {String? note}) => guardApi(
    () => _dio.post<Object>(_path(eventId), data: {'note': note}),
    notFound: _notFound,
  );

  Future<void> withdraw(int eventId) =>
      guardApi(() => _dio.delete<void>(_path(eventId)), notFound: _notFound);

  Future<void> uploadDocument(int eventId, PickedDocument document) => guardApi(
    () => _dio.put<void>(
      '${_path(eventId)}/document',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(
          document.bytes,
          filename: document.name,
        ),
      }),
    ),
    notFound: _notFound,
  );

  Future<void> deleteDocument(int eventId) => guardApi(
    () => _dio.delete<void>('${_path(eventId)}/document'),
    notFound: _notFound,
  );
}

final participationRepositoryProvider = Provider<ParticipationRepository>(
  (ref) => ParticipationRepository(ref.watch(dioProvider)),
);

final eventParticipationProvider = FutureProvider.autoDispose
    .family<EventParticipation, int>(
      (ref, eventId) => ref.watch(participationRepositoryProvider).get(eventId),
      retry: (_, _) => null,
    );

final myApplicationsProvider =
    FutureProvider.autoDispose<List<EventApplication>>(
      (ref) => ref.watch(participationRepositoryProvider).mine(),
      retry: (_, _) => null,
    );
