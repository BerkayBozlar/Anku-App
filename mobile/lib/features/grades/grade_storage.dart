import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'grade_calculation.dart';

/// Son hesabı cihazda tutar; uygulama kapanınca girilenler kaybolmaz.
class GradeStorage {
  static const _key = 'grade_sheet';

  Future<void> _queue = Future.value();

  Future<GradeSheet> read() async {
    // Ekran hemen yeniden açılırsa son yazma tamamlansın
    await _queue;
    final raw = await SharedPreferencesAsync().getString(_key);
    if (raw == null) return GradeSheet.initial;
    try {
      return GradeSheet.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      // Bozuk kayıt ekranı kilitlemesin
      return GradeSheet.initial;
    }
  }

  /// Yazmalar sırayla yapılır; hızlı girişte eski değer yenisini ezmez.
  Future<void> write(GradeSheet sheet) => _queue = _queue.then((_) async {
    try {
      await SharedPreferencesAsync().setString(_key, jsonEncode(sheet));
    } on Exception {
      // Taslak saklanamasa da hesaplama çalışmaya devam eder
    }
  });
}

final gradeStorageProvider = Provider<GradeStorage>((ref) => GradeStorage());

final savedGradeSheetProvider = FutureProvider.autoDispose<GradeSheet>(
  (ref) => ref.watch(gradeStorageProvider).read(),
  retry: (_, _) => null,
);
