import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/network/api_exception.dart';
import '../discover/discovery_states.dart';
import 'notification_models.dart';
import 'notifications_controller.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(notificationsProvider.notifier).markSeen();
    });
  }

  Future<void> _refresh() async {
    try {
      await ref.read(notificationsProvider.notifier).refresh();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ekran açıkken gelenler de görülmüş sayılır
    ref.listen(notificationsProvider, (_, next) {
      if ((next.value?.unreadCount ?? 0) > 0) {
        ref.read(notificationsProvider.notifier).markSeen();
      }
    });
    final feed = ref.watch(notificationsProvider);
    final items = feed.value?.items;

    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (items != null && items.isNotEmpty)
                  for (final item in items) _card(context, item)
                else if (feed.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (feed.hasError)
                  DiscoveryMessage(
                    icon: Icons.cloud_off_outlined,
                    message: feed.error.toString(),
                    onRetry: () => ref.invalidate(notificationsProvider),
                  )
                else
                  const DiscoveryMessage(
                    icon: Icons.notifications_none,
                    message:
                        'Son 30 günde bildirim yok. Takip ettiğiniz kulüplerin '
                        'yeni etkinlikleri, başvuru sonuçlarınız ve yeni '
                        'duyurular burada görünür.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, AppNotification item) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      color: item.isNew ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(switch (item.type) {
          NotificationType.newEvent => Icons.event_outlined,
          NotificationType.applicationApproved => Icons.check_circle_outline,
          NotificationType.applicationRejected => Icons.cancel_outlined,
          NotificationType.eventCancelled => Icons.event_busy_outlined,
          NotificationType.announcement => Icons.campaign_outlined,
        }),
        title: Text(item.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.isNew ? '${item.type.label} · Yeni' : item.type.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              [
                if (item.source.isNotEmpty) item.source,
                formatDateTime(item.date.toLocal()),
              ].join('\n'),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (item.eventId case final id?) {
            context.go('/discover/events/$id');
          } else if (item.announcementId case final id?) {
            context.push('/announcements/$id');
          }
        },
      ),
    );
  }
}
