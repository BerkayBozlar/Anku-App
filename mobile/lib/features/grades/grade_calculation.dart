import 'dart:math' as math;

/// Kullanıcının yazdığı sayı; virgül ve nokta kabul edilir. Boşsa veya sayı
/// değilse `null`.
double? parseGrade(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

/// `72,5`; gereksiz sıfırlar yazılmaz.
String formatGrade(double value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

/// Final dışındaki bir değerlendirme: vize, ödev, proje, quiz…
class GradeItem {
  const GradeItem({this.name = '', this.weight = '', this.score = ''});

  factory GradeItem.fromJson(Map<String, dynamic> json) => GradeItem(
    name: json['name'] as String,
    weight: json['weight'] as String,
    score: json['score'] as String,
  );

  final String name;

  /// Alanlar yazıldığı gibi saklanır; yarım kalan giriş kaybolmaz.
  final String weight;
  final String score;

  bool get isEmpty => weight.trim().isEmpty && score.trim().isEmpty;

  Map<String, dynamic> toJson() => {
    'name': name,
    'weight': weight,
    'score': score,
  };
}

/// Hesaplayıcıya girilen her şey.
class GradeSheet {
  const GradeSheet({
    this.items = const [],
    this.finalWeight = '',
    this.finalScore = '',
    this.barrier = '',
    this.target = '',
  });

  factory GradeSheet.fromJson(Map<String, dynamic> json) => GradeSheet(
    items: [
      for (final item in json['items'] as List<dynamic>)
        GradeItem.fromJson(item as Map<String, dynamic>),
    ],
    finalWeight: json['finalWeight'] as String,
    finalScore: json['finalScore'] as String,
    barrier: json['barrier'] as String,
    target: json['target'] as String,
  );

  /// İlk açılıştaki örnek; oranlar derse göre değiştirilir.
  static const initial = GradeSheet(
    items: [GradeItem(name: 'Vize', weight: '40')],
    finalWeight: '60',
  );

  final List<GradeItem> items;
  final String finalWeight;
  final String finalScore;

  /// Finalden alınması zorunlu en düşük not; boşsa baraj yok.
  final String barrier;

  /// Hedeflenen ders notu.
  final String target;

  Map<String, dynamic> toJson() => {
    'items': [for (final item in items) item.toJson()],
    'finalWeight': finalWeight,
    'finalScore': finalScore,
    'barrier': barrier,
    'target': target,
  };
}

/// Ağırlık alanının hatası; sorun yoksa `null`.
String? weightError(String text, {bool required = false}) {
  if (text.trim().isEmpty) return required ? 'Ağırlık girin' : null;
  final value = parseGrade(text);
  return value == null || value <= 0 || value > 100 ? '0-100 arası' : null;
}

/// Not, baraj ve hedef alanlarının hatası; boş alan geçerlidir.
String? scoreError(String text) {
  if (text.trim().isEmpty) return null;
  final value = parseGrade(text);
  return value == null || value < 0 || value > 100 ? '0-100 arası' : null;
}

enum TargetStatus {
  /// Finalden [GradeResult.neededFinal] alınırsa hedefe ulaşılır.
  reachable,

  /// Finalden 100 alınsa bile hedefe ulaşılamaz.
  unreachable,

  /// Final notu hedefi etkilemeyecek kadar yeterli puan toplandı.
  guaranteed,
}

/// [calculateGrades] sonucu. Hesaplanamayan değerler `null` kalır.
class GradeResult {
  const GradeResult({
    required this.totalWeight,
    this.hasInvalidField = false,
    this.missingScores = 0,
    this.average,
    this.overall,
    this.highestOverall,
    this.targetStatus,
    this.neededFinal,
    this.neededByBarrier = false,
    this.barrierPassed,
    this.targetMet,
  });

  /// Final dahil ağırlıkların toplamı; hesap için 100 olmalıdır.
  final double totalWeight;
  final bool hasInvalidField;

  /// Ağırlığı girilmiş ama notu girilmemiş kalem sayısı.
  final int missingScores;

  /// Notu girilen kalemlerin kendi aralarındaki ağırlıklı ortalaması.
  final double? average;

  /// Bütün notlar girildiğinde ders notu.
  final double? overall;

  /// Finalden 100 alınırsa çıkacak ders notu.
  final double? highestOverall;

  final TargetStatus? targetStatus;

  /// Hedef ve baraj için finalden gereken en düşük not.
  final double? neededFinal;

  /// Gereken notu hedef değil baraj belirliyor.
  final bool neededByBarrier;

  final bool? barrierPassed;
  final bool? targetMet;

  bool get weightsComplete => (totalWeight - 100).abs() < _tolerance;
}

const _tolerance = 1e-6;

GradeResult calculateGrades(GradeSheet sheet) {
  final items = sheet.items.where((item) => !item.isEmpty).toList();
  final invalid =
      items.any(
        (item) =>
            weightError(item.weight, required: true) != null ||
            scoreError(item.score) != null,
      ) ||
      weightError(sheet.finalWeight, required: true) != null ||
      scoreError(sheet.finalScore) != null ||
      scoreError(sheet.barrier) != null ||
      scoreError(sheet.target) != null;

  final finalWeight = parseGrade(sheet.finalWeight) ?? 0;
  final totalWeight = items.fold(
    finalWeight,
    (sum, item) => sum + (parseGrade(item.weight) ?? 0),
  );
  if (invalid) {
    return GradeResult(totalWeight: totalWeight, hasInvalidField: true);
  }

  var points = 0.0; // Ders notuna şimdiden eklenen puan
  var scoredWeight = 0.0;
  var missing = 0;
  for (final item in items) {
    final score = parseGrade(item.score);
    if (score == null) {
      missing++;
      continue;
    }
    final weight = parseGrade(item.weight)!;
    points += weight * score / 100;
    scoredWeight += weight;
  }
  final average = scoredWeight == 0 ? null : points / scoredWeight * 100;

  final complete = (totalWeight - 100).abs() < _tolerance;
  if (!complete || missing > 0) {
    return GradeResult(
      totalWeight: totalWeight,
      missingScores: missing,
      average: average,
    );
  }

  final finalScore = parseGrade(sheet.finalScore);
  final barrier = parseGrade(sheet.barrier) ?? 0;
  final target = parseGrade(sheet.target);
  final overall = finalScore == null
      ? null
      : points + finalWeight * finalScore / 100;
  final highest = points + finalWeight;

  TargetStatus? status;
  double? needed;
  var byBarrier = false;
  if (target != null) {
    final required = (target - points) / finalWeight * 100;
    if (required > 100 + _tolerance) {
      status = TargetStatus.unreachable;
    } else {
      byBarrier = barrier > required + _tolerance;
      status = required <= _tolerance && barrier == 0
          ? TargetStatus.guaranteed
          : TargetStatus.reachable;
      // Aşağı yuvarlamak hedefin altında bırakırdı: 66,666… -> 66,67
      needed = math.min(
        100,
        ((math.max(required, barrier) * 100) - _tolerance).ceil() / 100,
      );
      if (needed < 0) needed = 0;
    }
  }

  return GradeResult(
    totalWeight: totalWeight,
    average: average,
    overall: overall,
    highestOverall: highest,
    targetStatus: status,
    neededFinal: needed,
    neededByBarrier: byBarrier,
    barrierPassed: finalScore == null || barrier == 0
        ? null
        : finalScore >= barrier,
    targetMet: overall == null || target == null
        ? null
        : overall >= target - _tolerance && (finalScore ?? 0) >= barrier,
  );
}
