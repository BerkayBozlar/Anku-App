import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ScheduleKind {
  course('Ders programı'),
  exam('Sınav programı');

  const ScheduleKind(this.label);

  final String label;
}

/// Program görsellerini uygulamanın özel klasöründe saklar; sunucuya gitmez.
class ScheduleImageStore {
  ScheduleImageStore({Future<Directory> Function()? root})
    : _root = root ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _root;

  Future<Directory> _directory() async =>
      Directory('${(await _root()).path}/schedule').create(recursive: true);

  /// Türün dosyaları, en yeni önce. Ad: `course_<zaman>.jpg`.
  Future<List<File>> _files(ScheduleKind kind) async {
    final directory = await _directory();
    final files = [
      await for (final item in directory.list())
        if (item is File &&
            item.uri.pathSegments.last.startsWith('${kind.name}_') &&
            !item.path.endsWith('.tmp'))
          item,
    ];
    return files..sort((a, b) => b.path.compareTo(a.path));
  }

  Future<File?> find(ScheduleKind kind) async =>
      (await _files(kind)).firstOrNull;

  /// [source] görselini kopyalar; eski görsel ancak kopya tamamlanınca silinir.
  /// Her görsel yeni ad alır, böylece önbellekteki eskisi gösterilmez.
  Future<File> save(ScheduleKind kind, File source) async {
    final old = await _files(kind);
    final directory = await _directory();
    final name = source.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? '' : name.substring(dot).toLowerCase();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final target = '${directory.path}/${kind.name}_$stamp$extension';
    final copy = await source.copy('$target.tmp');
    final saved = await copy.rename(target);
    for (final file in old) {
      await file.delete();
    }
    return saved;
  }

  Future<void> delete(ScheduleKind kind) async {
    for (final file in await _files(kind)) {
      await file.delete();
    }
  }
}

/// Galeriden görsel seçimi (image_picker).
class ScheduleImagePicker {
  static const _pendingKey = 'schedule_pending_kind';
  // Çok büyük fotoğraflar belleği doldurmasın. Yükseklik sınırlanmaz: uzun
  // ekran görüntüleri daralıp okunmaz hâle gelirdi.
  static const _maxWidth = 4096.0;

  final _picker = ImagePicker();

  /// Vazgeçilirse `null`.
  Future<File?> pick(ScheduleKind kind) async {
    final preferences = SharedPreferencesAsync();
    await preferences.setString(_pendingKey, kind.name);
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: _maxWidth,
      );
      return image == null ? null : File(image.path);
    } finally {
      await preferences.remove(_pendingKey);
    }
  }

  /// Galeri açıkken Android uygulamayı kapattıysa yarım kalan seçim.
  Future<(ScheduleKind, File)?> recover() async {
    if (!Platform.isAndroid) return null;
    final preferences = SharedPreferencesAsync();
    final name = await preferences.getString(_pendingKey);
    if (name == null) return null;
    await preferences.remove(_pendingKey);
    final kind = ScheduleKind.values.asNameMap()[name];
    final file = (await _picker.retrieveLostData()).file;
    return kind == null || file == null ? null : (kind, File(file.path));
  }
}

final scheduleImageStoreProvider = Provider<ScheduleImageStore>(
  (ref) => ScheduleImageStore(),
);

final scheduleImagePickerProvider = Provider<ScheduleImagePicker>(
  (ref) => ScheduleImagePicker(),
);

/// Kayıtlı görsel; yoksa `null`.
final scheduleImageProvider = FutureProvider.autoDispose
    .family<File?, ScheduleKind>(
      (ref, kind) => ref.watch(scheduleImageStoreProvider).find(kind),
      retry: (_, _) => null,
    );
