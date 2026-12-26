import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../reviews/domain/entities/review.dart';
import '../../../reviews/presentation/controllers/review_controllers.dart';
import '../controllers/profile_controllers.dart';

/// M10 Profil public : qui est cette personne, sa réputation et ses
/// derniers avis.
///
/// [jobId] est le bara partagé d'où l'on vient : « Signaler » en a besoin
/// (on ne signale une personne que depuis un bara partagé).
class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen({super.key, required this.userId, this.jobId});

  final int userId;
  final int? jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(publicProfileProvider(userId));
    final reviews = ref.watch(profileReviewsControllerProvider(userId));
    final me = ref.watch(authControllerProvider).user?.id;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          if (me != userId)
            PopupMenuButton<String>(
              onSelected: (_) => context.push(
                AppRoutes.reportOf(jobId: jobId, userId: userId),
              ),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'report', child: Text('Signaler')),
              ],
            ),
        ],
      ),
      body: state.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(publicProfileProvider(userId)),
        ),
        data: (profile) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Row(
              children: [
                UserAvatar(
                  name: profile.fullName,
                  photoUrl: profile.photoUrl,
                  radius: 38,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.fullName, style: textTheme.headlineSmall),
                      if (profile.place.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(profile.place, style: textTheme.bodySmall),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ReputationLabel(
                            ratingAvg: profile.ratingAvg,
                            ratingCount: profile.ratingCount,
                          ),
                          if (profile.isAvailable)
                            const StatusBadge.success(
                              label: 'Disponible',
                              icon: Icons.bolt_rounded,
                            )
                          else
                            const StatusBadge.muted(label: 'Indisponible'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              [
                '${profile.jobsDone} bara '
                    'réalisé${profile.jobsDone > 1 ? 's' : ''}',
                '${profile.jobsPublished} '
                    'publié${profile.jobsPublished > 1 ? 's' : ''}',
                if (profile.memberSince != null)
                  'membre depuis le ${Formatters.date(profile.memberSince!)}',
              ].join(' · '),
              style: textTheme.bodySmall,
            ),
            if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(profile.bio!, style: textTheme.bodyMedium),
            ],
            if (profile.skills.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Compétences', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final skill in profile.skills)
                    StatusBadge.success(label: skill.name),
                ],
              ),
            ],
            const SizedBox(height: 22),
            Text('Derniers avis', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            reviews.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: LoadingSpinner(),
              ),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () =>
                    ref.invalidate(profileReviewsControllerProvider(userId)),
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.fiber_new_outlined,
                    title: 'Nouveau sur GOOMBO',
                    message: 'Cette personne n\'a pas encore reçu d\'avis.',
                  );
                }
                return Column(
                  children: [
                    for (final review in page.items) _ReviewTile(review: review),
                    LoadMoreFooter(
                      hasMore: page.hasMore,
                      loading: page.loadingMore,
                      onLoadMore: () => ref
                          .read(profileReviewsControllerProvider(userId).notifier)
                          .loadMore(),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(
                  name: review.author.fullName,
                  photoUrl: review.author.photoUrl,
                  radius: 16,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(review.author.fullName, style: textTheme.titleSmall),
                ),
                StarRow(rating: review.rating, size: 16),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${review.jobTitle} · ${Formatters.date(review.createdTime)}',
              style: textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            if (review.issues.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final issue in review.issues)
                    StatusBadge.pending(label: issue.label),
                ],
              ),
            ],
            if (review.comment != null && review.comment!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.comment!, style: textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
