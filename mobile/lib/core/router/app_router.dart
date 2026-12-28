import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/admin_screen.dart';
import '../../features/announcements/announcement_detail_screen.dart';
import '../../features/announcements/announcements_screen.dart';
import '../../features/calendar/academic_calendar_screen.dart';
import '../../features/grades/grade_calculator_screen.dart';
import '../../features/meals/meal_menu_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/schedule/schedule_screen.dart';
import '../../features/auth/auth_models.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/session_controller.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/events/admin_events_screen.dart';
import '../../features/events/event_form_screen.dart';
import '../../features/discover/discover_screen.dart';
import '../../features/discover/club_detail_screen.dart';
import '../../features/discover/event_detail_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/map/campus_map_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/participation/my_applications_screen.dart';
import '../../features/profile/profile_screen.dart';

/// Hatırlatıcı bildirimine dokununca açılan sayfa.
const remindersLocation = '/calendar/reminders';

final routerProvider = Provider<GoRouter>((ref) {
  // Oturum değişince yönlendirme kuralları yeniden çalışsın
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);

  var openRemindersAfterLogin = false;
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final target = authRedirect(ref.read(sessionProvider), location);
      // Bildirime oturum bittikten sonra dokunulduysa girişten sonra oraya dön
      if (target == '/login') {
        openRemindersAfterLogin = location == remindersLocation;
      } else if (target == '/' && location == '/login') {
        final openReminders = openRemindersAfterLogin;
        openRemindersAfterLogin = false;
        if (openReminders) return remindersLocation;
      }
      return target;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          for (final tab in _tabs)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.path,
                  builder: tab.builder,
                  routes: tab.routes,
                ),
              ],
            ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// Giriş durumu ve role göre yönlendirme. `null` dönerse istenen sayfa açılır.
String? authRedirect(AsyncValue<AuthSession?> session, String location) {
  if (session.isLoading && !session.hasValue) {
    return location == '/splash' ? null : '/splash';
  }

  final user = session.value?.user;
  final onAuthPage = location == '/login' || location == '/register';

  if (user == null) return onAuthPage ? null : '/login';
  if (onAuthPage || location == '/splash') return '/';

  final tab = _tabs.where((t) => location.startsWith(t.path) && t.path != '/');
  if (tab.isNotEmpty && !tab.first.isVisibleTo(user.role)) return '/';
  return null;
}

class _Tab {
  const _Tab({
    required this.path,
    required this.builder,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.roles,
    this.routes = const [],
  });

  final String path;
  final GoRouterWidgetBuilder builder;

  /// Sekmenin alt sayfaları; sekmenin rol kısıtı bunlara da uygulanır.
  final List<RouteBase> routes;
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// `null` ise herkese açık.
  final Set<UserRole>? roles;

  bool isVisibleTo(UserRole role) => roles == null || roles!.contains(role);
}

final _tabs = <_Tab>[
  _Tab(
    path: '/',
    builder: (context, state) => const HomeScreen(),
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    label: 'Ana Sayfa',
    routes: [
      GoRoute(
        path: 'announcements',
        builder: (context, state) => const AnnouncementsScreen(),
        routes: [
          GoRoute(
            path: ':id',
            redirect: (context, state) =>
                (int.tryParse(state.pathParameters['id']!) ?? 0) <= 0
                ? '/announcements'
                : null,
            builder: (context, state) => AnnouncementDetailScreen(
              announcementId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      GoRoute(
        path: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: 'meals',
        builder: (context, state) => const MealMenuScreen(),
      ),
      GoRoute(
        path: 'schedule',
        builder: (context, state) => const ScheduleScreen(),
      ),
      GoRoute(
        path: 'grades',
        builder: (context, state) => const GradeCalculatorScreen(),
      ),
      GoRoute(
        path: 'calendar',
        builder: (context, state) => const AcademicCalendarScreen(),
        routes: [
          GoRoute(
            path: 'reminders',
            builder: (context, state) => const RemindersScreen(),
          ),
        ],
      ),
    ],
  ),
  _Tab(
    path: '/discover',
    builder: (context, state) => const DiscoverScreen(),
    icon: Icons.explore_outlined,
    selectedIcon: Icons.explore,
    label: 'Keşfet',
    routes: [
      GoRoute(
        path: 'applications',
        builder: (context, state) => const MyApplicationsScreen(),
      ),
      GoRoute(
        path: 'clubs/:id',
        redirect: (context, state) =>
            (int.tryParse(state.pathParameters['id']!) ?? 0) <= 0
            ? '/discover'
            : null,
        builder: (context, state) =>
            ClubDetailScreen(clubId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: 'events/:id',
        redirect: (context, state) =>
            (int.tryParse(state.pathParameters['id']!) ?? 0) <= 0
            ? '/discover'
            : null,
        builder: (context, state) =>
            EventDetailScreen(eventId: int.parse(state.pathParameters['id']!)),
      ),
    ],
  ),
  _Tab(
    path: '/map',
    builder: (context, state) => const CampusMapScreen(),
    icon: Icons.map_outlined,
    selectedIcon: Icons.map,
    label: 'Harita',
  ),
  _Tab(
    path: '/admin',
    builder: (context, state) => const AdminScreen(),
    icon: Icons.admin_panel_settings_outlined,
    selectedIcon: Icons.admin_panel_settings,
    label: 'Yönetim',
    roles: {UserRole.yonetici},
    routes: [
      GoRoute(
        path: 'events',
        builder: (context, state) => const AdminEventsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const EventFormScreen(),
          ),
          GoRoute(
            path: ':id',
            redirect: (context, state) =>
                int.tryParse(state.pathParameters['id']!) == null
                ? '/admin/events'
                : null,
            builder: (context, state) => EventFormScreen(
              eventId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      ),
    ],
  ),
  _Tab(
    path: '/profile',
    builder: (context, state) => const ProfileScreen(),
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    label: 'Profil',
  ),
];

/// Alt gezinme çubuğu; sekmeler kullanıcının rolüne göre gösterilir.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role =
        ref.watch(sessionProvider).value?.user.role ?? UserRole.ogrenci;

    // Görünen sekme sırası -> shell branch sırası
    final visible = [
      for (var i = 0; i < _tabs.length; i++)
        if (_tabs[i].isVisibleTo(role)) i,
    ];
    final selected = visible.indexOf(navigationShell.currentIndex);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected < 0 ? 0 : selected,
        onDestinationSelected: (index) {
          final branch = visible[index];
          navigationShell.goBranch(
            branch,
            initialLocation: branch == navigationShell.currentIndex,
          );
        },
        destinations: [
          for (final i in visible)
            NavigationDestination(
              icon: Icon(_tabs[i].icon),
              selectedIcon: Icon(_tabs[i].selectedIcon),
              label: _tabs[i].label,
            ),
        ],
      ),
    );
  }
}
