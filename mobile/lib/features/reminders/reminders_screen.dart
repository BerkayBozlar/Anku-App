import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/campus_time.dart';
import '../../core/format.dart';
import '../discover/discovery_states.dart';
import 'reminder_form.dart';
import 'reminder_models.dart';
import 'reminder_notifications.dart';
import 'reminders_controller.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Ayarlardan dönünce izin durumu ve geçen hatırlatıcılar güncellensin
    _lifecycle = AppLifecycleListener(
      onResume: () => setState(() {
        ref.invalidate(notificationsAllowedProvider);
      }),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _requestPermission() async {
    final messenger = ScaffoldMessenger.of(context);
    final allowed = await ref
        .read(reminderNotificationsProvider)
        .requestPermission();
    ref.invalidate(notificationsAllowedProvider);
    if (!allowed) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'İzin verilmedi. Telefonun Ayarlar > Uygulamalar > AnküApp > '
            'Bildirimler bölümünden açabilirsiniz.',
          ),
        ),
      );
    }
  }

  Future<void> _delete(Reminder reminder) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hatırlatıcı silinsin mi?'),
        content: Text(reminder.title),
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
    if (confirmed != true) return;
    try {
      await ref.read(remindersProvider.notifier).delete(reminder.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Hatırlatıcı silindi.')),
      );
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Hatırlatıcı silinemedi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(remindersProvider);
    final allowed = ref.watch(notificationsAllowedProvider).value ?? true;

    return Scaffold(
      appBar: AppBar(title: const Text('Hatırlatıcılar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showReminderForm(context),
        icon: const Icon(Icons.add_alert_outlined),
        label: const Text('Yeni hatırlatıcı'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: reminders.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => DiscoveryMessage(
              icon: Icons.error_outline,
              message: 'Hatırlatıcılar okunamadı.',
              onRetry: () => ref.invalidate(remindersProvider),
            ),
            data: (items) => _list(context, items, allowed),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<Reminder> items, bool allowed) {
    final theme = Theme.of(context);
    final now = campusNow();
    final pending = items.where((r) => r.isPending(now)).toList();
    final past = items.where((r) => !r.isPending(now)).toList().reversed;

    return ListView(
      // Alttaki düğme son kartı kapatmasın
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (!allowed)
          Card(
            color: theme.colorScheme.errorContainer,
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('Bildirim izni kapalı'),
              subtitle: const Text('Hatırlatıcılar bildirim göstermez.'),
              trailing: TextButton(
                onPressed: _requestPermission,
                child: const Text('İzin ver'),
              ),
            ),
          ),
        if (items.isEmpty)
          const DiscoveryMessage(
            icon: Icons.notifications_none,
            message:
                'Henüz hatırlatıcı yok. Akademik takvimde bir tarihin zil '
                'simgesine dokunun veya kendi hatırlatıcınızı ekleyin.',
          ),
        for (final reminder in pending) _card(context, reminder, true),
        if (past.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Zamanı geçenler', style: theme.textTheme.titleMedium),
          ),
          for (final reminder in past) _card(context, reminder, false),
        ],
      ],
    );
  }

  Widget _card(BuildContext context, Reminder reminder, bool pending) {
    final theme = Theme.of(context);
    final source = reminder.source;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => showReminderForm(context, reminder: reminder),
        leading: Icon(
          pending ? Icons.notifications_active_outlined : Icons.history,
        ),
        title: Text(reminder.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${weekdayName(reminder.at)}, ${formatDateTime(reminder.at)}'),
            if (source != null)
              Text(
                'Takvim: ${formatDateRange(source.startDate, source.endDate)}',
              ),
            if (reminder.warning != null)
              Text(
                '${reminder.warning} Hatırlatıcıyı kontrol edin.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Hatırlatıcıyı sil',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(reminder),
        ),
      ),
    );
  }
}
