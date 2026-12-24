import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../discover/discovery_states.dart';
import 'grade_calculation.dart';
import 'grade_storage.dart';

class GradeCalculatorScreen extends ConsumerWidget {
  const GradeCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedGradeSheetProvider);
    return saved.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Not Hesaplama')),
        body: Center(
          child: DiscoveryMessage(
            icon: Icons.error_outline,
            message: 'Kayıtlı hesap okunamadı.',
            onRetry: () => ref.invalidate(savedGradeSheetProvider),
          ),
        ),
      ),
      data: (sheet) => _Calculator(initial: sheet),
    );
  }
}

/// Bir kalemin yazı alanları.
class _Row {
  _Row(GradeItem item)
    : name = TextEditingController(text: item.name),
      weight = TextEditingController(text: item.weight),
      score = TextEditingController(text: item.score);

  final TextEditingController name;
  final TextEditingController weight;
  final TextEditingController score;

  GradeItem get item =>
      GradeItem(name: name.text, weight: weight.text, score: score.text);

  void dispose() {
    name.dispose();
    weight.dispose();
    score.dispose();
  }
}

class _Calculator extends ConsumerStatefulWidget {
  const _Calculator({required this.initial});

  final GradeSheet initial;

  @override
  ConsumerState<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends ConsumerState<_Calculator> {
  final _rows = <_Row>[];
  final _finalWeight = TextEditingController();
  final _finalScore = TextEditingController();
  final _barrier = TextEditingController();
  final _target = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fill(widget.initial);
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    for (final field in [_finalWeight, _finalScore, _barrier, _target]) {
      field.dispose();
    }
    super.dispose();
  }

  void _fill(GradeSheet sheet) {
    _rows.addAll(sheet.items.map(_Row.new));
    _finalWeight.text = sheet.finalWeight;
    _finalScore.text = sheet.finalScore;
    _barrier.text = sheet.barrier;
    _target.text = sheet.target;
  }

  GradeSheet get _sheet => GradeSheet(
    items: [for (final row in _rows) row.item],
    finalWeight: _finalWeight.text,
    finalScore: _finalScore.text,
    barrier: _barrier.text,
    target: _target.text,
  );

  void _changed() {
    setState(() {});
    ref.read(gradeStorageProvider).write(_sheet);
  }

  void _add() {
    _rows.add(_Row(const GradeItem()));
    _changed();
  }

  void _remove(_Row row) {
    _rows.remove(row);
    _changed();
    _disposeAfterFrame([row]);
  }

