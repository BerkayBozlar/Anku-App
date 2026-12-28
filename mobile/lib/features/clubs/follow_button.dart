import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../notifications/notifications_controller.dart';
import 'club_models.dart';
import 'clubs_repository.dart';

class FollowButton extends ConsumerStatefulWidget {
  const FollowButton({super.key, required this.club});

  final Club club;

  @override
  ConsumerState<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<FollowButton> {
  bool _busy = false;

  Future<void> _toggle() async {
    final club = widget.club;
    setState(() => _busy = true);
    var message = club.isFollowing
        ? 'Kulübü takipten çıktınız.'
        : 'Yeni etkinlikler bildirimlerinizde görünecek.';
    try {
      await ref
          .read(clubsRepositoryProvider)
          .setFollowing(club.id, following: !club.isFollowing);
      ref.invalidate(clubDetailsProvider(club.id));
      ref.invalidate(clubsProvider);
      ref.invalidate(notificationsProvider);
      await ref.read(clubDetailsProvider(club.id).future);
    } on ApiException catch (error) {
      message = error.message;
    } on Exception {
      // Takip kaydedildi, yalnız kulüp bilgisi yenilenemedi; ekran hatayı gösterir
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy ? null : _toggle;
    return widget.club.isFollowing
        ? OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.check),
            label: const Text('Takip ediliyor'),
          )
        : FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.add),
            label: const Text('Takip et'),
          );
  }
}
