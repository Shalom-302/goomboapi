import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/controllers/auth_state.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/conversations/presentation/screens/chat_screen.dart';
import '../../features/conversations/presentation/screens/conversations_screen.dart';
import '../../features/jobs/presentation/screens/explore_screen.dart';
import '../../features/jobs/presentation/screens/job_detail_screen.dart';
import '../../features/jobs/presentation/screens/job_edit_screen.dart';
import '../../features/jobs/presentation/screens/job_team_screen.dart';
import '../../features/jobs/presentation/screens/my_jobs_screen.dart';
import '../../features/jobs/presentation/screens/pick_location_screen.dart';
import '../../features/jobs/presentation/screens/publish_screen.dart';
import '../../features/navigation/navigation_container.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/profile/presentation/screens/public_profile_screen.dart';
import '../../features/reports/presentation/screens/report_screen.dart';
import '../../features/reviews/presentation/screens/review_screen.dart';
import 'app_routes.dart';

/// Navigateur racine : sert aux cartes qui s'ouvrent par-dessus n'importe
/// quel écran (nouveau bara proche, goomboiste qui accepte).
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Identifiant entier d'une URL (`-1` s'il est illisible : l'écran affiche
/// alors « introuvable » comme pour un identifiant inconnu).
int _id(GoRouterState state, [String name = 'id']) =>
    int.tryParse(state.pathParameters[name] ?? '') ?? -1;

int? _query(GoRouterState state, String name) =>
    int.tryParse(state.uri.queryParameters[name] ?? '');

/// Pont entre Riverpod et GoRouter.
///
/// GoRouter sait se rafraîchir quand un [Listenable] le notifie. On écoute
/// donc l'état d'authentification : à chaque changement, on appelle
/// `notifyListeners()`, ce qui force GoRouter à ré-évaluer `redirect`
/// (par exemple juste après une connexion réussie).
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen(authControllerProvider, (_, __) => notifyListeners());
  }
}

/// Le routeur de l'application, exposé comme un provider.
///
/// La fonction `redirect` est le véritable « portail » de l'app : elle est
/// rejouée à chaque navigation et décide, selon le statut d'authentification,
/// où l'utilisateur a le droit d'aller.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      final onSplash = location == AppRoutes.splash;
      final onAuthFlow =
          location == AppRoutes.welcome || location == AppRoutes.login;

      // Statut encore inconnu : on reste sur le splash le temps du contrôle.
      if (auth.status == AuthStatus.unknown) {
        return onSplash ? null : AppRoutes.splash;
      }

      // Non connecté : seul le tunnel d'authentification est autorisé.
      if (auth.status == AuthStatus.unauthenticated) {
        return onAuthFlow ? null : AppRoutes.welcome;
      }

      // Connecté mais profil incomplet (premier passage) : l'écran de
      // connexion affiche l'étape « Votre nom complet », on y reste.
      if (auth.needsProfile) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      // Connecté : on interdit le splash et le tunnel d'auth.
      if (onSplash || onAuthFlow) return AppRoutes.home;

      // Routes réservées à un rôle : les refuser ICI, par exemple
      // if (location == AppRoutes.xxx && !(auth.user?.isXxx ?? false)) {
      //   return AppRoutes.home;
      // }

      // `null` = aucune redirection, on laisse passer.
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const NavigationContainer(),
      ),
      // --- Écrans du domaine (CONTRAT §6) ---
      GoRoute(
        path: AppRoutes.explore,
        builder: (context, state) => const ExploreScreen(),
      ),
      GoRoute(
        path: AppRoutes.publish,
        builder: (context, state) => const PublishScreen(),
      ),
      GoRoute(
        path: AppRoutes.publishLocation,
        builder: (context, state) {
          final extra = state.extra;
          return PickLocationScreen(
            args: extra is PickLocationArgs ? extra : const PickLocationArgs(),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.jobDetail,
        builder: (context, state) => JobDetailScreen(jobId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.jobEdit,
        builder: (context, state) => JobEditScreen(jobId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.jobCandidates,
        builder: (context, state) => JobTeamScreen(jobId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.jobReview,
        builder: (context, state) => ReviewScreen(
          jobId: _id(state),
          userId: _id(state, 'userId'),
        ),
      ),
      GoRoute(
        path: AppRoutes.myJobs,
        builder: (context, state) => const MyJobsScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.publicProfile,
        builder: (context, state) => PublicProfileScreen(
          userId: _id(state),
          jobId: _query(state, 'job_id'),
        ),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileEdit,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.conversations,
        builder: (context, state) => const ConversationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.conversation,
        builder: (context, state) => ChatScreen(conversationId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.report,
        builder: (context, state) => ReportScreen(
          jobId: _query(state, 'job_id'),
          userId: _query(state, 'user_id'),
        ),
      ),
    ],
  );
});
