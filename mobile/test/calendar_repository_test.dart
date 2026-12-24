import 'package:anku_app/core/campus_time.dart';
import 'package:anku_app/core/network/api_exception.dart';
import 'package:anku_app/features/calendar/calendar_models.dart';
import 'package:anku_app/features/calendar/calendar_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';
import 'week6_helpers.dart';

CalendarRepository _repository(RecordingAdapter adapter) => CalendarRepository(
  Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = adapter,
);

CalendarEntry _entry(String start, String end) =>
    CalendarEntry.fromJson(calendarJson(1, 'Sınav', start, end));

void main() {
  test('bütün sayfalar aynı akademik yıldan alınır', () async {
    final adapter = RecordingAdapter((options) {
      final page = options.queryParameters['page'] as int;
      return (
        200,
        {
          'items': [
            for (var i = 0; i < (page == 1 ? 100 : 5); i++)
              calendarJson(
                page * 1000 + i,
                'Kayıt',
                '2027-01-02',
                '2027-01-02',
              ),
          ],
          'totalCount': 105,
          'academicYear': '2026-2027',
        },
      );
    });

    final calendar = await _repository(adapter).load();

    expect(calendar.entries, hasLength(105));
    expect(calendar.academicYear, '2026-2027');
    expect(adapter.requests, hasLength(2));
    expect(
      adapter.requests.first.queryParameters.containsKey('academicYear'),
      isFalse,
    );
    expect(adapter.requests.last.queryParameters['academicYear'], '2026-2027');
  });

  test('günler saat dilimiyle kaymaz', () {
    final entry = _entry('2027-01-02', '2027-01-15');
    expect(entry.startDate, DateTime.utc(2027, 1, 2));
    expect(entry.endDate, DateTime.utc(2027, 1, 15));
  });

  test('boş yıl ve yıllar listesi', () async {
    final adapter = RecordingAdapter(
      (options) => options.path.endsWith('/years')
          ? (200, ['2026-2027', '2025-2026'])
          : (
              200,
              {
                'items': <Object>[],
                'totalCount': 0,
                'academicYear': '2025-2026',
              },
            ),
    );
    final repository = _repository(adapter);

    expect(await repository.years(), ['2026-2027', '2025-2026']);
    final calendar = await repository.load(academicYear: '2025-2026');
    expect(calendar.entries, isEmpty);
    expect(adapter.requests.last.queryParameters['academicYear'], '2025-2026');
  });

  test('bozuk yanıt Türkçe hataya çevrilir', () {
    final adapter = RecordingAdapter((_) => (200, {'items': null}));
    expect(_repository(adapter).load(), throwsA(isA<ApiException>()));
  });

  test('kalan gün durumu', () {
    final entry = _entry('2026-11-16', '2026-11-22');
    expect(entry.statusOn(DateTime.utc(2026, 11, 10)), '6 gün kaldı');
    expect(entry.statusOn(DateTime.utc(2026, 11, 15)), 'Yarın');
    expect(entry.statusOn(DateTime.utc(2026, 11, 16)), 'Bugün başlıyor');
    expect(entry.statusOn(DateTime.utc(2026, 11, 18)), 'Devam ediyor');
    expect(entry.statusOn(DateTime.utc(2026, 11, 22)), 'Son gün');
    expect(entry.statusOn(DateTime.utc(2026, 11, 23)), 'Geçti');
    expect(
      _entry('2026-11-16', '2026-11-16').statusOn(DateTime.utc(2026, 11, 16)),
      'Bugün',
    );
  });

  test('duvar saati Türkiye saatiyle gerçek ana çevrilir', () {
    expect(
      campusInstant(DateTime.utc(2027, 1, 2, 9)).toUtc(),
      DateTime.utc(2027, 1, 2, 6),
    );
  });
}
