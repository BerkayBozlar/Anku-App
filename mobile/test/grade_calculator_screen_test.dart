import 'package:anku_app/features/grades/grade_calculation.dart';
import 'package:anku_app/features/grades/grade_calculator_screen.dart';
import 'package:anku_app/features/grades/grade_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: const MaterialApp(home: GradeCalculatorScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(ValueKey(key)), text);
    await tester.pumpAndSettle();
  }

  testWidgets('hedef finali hesaplar, ulaşılamayan hedefte uyarır', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Notlarınızı girin'), findsOneWidget);

    await type(tester, 'item-score-0', '50');
    await type(tester, 'target', '60');
    expect(find.text('66,67'), findsOneWidget);

    await type(tester, 'target', '90');
    expect(find.text('Hedefe ulaşılamıyor'), findsOneWidget);
    expect(find.textContaining('en fazla 80 olur'), findsOneWidget);

    await type(tester, 'target', '30');
    await type(tester, 'barrier', '50');
    expect(find.text('50'), findsNWidgets(3)); // not, baraj ve sonuç
    expect(find.textContaining('final barajı belirliyor'), findsOneWidget);
  });

  testWidgets('kalem eklenir, silinir ve ağırlık toplamı denetlenir', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Not kalemi ekle'));
    await tester.pumpAndSettle();
    await type(tester, 'item-name-1', 'Ödev');
    await type(tester, 'item-weight-1', '20');
    expect(find.textContaining('toplamı %120'), findsOneWidget);

    await type(tester, 'item-weight-0', '20');
    await type(tester, 'item-score-0', '60');
    expect(find.textContaining('1 kalemin notu eksik'), findsOneWidget);
    await type(tester, 'item-score-1', '100');
    await type(tester, 'final-score', '70');
    expect(find.text('Ders notunuz'), findsOneWidget);
    expect(find.text('74'), findsOneWidget);

    // İlk kalem silinince ikincinin değerleri korunur
    await tester.tap(find.byTooltip('Kalemi sil').first);
    await tester.pumpAndSettle();
    expect(find.text('Ödev'), findsOneWidget);
    expect(find.textContaining('toplamı %80'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('baraj altında kalınca uyarır', (tester) async {
    await open(tester);
    await type(tester, 'item-score-0', '100');
    await type(tester, 'barrier', '50');
    await type(tester, 'final-score', '40');
    expect(find.textContaining('barajının altında'), findsOneWidget);
    await type(tester, 'final-score', '400');
    expect(find.text('0-100 arası'), findsOneWidget);
  });

  testWidgets('girilenler saklanır ve onayla temizlenir', (tester) async {
    await open(tester);
    await type(tester, 'item-score-0', '85');
    await open(tester);
    expect(find.text('85'), findsWidgets);

    await tester.tap(find.byTooltip('Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('85'), findsNothing);
    expect(find.text('Vize'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dar ekran ve büyük yazıda taşma olmaz', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });

  test('bozuk kayıt başlangıç hesabına döner', () async {
    await SharedPreferencesAsync().setString('grade_sheet', '{bozuk');
    final sheet = await GradeStorage().read();
    expect(sheet.toJson(), GradeSheet.initial.toJson());
  });
}
