import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../discover/event_detail_screen.dart';
import 'document_picker.dart';
import 'participation_models.dart';
import 'participation_repository.dart';
import 'participation_status_chip.dart';

/// Etkinlik ayrıntısında öğrencinin başvurusu: başvur, belge, geri çek.
class ParticipationSection extends ConsumerStatefulWidget {
  const ParticipationSection({super.key, required this.eventId});

  final int eventId;

  @override
  ConsumerState<ParticipationSection> createState() =>
      _ParticipationSectionState();
}

class _ParticipationSectionState extends ConsumerState<ParticipationSection> {
  bool _busy = false;

  int get _eventId => widget.eventId;

  ParticipationRepository get _repository =>
      ref.read(participationRepositoryProvider);

  /// [action] `false` dönerse kullanıcı vazgeçmiştir.
  Future<void> _run(Future<bool> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      if (await action()) message = done;
    } on ApiException catch (error) {
      message = error.message;
    } on Exception {
      message = 'İşlem tamamlanamadı.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message == null) return;
    // Hatada da yenilenir: kontenjan dolmuş veya karar verilmiş olabilir
    ref.invalidate(eventParticipationProvider(_eventId));
    ref.invalidate(eventDetailsProvider(_eventId));
    ref.invalidate(myApplicationsProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _apply() async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _ApplyDialog(),
    );
    if (note == null) return;
    await _run(() async {
      await _repository.apply(_eventId, note: note.isEmpty ? null : note);
      return true;
    }, 'Başvurunuz alındı.');
  }

  Future<void> _withdraw() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Başvuru geri çekilsin mi?'),
        content: const Text(
          'Yeriniz boşalır ve eklediğiniz belge silinir. '
          'Kontenjan varsa yeniden başvurabilirsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Geri çek'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() async {
      await _repository.withdraw(_eventId);
      return true;
    }, 'Başvurunuz geri çekildi.');
  }

  Future<void> _upload() => _run(() async {
    final document = await ref.read(documentPickerProvider).pick();
    if (document == null) return false;
    await _repository.uploadDocument(_eventId, document);
    return true;
  }, 'Belge yüklendi.');

  Future<void> _deleteDocument() => _run(() async {
    await _repository.deleteDocument(_eventId);
    return true;
  }, 'Belge kaldırıldı.');

  @override
  Widget build(BuildContext context) {
    final provider = eventParticipationProvider(_eventId);
    final participation = ref.watch(provider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Başvuru', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...participation.when(
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (error, _) => [
                Text(error.toString()),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(provider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Başvuruyu yeniden yükle'),
                ),
              ],
              data: _content,
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _content(EventParticipation value) {
    final application = value.application;
    if (application == null ||
        application.status == ParticipationStatus.cancelled) {
      return [
        if (value.canApply) ...[
          Text(
            '${value.remaining} kişilik yer var. '
            'Başvurunuzu kulüp yetkilisi değerlendirir.',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _apply,
            icon: const Icon(Icons.how_to_reg_outlined),
            label: const Text('Başvur'),
          ),
        ] else
          Text(value.message ?? 'Bu etkinlik başvuruya kapalı.'),
      ];
    }

    final document = application.documentName;
    return [
      ParticipationStatusChip(status: application.status),
      const SizedBox(height: 8),
      Text(switch (application.status) {
        ParticipationStatus.pending =>
          'Başvurunuz kulüp yetkilisinin değerlendirmesini bekliyor.',
        ParticipationStatus.approved => 'Bu etkinliğe katılımınız onaylandı.',
        _ => 'Başvurunuz kabul edilmedi.',
      }),
      if (application.note != null) ...[
        const SizedBox(height: 8),
        Text('Notunuz: ${application.note}'),
      ],
      if (document != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.attach_file),
          title: Text(document, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: application.canChangeDocument
              ? IconButton(
                  tooltip: 'Belgeyi kaldır',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy ? null : _deleteDocument,
                )
              : null,
        ),
      if (application.canChangeDocument) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _upload,
          icon: const Icon(Icons.upload_file),
          label: Text(document == null ? 'Belge ekle' : 'Belgeyi değiştir'),
        ),
        const SizedBox(height: 4),
        Text(
          'İsteğe bağlı. PDF, JPG veya PNG; en fazla 5 MB.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      if (application.canWithdraw) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : _withdraw,
          child: const Text('Başvuruyu geri çek'),
        ),
      ],
    ];
  }
}

/// Not isteğe bağlıdır; vazgeçilirse `null` döner.
class _ApplyDialog extends StatefulWidget {
  const _ApplyDialog();

  @override
  State<_ApplyDialog> createState() => _ApplyDialogState();
}

class _ApplyDialogState extends State<_ApplyDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Etkinliğe başvur'),
    content: SingleChildScrollView(
      child: TextField(
        controller: _note,
        maxLength: 500,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Not (isteğe bağlı)',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _note.text.trim()),
        child: const Text('Gönder'),
      ),
    ],
  );
}
