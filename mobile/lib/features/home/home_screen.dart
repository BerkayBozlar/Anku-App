import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/anku_logo.dart';
import '../auth/session_controller.dart';
import '../health/api_health_card.dart';

class _Module {
  const _Module(this.title, this.icon, {this.route});

  final String title;
  final IconData icon;

  /// Henüz yapılmamış modüllerde null.
  final String? route;
}

const _modules = [
  _Module('Kampüs Haritası', Icons.map_outlined, route: '/map'),
  _Module(
    'Ders Programı',
    Icons.calendar_view_week_outlined,
    route: '/schedule',
  ),
  _Module('Duyurular', Icons.campaign_outlined, route: '/announcements'),
  _Module('Kulüpler ve Etkinlikler', Icons.groups_outlined, route: '/discover'),
  _Module('Yemekhane', Icons.restaurant_outlined, route: '/meals'),
  _Module('Akademik Takvim', Icons.event_note_outlined, route: '/calendar'),
  _Module('Not Hesaplama', Icons.calculate_outlined),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [AnkuLogo(size: 28), SizedBox(width: 8), Text('AnküApp')],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Telefonda 2, tablette 3-4 sütun
          final columns = (constraints.maxWidth / 200).floor().clamp(2, 4);

          return CustomScrollView(
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(child: _Greeting()),
              ),
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                sliver: SliverToBoxAdapter(child: ApiHealthCard()),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Modüller',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 136,
                  ),
                  delegate: SliverChildListDelegate([
                    for (final module in _modules) _ModuleCard(module: module),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value?.user;
    if (user == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Merhaba, ${user.firstName}', style: theme.textTheme.titleLarge),
        Text(
          user.role.label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module});

  final _Module module;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = module.route != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? () => context.go(module.route!) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(module.icon, size: 32, color: theme.colorScheme.primary),
                const SizedBox(height: 8),
                Text(
                  module.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
                if (!enabled)
                  Text('Yakında', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
