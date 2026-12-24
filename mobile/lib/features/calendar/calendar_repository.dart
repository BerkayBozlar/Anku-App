import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import 'calendar_models.dart';

/// `/api/academic-calendar` okuma uç noktaları. Hatalar [ApiException] olarak
/// döner.
class CalendarRepository {
  CalendarRepository(this._dio);

  static const _pageSize = 100;
  static const _notFound = 'Akademik takvim bulunamadı.';

  final Dio _dio;

  /// Kaydı bulunan akademik yıllar, en yeni önce.
  Future<List<String>> years() => guardApi(() async {
    final response = await _dio.get<List<dynamic>>(
      '/api/academic-calendar/years',
    );
    return [for (final year in response.data!) year as String];
  }, notFound: _notFound);

  /// Yılın bütün sayfaları; [academicYear] verilmezse API içinde bulunulan yılı
  /// seçer.
  Future<AcademicCalendar> load({String? academicYear}) => guardApi(() async {
    final entries = <int, CalendarEntry>{};
    var year = academicYear;
    for (var page = 1; ; page++) {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/academic-calendar',
        queryParameters: {
          'academicYear': ?year,
          'page': page,
          'pageSize': _pageSize,
        },
      );
      final data = response.data!;
      final items = data['items'] as List<dynamic>;
      for (final item in items) {
        final entry = CalendarEntry.fromJson(item as Map<String, dynamic>);
        entries[entry.id] = entry;
      }
      year = data['academicYear'] as String;
      if (items.isEmpty || page * _pageSize >= (data['totalCount'] as int)) {
        return AcademicCalendar(
          academicYear: year,
          entries: entries.values.toList(),
        );
      }
    }
  }, notFound: _notFound);
}

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => CalendarRepository(ref.watch(dioProvider)),
);

final calendarYearsProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(calendarRepositoryProvider).years(),
  retry: (_, _) => null,
);

/// Aile anahtarı akademik yıldır; `null` = içinde bulunulan yıl.
final academicCalendarProvider = FutureProvider.autoDispose
    .family<AcademicCalendar, String?>(
      (ref, year) =>
          ref.watch(calendarRepositoryProvider).load(academicYear: year),
      retry: (_, _) => null,
    );
