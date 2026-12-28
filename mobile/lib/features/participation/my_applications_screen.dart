import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/network/api_exception.dart';
import '../discover/discovery_states.dart';
import '../events/event_models.dart';
import 'participation_models.dart';
import 'participation_repository.dart';
import 'participation_status_chip.dart';

class MyApplicationsScreen extends ConsumerWidget {
  const MyApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applications = ref.watch(myApplicationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Başvurularım')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myApplicationsProvider);
              try {
                await ref.read(myApplicationsProvider.future);
              } on ApiException {
                // Hata aşağıdaki yeniden deneme durumunda gösterilir.
              }
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: applications.when(
                loading: () => const [
                  Center(child: CircularProgressIndicator()),
                ],
                error: (error, _) => [
                  DiscoveryMessage(
                    icon: Icons.cloud_off_outlined,
                    message: error.toString(),
                    onRetry: () => ref.invalidate(myApplicationsProvider),
                  ),
                ],
                data: (items) => [
                  if (items.isEmpty)
                    const DiscoveryMessage(
                      message: 'Henüz bir etkinliğe başvurmadınız.',
                    ),
                  for (final item in items) _card(context, item),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, EventApplication item) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      title: Text(item.eventTitle),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(item.clubName),
          Text(formatDateTime(item.eventDate.toLocal())),
          if (item.eventStatus == EventStatus.cancelled)
            Text(
              'Etkinlik iptal edildi',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          ParticipationStatusChip(status: item.status),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/discover/events/${item.eventId}'),
    ),
  );
}
