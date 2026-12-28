import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/session_controller.dart';
import 'notification_models.dart';

class NotificationsRepository {
  NotificationsRepository(this._dio);

  final Dio _dio;

  static const _notFound = 'Bildirimler alınamadı.';

  Future<NotificationFeed> list() => guardApi(() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/notifications');
    return NotificationFeed.fromJson(response.data!);
  }, notFound: _notFound);

  /// [until] ve öncesi okunmuş sayılır.
  Future<void> markSeen(DateTime until) => guardApi(
    () => _dio.put<void>(
      '/api/notifications/seen',
      data: {'until': until.toUtc().toIso8601String()},
    ),
    notFound: _notFound,
  );
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(dioProvider)),
);

/// Uygulama içi bildirimler. Uygulama açıkken dakikada bir ve öne gelince yenilenir;
/// kapalı uygulamaya bildirim gönderilmez.
class NotificationsController extends AsyncNotifier<NotificationFeed> {
  static const interval = Duration(minutes: 1);

  @override
  Future<NotificationFeed> build() async {
    // Hesap değişince önceki kullanıcının bildirimleri kalmasın
    final userId = ref.watch(
      sessionProvider.select((session) => session.value?.user.id),
    );
    if (userId == null) return const NotificationFeed();

    final timer = Timer.periodic(interval, (_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
        _refreshQuietly();
      }
    });
    final listener = AppLifecycleListener(onResume: _refreshQuietly);
    ref.onDispose(() {
      timer.cancel();
      listener.dispose();
    });
    return ref.watch(notificationsRepositoryProvider).list();
  }

  /// Hata olursa eldeki liste korunur ve hata çağırana iletilir.
  Future<void> refresh() async {
    final fresh = await ref.read(notificationsRepositoryProvider).list();
    if (ref.mounted) state = AsyncData(fresh);
  }

  Future<void> _refreshQuietly() async {
    try {
      await refresh();
    } on ApiException {
      // Bir sonraki yenilemede yeniden denenir
    }
  }

  /// Sayaç sıfırlanır; "yeni" işaretleri bir sonraki yenilemeye kadar kalır.
  Future<void> markSeen() async {
    final feed = state.value;
    if (feed == null || feed.unreadCount == 0 || feed.items.isEmpty) return;
    try {
      await ref
          .read(notificationsRepositoryProvider)
          .markSeen(feed.items.first.date);
    } on ApiException {
      return;
    }
    if (ref.mounted && identical(state.value, feed)) {
      state = AsyncData(NotificationFeed(items: feed.items));
    }
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, NotificationFeed>(
      NotificationsController.new,
      retry: (_, _) => null,
    );
