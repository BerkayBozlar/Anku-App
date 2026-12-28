import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'notifications_controller.dart';

/// Okunmamış sayısını gösteren zil. Liste alınamazsa sayı göstermez.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(notificationsProvider).value?.unreadCount ?? 0;
    return IconButton(
      tooltip: unread == 0 ? 'Bildirimler' : 'Bildirimler, $unread yeni',
      onPressed: () => context.go('/notifications'),
      icon: Badge.count(
        count: unread,
        isLabelVisible: unread > 0,
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
