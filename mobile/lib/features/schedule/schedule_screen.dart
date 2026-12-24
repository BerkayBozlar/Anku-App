import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../discover/discovery_states.dart';
import 'schedule_image_store.dart';
import 'schedule_image_viewer.dart';

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  ScheduleKind _kind = ScheduleKind.course;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(() async {
      final store = ref.read(scheduleImageStoreProvider);
      final lost = await ref.read(scheduleImagePickerProvider).recover();
      if (lost == null) return;
      // Bu arada ekrandan çıkılsa da görsel kaydedilir; ikinci kez alınamaz
      await store.save(lost.$1, lost.$2);
      if (!mounted) return;
      ref.invalidate(scheduleImageProvider(lost.$1));
      setState(() => _kind = lost.$1);
    });
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Aynı anda tek işlem; galeri ve dosya hataları mesaja çevrilir.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } on PlatformException {
      _show('Galeri açılamadı veya görsel okunamadı.');
    } on FileSystemException {
      _show('Görsel cihazda kaydedilemedi veya silinemedi.');
    } finally {
      _busy = false;
    }
  }

  Future<void> _save(ScheduleKind kind, File image) async {
    await ref.read(scheduleImageStoreProvider).save(kind, image);
    if (!mounted) return;
    ref.invalidate(scheduleImageProvider(kind));
  }

  Future<void> _pick() => _run(() async {
    final kind = _kind;
    final image = await ref.read(scheduleImagePickerProvider).pick(kind);
    if (image != null && mounted) await _save(kind, image);
  });

  Future<void> _delete() => _run(() async {
    final kind = _kind;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${kind.label} silinsin mi?'),
        content: const Text('Görsel bu cihazdan kaldırılır.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(scheduleImageStoreProvider).delete(kind);
    if (!mounted) return;
    ref.invalidate(scheduleImageProvider(kind));
  });

  @override
  Widget build(BuildContext context) {
    final image = ref.watch(scheduleImageProvider(_kind));

    return Scaffold(
      appBar: AppBar(title: const Text('Ders ve Sınav Programı')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<ScheduleKind>(
                  segments: [
                    for (final kind in ScheduleKind.values)
                      ButtonSegment(value: kind, label: Text(kind.label)),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (value) =>
                      setState(() => _kind = value.single),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: image.when(
                    skipLoadingOnReload: false,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => _message(
                      icon: Icons.error_outline,
                      message: 'Kayıtlı görsel okunamadı.',
                      onRetry: () =>
                          ref.invalidate(scheduleImageProvider(_kind)),
                    ),
                    data: (file) => file == null
                        ? _message(
                            icon: Icons.add_photo_alternate_outlined,
                            message:
                                '${_kind.label} görseli eklenmemiş. Galeriden '
                                'seçtiğiniz görsel yalnızca bu cihazda '
                                'saklanır.',
                          )
                        : _preview(context, file),
                  ),
                ),
                const SizedBox(height: 16),
                if (image.value == null)
                  FilledButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeriden seç'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _pick,
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Değiştir'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Sil'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String message,
    VoidCallback? onRetry,
  }) => Center(
    child: SingleChildScrollView(
      child: DiscoveryMessage(icon: icon, message: message, onRetry: onRetry),
    ),
  );

  Widget _preview(BuildContext context, File file) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => ScheduleImageViewer(title: _kind.label, file: file),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: ScheduleImage(file: file),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Yakınlaştırmak için görsele dokunun'),
          ),
        ],
      ),
    ),
  );
}
