import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/presentation/controllers/auth_controller.dart';
import '../home/presentation/screens/home_screen.dart';
import '../jobs/presentation/screens/explore_screen.dart';
import '../jobs/presentation/screens/publish_screen.dart';
import '../notifications/presentation/controllers/notification_controllers.dart';
import '../notifications/presentation/screens/notifications_screen.dart';
import '../profile/presentation/screens/profile_screen.dart';

/// Onglet affiché. Exposé pour qu'un écran puisse en ouvrir un autre
/// (« Voir les bara par commune » ouvre Explorer).
final selectedTabProvider = StateProvider<int>((ref) => 0);

/// Coquille de l'application connectée : les cinq onglets et leur barre de
/// navigation (Accueil, Explorer, Publier, Notifications, Profil).
class NavigationContainer extends ConsumerStatefulWidget {
  const NavigationContainer({super.key});

  static const int homeTab = 0;
  static const int exploreTab = 1;
  static const int publishTab = 2;
  static const int notificationsTab = 3;
  static const int profileTab = 4;

  @override
  ConsumerState<NavigationContainer> createState() =>
      _NavigationContainerState();
}

class _NavigationContainerState extends ConsumerState<NavigationContainer> {
  Timer? _unreadTimer;

  @override
  void initState() {
    super.initState();
    // La pastille suit l'événement `notification_new` ; elle est en plus
    // relue toutes les 60 s, par sécurité.
    _unreadTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) ref.read(notificationsUnreadProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Lu ici pour que les onglets suivent un changement de compte.
    ref.watch(authControllerProvider.select((s) => s.user));
    final unread = ref.watch(notificationsUnreadProvider);
    final selected = ref.watch(selectedTabProvider);

    const screens = <Widget>[
      HomeScreen(),
      ExploreScreen(),
      PublishScreen(),
      NotificationsScreen(),
      ProfileScreen(),
    ];
    final selectedIndex = selected < screens.length ? selected : 0;

    return Scaffold(
      // IndexedStack préserve l'état (position de scroll, filtres, saisie)
      // de chaque onglet quand on passe de l'un à l'autre.
      body: IndexedStack(index: selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          ref.read(selectedTabProvider.notifier).state = index;
          if (index == NavigationContainer.notificationsTab) {
            ref.read(notificationsControllerProvider.notifier).refresh();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Accueil',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Explorer',
          ),
          const NavigationDestination(
            icon: Icon(Icons.add_circle_outline_rounded),
            selectedIcon: Icon(Icons.add_circle_rounded),
            label: 'Publier',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.notifications_rounded),
            ),
            label: 'Notifications',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