  /// Alanlar ekrandan kalkmadan denetleyicileri kapatılamaz.
  void _disposeAfterFrame(List<_Row> rows) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final row in rows) {
          row.dispose();
        }
      });

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hesap temizlensin mi?'),
        content: const Text('Girdiğiniz bütün notlar ve ağırlıklar silinir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final old = _rows.toList();
    _rows.clear();
    _fill(GradeSheet.initial);
    _changed();
    _disposeAfterFrame(old);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sheet = _sheet;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Not Hesaplama'),
        actions: [
          IconButton(
            tooltip: 'Temizle',
            onPressed: _reset,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ResultCard(sheet: sheet, result: calculateGrades(sheet)),
                gap,
                Text('Dönem içi notlar', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final (index, row) in _rows.indexed) _itemCard(row, index),
                OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('Not kalemi ekle'),
                ),
                const SizedBox(height: 24),
                Text('Final ve hedef', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                _pair(
                  _number(
                    const ValueKey('final-weight'),
                    'Final ağırlığı (%)',
                    _finalWeight,
                    weightError(_finalWeight.text, required: true),
                  ),
                  _number(
                    const ValueKey('final-score'),
                    'Final notu',
                    _finalScore,
                    scoreError(_finalScore.text),
                    helper: 'Girdiyseniz',
                  ),
                ),
                gap,
                _pair(
                  _number(
                    const ValueKey('target'),
                    'Hedef ders notu',
                    _target,
                    scoreError(_target.text),
                  ),
                  _number(
                    const ValueKey('barrier'),
                    'Final barajı',
                    _barrier,
                    scoreError(_barrier.text),
                    helper: 'Yoksa boş bırakın',
                  ),
                ),
                gap,
                Text(
                  'Ağırlık, baraj ve yuvarlama kuralları derse göre değişir; '
                  'dersin izlencesindeki değerleri girin. Notlar yalnızca bu '
                  'cihazda saklanır.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemCard(_Row row, int index) => Card(
    key: ObjectKey(row),
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: ValueKey('item-name-$index'),
                  controller: row.name,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _changed(),
                  decoration: InputDecoration(
                    hintText: '${index + 1}. kalem (ör. Ödev)',
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Kalemi sil',
                onPressed: () => _remove(row),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _pair(
              _number(
                ValueKey('item-weight-$index'),
                'Ağırlık (%)',
                row.weight,
                weightError(row.weight.text, required: !row.item.isEmpty),
              ),
              _number(
                ValueKey('item-score-$index'),
                'Not',
                row.score,
                scoreError(row.score.text),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _pair(Widget first, Widget second) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: first),
      const SizedBox(width: 12),
      Expanded(child: second),
    ],
  );

  Widget _number(
    Key key,
    String label,
    TextEditingController controller,
    String? error, {
    String? helper,
  }) => TextField(
    key: key,
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.next,
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
      LengthLimitingTextInputFormatter(6),
    ],
    onChanged: (_) => _changed(),
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      errorText: error,
      border: const OutlineInputBorder(),
    ),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.sheet, required this.result});

  final GradeSheet sheet;
  final GradeResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (headline, value) = _headline();
    final warnings = _warnings();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(headline, style: theme.textTheme.titleSmall),
            if (value != null) Text(value, style: theme.textTheme.displaySmall),
            for (final line in _details()) ...[
              const SizedBox(height: 4),
              Text(line),
            ],
            for (final warning in warnings) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 20,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      warning,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  (String, String?) _headline() {
    if (result.overall case final overall?) {
      return ('Ders notunuz', formatGrade(overall));
    }
    return switch (result.targetStatus) {
      TargetStatus.reachable => (
        'Finalden en az',
        formatGrade(result.neededFinal!),
      ),
      TargetStatus.guaranteed => (
        'Hedefe finalden bağımsız olarak ulaştınız',
        null,
      ),
      TargetStatus.unreachable => ('Hedefe ulaşılamıyor', null),
      null when result.average != null => (
        'Şu ana kadarki ağırlıklı ortalama',
        formatGrade(result.average!),
      ),
      null => ('Notlarınızı girin', null),
    };
  }

  List<String> _details() {
    final target = sheet.target.trim().replaceAll('.', ',');
    return [
      if (result.overall != null) ...[
        if (result.targetMet == true) 'Hedefinize ($target) ulaştınız.',
        if (result.barrierPassed == true) 'Final barajını geçtiniz.',
      ] else ...[
        if (result.targetStatus == TargetStatus.reachable)
          result.neededByBarrier
              ? 'Bu notu final barajı belirliyor; hedef ders notu ($target) '
                    'için daha azı yeterli.'
              : 'almanız gerekiyor (hedef ders notu $target).',
        if (result.targetStatus != TargetStatus.unreachable &&
            result.highestOverall != null)
          'Finalden 100 alırsanız ders notunuz '
              '${formatGrade(result.highestOverall!)} olur.',
        if (result.highestOverall != null && result.targetStatus == null)
          'Finalden kaç gerektiğini görmek için hedef ders notu girin.',
      ],
    ];
  }

  List<String> _warnings() {
    if (result.hasInvalidField) {
      return ['Kırmızı ile işaretli alanları düzeltin.'];
    }
    final target = parseGrade(sheet.target);
    return [
      if (!result.weightsComplete)
        'Ağırlıkların toplamı %${formatGrade(result.totalWeight)}. Hesap için '
            'final dahil %100 olmalı.',
      if (result.weightsComplete && result.missingScores > 0)
        '${result.missingScores} kalemin notu eksik. Hesap için hepsini girin.',
      if (result.overall == null &&
          result.targetStatus == TargetStatus.unreachable)
        'Finalden 100 alsanız bile ders notunuz en fazla '
            '${formatGrade(result.highestOverall!)} olur.',
      if (result.barrierPassed == false)
        'Final barajının altında kaldınız; ders notunuz yetse de dersten '
            'kalabilirsiniz.',
      if (result.overall case final overall?
          when target != null && overall < target - 1e-6)
        'Hedefinizin ${formatGrade(target - overall)} puan altındasınız.',
    ];
  }
}
