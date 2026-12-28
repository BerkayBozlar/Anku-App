import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';

class PickedDocument {
  const PickedDocument({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Başvuru belgesi seçimi; API ile aynı tür ve boyut sınırı.
class DocumentPicker {
  static const maxBytes = 5 * 1024 * 1024;

  /// Vazgeçilirse `null`; dosya uygun değilse [ApiException].
  Future<PickedDocument?> pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (file == null) return null;
    // Büyük dosya belleğe alınmadan reddedilir
    final length = file.lengthSync() ?? await file.length();
    if (length != null) checkSize(length);
    final bytes = await file.readAsBytes();
    checkSize(bytes.length);
    return PickedDocument(name: file.name, bytes: bytes);
  }

  static void checkSize(int bytes) {
    if (bytes == 0) throw const ApiException('Seçilen dosya boş.');
    if (bytes > maxBytes) {
      throw const ApiException('Belge en fazla 5 MB olabilir.');
    }
  }
}

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => DocumentPicker(),
);
