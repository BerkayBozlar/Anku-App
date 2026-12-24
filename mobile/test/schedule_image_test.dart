import 'dart:convert';
import 'dart:io';

import 'package:anku_app/features/schedule/schedule_image_store.dart';
import 'package:anku_app/features/schedule/schedule_image_viewer.dart';
import 'package:anku_app/features/schedule/schedule_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

class _Picker implements ScheduleImagePicker {
  File? next;
  (ScheduleKind, File)? lost;

  @override
  Future<File?> pick(ScheduleKind kind) async => next;

  @override
  Future<(ScheduleKind, File)?> recover() async => lost;
}

/// Ekran testlerinde disk yerine bellek.
class _MemoryStore implements ScheduleImageStore {
  final files = <ScheduleKind, File>{};

  @override
  Future<File?> find(ScheduleKind kind) async => files[kind];

  @override
  Future<File> save(ScheduleKind kind, File source) async =>
      files[kind] = source;

  @override
  Future<void> delete(ScheduleKind kind) async => files.remove(kind);
}

void main() {
  late Directory root;
  late File first;
  late File second;

  setUp(() {
    root = Directory.systemTemp.createTempSync('anku_schedule');
    first = File('${root.path}/a.PNG')..writeAsBytesSync(_png);
    second = File('${root.path}/b.jpg')..writeAsBytesSync([1, 2, 3]);
  });
  tearDown(() => root.deleteSync(recursive: true));

  group('cihaz deposu', () {
    late ScheduleImageStore store;
    setUp(() => store = ScheduleImageStore(root: () async => root));

    test('kaydeder ve uygulama yeniden açılınca bulur', () async {
      expect(await store.find(ScheduleKind.course), isNull);
      final saved = await store.save(ScheduleKind.course, first);

      final found = await ScheduleImageStore(root: () async => root)
          .find(ScheduleKind.course);
      expect(found!.readAsBytesSync(), _png);
      expect(saved.path, endsWith('.png'));
      expect(await store.find(ScheduleKind.exam), isNull);
    });

    test('değiştirince yalnız yeni görsel kalır', () async {
      final old = await store.save(ScheduleKind.course, first);
      await store.save(ScheduleKind.exam, first);
      final replaced = await store.save(ScheduleKind.course, second);

      expect(replaced.path, isNot(old.path));
      expect(old.existsSync(), isFalse);
      expect((await store.find(ScheduleKind.course))!.readAsBytesSync(), [
        1,
        2,
        3,
      ]);
      expect(await store.find(ScheduleKind.exam), isNotNull);
    });

    test('yeni görsel kopyalanamazsa eskisi korunur', () async {
      await store.save(ScheduleKind.course, first);
      await expectLater(
        store.save(ScheduleKind.course, File('${root.path}/yok.jpg')),
        throwsA(isA<FileSystemException>()),
      );
      expect((await store.find(ScheduleKind.course))!.readAsBytesSync(), _png);
    });

    test('silme yalnız seçilen türü siler', () async {
      await store.save(ScheduleKind.course, first);
      await store.save(ScheduleKind.exam, first);
      await store.delete(ScheduleKind.course);
      expect(await store.find(ScheduleKind.course), isNull);
      expect(await store.find(ScheduleKind.exam), isNotNull);
    });
  });

  group('ekran', () {
    late _Picker picker;
    late _MemoryStore store;
    setUp(() {
      picker = _Picker();
      store = _MemoryStore();
    });

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            scheduleImagePickerProvider.overrideWithValue(picker),
            scheduleImageStoreProvider.overrideWithValue(store),
          ],
          child: const MaterialApp(home: ScheduleScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('seçme, vazgeçme, tam ekran ve silme', (tester) async {
      await pump(tester);
      expect(find.textContaining('görseli eklenmemiş'), findsOneWidget);

      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
      expect(store.files, isEmpty, reason: 'seçimden vazgeçildi');

      picker.next = first;
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
      expect(find.text('Değiştir'), findsOneWidget);
      expect(find.byType(ScheduleImage), findsOneWidget);

      await tester.tap(find.textContaining('Yakınlaştırmak'));
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      final center = tester.getCenter(find.byType(InteractiveViewer));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(3, 0.01),
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();
      expect(store.files, isEmpty);
      expect(find.text('Galeriden seç'), findsOneWidget);
    });

    testWidgets('yarım kalan seçim doğru türe kaydedilir', (tester) async {
      picker.lost = (ScheduleKind.exam, first);
      await pump(tester);
      expect(store.files.keys, [ScheduleKind.exam]);
      expect(find.text('Değiştir'), findsOneWidget);
    });
  });
}
