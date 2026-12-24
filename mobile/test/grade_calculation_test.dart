import 'dart:convert';

import 'package:anku_app/features/grades/grade_calculation.dart';
import 'package:flutter_test/flutter_test.dart';

GradeResult _calculate(
  List<(String, String)> items, {
  String weight = '60',
  String score = '',
  String barrier = '',
  String target = '',
}) => calculateGrades(
  GradeSheet(
    items: [for (final (w, s) in items) GradeItem(weight: w, score: s)],
    finalWeight: weight,
    finalScore: score,
    barrier: barrier,
    target: target,
  ),
);

void main() {
  test('ağırlıklı ders notu', () {
    final result = _calculate([('40', '50')], score: '80');
    expect(result.overall, closeTo(68, 1e-9));
    expect(result.average, closeTo(50, 1e-9));
  });

  test('sınırsız kalem toplanır', () {
    final result = _calculate(
      List.filled(50, ('1', '70')),
      weight: '50',
      score: '90',
    );
    expect(result.weightsComplete, isTrue);
    expect(result.overall, closeTo(80, 1e-9));
  });

  test('ondalıklı ağırlıkların toplamı 100 sayılır', () {
    final result = _calculate(
      [('33,3', '60'), ('33.3', '60'), ('0,1', '60')],
      weight: '33,3',
      score: '60',
    );
    expect(result.weightsComplete, isTrue);
    expect(result.overall, closeTo(60, 1e-9));
  });

  test('hedef için gereken final', () {
    final result = _calculate([('40', '50')], target: '60');
    expect(result.targetStatus, TargetStatus.reachable);
    // (60 - 20) / 0,6 = 66,666… hedefin altında kalmamak için yukarı yuvarlanır
    expect(result.neededFinal, 66.67);
    expect(result.neededByBarrier, isFalse);
    expect(result.highestOverall, closeTo(80, 1e-9));
    expect(20 + 0.6 * result.neededFinal!, greaterThanOrEqualTo(60));
  });

  test('tam sınırdaki hedef ulaşılabilir, üstü ulaşılamaz', () {
    final edge = _calculate([('40', '50')], target: '80');
    expect(edge.targetStatus, TargetStatus.reachable);
    expect(edge.neededFinal, 100);
    final over = _calculate([('40', '50')], target: '80,1');
    expect(over.targetStatus, TargetStatus.unreachable);
    expect(over.neededFinal, isNull);
  });

  test('baraj gereken notu yükseltir', () {
    final result = _calculate([('40', '90')], target: '60', barrier: '50');
    // Hedef için 40 yeterli ama baraj 50
    expect(result.neededFinal, 50);
    expect(result.neededByBarrier, isTrue);
  });

  test('hedefe finalsiz ulaşıldıysa baraj yine de istenir', () {
    final free = _calculate([('60', '100')], weight: '40', target: '50');
    expect(free.targetStatus, TargetStatus.guaranteed);
    expect(free.neededFinal, 0);
    final barrier = _calculate(
      [('60', '100')],
      weight: '40',
      target: '50',
      barrier: '45',
    );
    expect(barrier.targetStatus, TargetStatus.reachable);
    expect(barrier.neededFinal, 45);
  });

  test('ortalama yetse de baraj altı hedefe ulaşmış sayılmaz', () {
    final failed = _calculate(
      [('40', '100')],
      score: '49',
      barrier: '50',
      target: '60',
    );
    expect(failed.overall, closeTo(69.4, 1e-9));
    expect(failed.barrierPassed, isFalse);
    expect(failed.targetMet, isFalse);
    final passed = _calculate(
      [('40', '100')],
      score: '50',
      barrier: '50',
      target: '60',
    );
    expect(passed.barrierPassed, isTrue);
    expect(passed.targetMet, isTrue);
  });

  test('ağırlık toplamı 100 değilse veya not eksikse sonuç çıkmaz', () {
    final weights = _calculate([('30', '50')], score: '80', target: '60');
    expect(weights.weightsComplete, isFalse);
    expect(weights.overall, isNull);
    expect(weights.targetStatus, isNull);
    expect(weights.average, closeTo(50, 1e-9));
    final missing = _calculate([('20', '50'), ('20', '')], target: '60');
    expect(missing.missingScores, 1);
    expect(missing.targetStatus, isNull);
  });

  test('boş satır yok sayılır, ağırlıksız not hatadır', () {
    expect(_calculate([('40', '50'), ('', '')], score: '50').overall, 50);
    expect(_calculate([('', '50')]).hasInvalidField, isTrue);
    for (final bad in ['101', 'abc', '1,2,3']) {
      expect(_calculate([('40', bad)]).hasInvalidField, isTrue, reason: bad);
    }
    expect(_calculate([('0', '50')]).hasInvalidField, isTrue);
    expect(_calculate([('40', '50')], weight: '').hasInvalidField, isTrue);
  });

  test('biçim ve kayıt', () {
    expect(formatGrade(66.67), '66,67');
    expect(formatGrade(70.5), '70,5');
    expect(formatGrade(100), '100');
    expect(formatGrade(0), '0');
    const sheet = GradeSheet(
      items: [GradeItem(name: 'Ödev', weight: '12,5', score: '')],
      finalWeight: '50',
      barrier: '45',
    );
    final copy = GradeSheet.fromJson(
      jsonDecode(jsonEncode(sheet)) as Map<String, dynamic>,
    );
    expect(copy.toJson(), sheet.toJson());
  });
}
