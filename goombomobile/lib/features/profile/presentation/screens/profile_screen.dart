import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/phone.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../conversations/presentation/controllers/conversation_controllers.dart';
import '../../../navigation/session_reset.dart';
import '../controllers/profile_controllers.dart';

/// M11 Mon profil : identité, réputation, accès à Mes bara, aux messages,
/// à la modification du profil, et déconnexion.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myProfileControllerProvider);
    final unreadMessages = ref.watch(conversationsUnreadProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: state.when(
        skipLoadingOnRefresh: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.read(myProfileControllerProvider.notifier).refresh(),
        ),
        data: (profile) => RefreshIndicator(
          onRefresh: () =>
              ref.read(myProfileControllerProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    UserAvatar(
                      name: profile.fullName,
                      photoUrl: profile.photoUrl,
                      radius: 32,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile.fullName, style: textTheme.titleLarge),
                          if (profile.phone != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              formatPhone(profile.phone!),
                              style: textTheme.bodySmall,
                            ),
                          ],
                          if (profile.place.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(profile.place, style: textTheme.bodySmall),
                          ],
                          const SizedBox(height: 8),
                          ReputationLabel(
                            ratingAvg: profile.ratingAvg,
                            ratingCount: profile.ratingCount,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Stat(value: profile.jobsDone, label: 'bara réalisés'),
                  const SizedBox(width: 10),
                  _Stat(value: profile.jobsPublished, label: 'bara publiés'),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.work_outline_rounded),
                      title: const Text('Mes bara'),
                      subtitle: const Text('Publiés et acceptés'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.myJobs),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline_rounded),
                      title: const Text('Messages'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (unreadMessages > 0)
                            Badge(label: Text('$unreadMessages')),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                      onTap: () => context.push(AppRoutes.conversations),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Modifier mon profil'),
                      subtitle: const Text('Photo, quartier, compétences'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.profileEdit),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.visibility_outlined),
                      title: const Text('Voir mon profil public'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(AppRoutes.publicProfileOf(profile.id)),
                    ),
                  ],
                ),
              ),
              if (AppEnvironment.useMockData) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.pendingBg,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    'Mode démonstration : les données affichées sont des '
                    'exemples enregistrés dans l\'application. Les autres '
                    'personnes répondent toutes seules.',
                    style: textTheme.bodySmall
                        ?.copyWith(color: AppColors.pendingFg, fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).logout();
                  // Les listes en cache appartiennent à l'ancien compte.
                  resetSessionState(ref);
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Se déconnecter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text('$value', style: textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
