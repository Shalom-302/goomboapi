import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../conversations/presentation/widgets/open_chat.dart';
import '../../domain/entities/job.dart';
import '../controllers/job_controllers.dart';

/// M7 Équipe : les goomboistes qui ont pris le bara, vus par le donneur.
class JobTeamScreen extends ConsumerWidget {
  const JobTeamScreen({super.key, required this.jobId});

  final int jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(jobTeamControllerProvider(jobId));
    final job = ref.watch(jobDetailControllerProvider(jobId)).valueOrNull;
    final controller = ref.read(jobTeamControllerProvider(jobId).notifier);
    // « Écrire » et « Écarter » suivent l'état du bara.
    final canWrite = job != null && !job.status.isOver;
    final canRelease = job != null &&
        (job.status == JobStatus.broadcasting ||
            job.status == JobStatus.open ||
            job.status == JobStatus.assigned);

    return Scaffold(
      appBar: AppBar(title: const Text('Équipe')),
      body: team.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(error: error, onRetry: controller.refresh),
        data: (cards) {
          final accepted = [
            for (final c in cards)
              if (c.status == CandidateStatus.accepted) c,
          ];
          final others = [
            for (final c in cards)
              if (c.status != CandidateStatus.accepted) c,
          ];
          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (job != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '${accepted.length} / ${job.workersNeeded} '
                      'pourvue${job.workersNeeded > 1 ? 's' : ''}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                if (accepted.isEmpty)
                  const EmptyState(
                    icon: Icons.hourglass_empty_rounded,
                    title: 'Personne pour le moment',
                    message: 'Le premier goomboiste qui accepte prend le '
                        'bara. Vous serez prévenu aussitôt.',
                  ),
                for (final card in accepted)
                  _MemberCard(
                    card: card,
                    onWrite: canWrite
                        ? () => openChat(context, ref, jobId, userId: card.user.id)
                        : null,
                    onRelease: canRelease
                        ? () => _release(context, ref, card)
                        : null,
                  ),
                if (others.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: Text(
                      'Places rendues',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final card in others) _MemberCard(card: card),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _release(
    BuildContext context,
    WidgetRef ref,
    CandidateCard card,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Écarter ${card.user.fullName} ?',
      message: 'Sa place sera rouverte et proposée à un autre goomboiste. '
          'Il sera prévenu.',
      confirmLabel: 'Écarter',
      destructive: true,
    );
    if (!ok) return;
    final result = await ref
        .read(jobTeamControllerProvider(jobId).notifier)
        .release(card.id);
    if (!context.mounted) return;
    result.match(
      (failure) => showMessage(context, failure.message, error: true),
      (_) => showMessage(context, 'La place est rouverte.'),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.card, this.onWrite, this.onRelease});

  final CandidateCard card;
  final VoidCallback? onWrite;
  final VoidCallback? onRelease;

  @override
  Widget build(BuildContext context) {
    final user = card.user;
    final textTheme = Theme.of(context).textTheme;
    final accepted = card.status == CandidateStatus.accepted;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          AppRoutes.publicProfileOf(user.id, jobId: card.jobId),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  UserAvatar(name: user.fullName, photoUrl: user.photoUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: textTheme.titleSmall),
                        const SizedBox(height: 3),
                        ReputationLabel(
                          ratingAvg: user.ratingAvg,
                          ratingCount: user.ratingCount,
                        ),
                      ],
                    ),
                  ),
                  if (!accepted) StatusBadge.muted(label: card.status.label),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                [
                  if (card.distanceM != null)
                    // Distance au moment de l'acceptation, approximative.
                    'à environ '
                        '${Formatters.distance(card.distanceM!).replaceFirst('à ', '')} '
                        'quand il a accepté',
                  if (user.place.isNotEmpty) user.place,
                  '${user.jobsDone} bara réalisé${user.jobsDone > 1 ? 's' : ''}',
                ].join(' · '),
                style:
                    textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
              if (user.skills.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  user.skills.map((s) => s.name).join(', '),
                  style: textTheme.bodySmall,
                ),
              ],
              if (onWrite != null || onRelease != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    if (onWrite != null)
                      FilledButton.icon(
                        onPressed: onWrite,
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Écrire'),
                      ),
                    if (onRelease != null)
                      OutlinedButton(
                        onPressed: onRelease,
                        child: const Text('Écarter'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
