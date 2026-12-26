import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../jobs/presentation/controllers/job_controllers.dart';
import '../../../profile/presentation/controllers/profile_controllers.dart';
import '../../domain/entities/review.dart';
import '../controllers/review_controllers.dart';
import '../providers/review_providers.dart';

/// M16 Donner mon avis : étoiles, « Qu'est-ce qui n'a pas marché ? »,
/// commentaire facultatif.
///
/// La personne à noter et sa famille de reproches viennent de la fiche du
/// bara (`pending_reviews`), source de vérité du serveur.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.jobId, required this.userId});

  final int jobId;
  final int userId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final _comment = TextEditingController();
  int _rating = 0;
  final Set<ReviewIssue> _issues = {};

  /// « Tout s'est bien passé » : aucun reproche.
  bool _allGood = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send(PendingReview pending) async {
    FocusScope.of(context).unfocus();
    final text = _comment.text.trim();
    final draft = ReviewDraft(
      jobId: widget.jobId,
      targetId: widget.userId,
      targetIsOwner: pending.targetIsOwner,
      rating: _rating,
      issues: _allGood ? const [] : _issues.toList(),
      comment: text.isEmpty ? null : text,
    );
    final error = draft.validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _sending = true;
    });
    final result = await ref.read(createReviewUseCaseProvider).call(draft);
    if (!mounted) return;
    setState(() => _sending = false);
    result.match(
      (failure) => setState(() => _error = failure.message),
      (_) async {
        ref.invalidate(pendingReviewsProvider);
        ref.invalidate(publicProfileProvider(widget.userId));
        ref.invalidate(profileReviewsControllerProvider(widget.userId));
        showMessage(context, 'Merci, votre avis est enregistré.');
        // S'il reste quelqu'un à noter sur ce bara, on enchaîne.
        await ref
            .read(jobDetailControllerProvider(widget.jobId).notifier)
            .refresh();
        if (!mounted) return;
        final next = ref
            .read(jobDetailControllerProvider(widget.jobId))
            .valueOrNull
            ?.pendingReviews
            .where((p) => p.target.id != widget.userId)
            .firstOrNull;
        if (next != null) {
          context.pushReplacement(
            AppRoutes.jobReviewOf(widget.jobId, next.target.id),
          );
        } else {
          context.pop();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(jobDetailControllerProvider(widget.jobId));
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Donner mon avis')),
      body: job.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref
              .read(jobDetailControllerProvider(widget.jobId).notifier)
              .refresh(),
        ),
        data: (detail) {
          final pending = detail.pendingReviews
              .where((p) => p.target.id == widget.userId)
              .firstOrNull;
          if (pending == null) {
            return Center(
              child: EmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'Rien à noter ici',
                message: 'Vous avez déjà donné votre avis sur cette personne, '
                    'ou ce bara n\'est pas terminé.',
                actionLabel: 'Retour',
                onAction: () => context.pop(),
              ),
            );
          }
          final family =
              ReviewIssue.familyFor(targetIsOwner: pending.targetIsOwner);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Center(
                child: UserAvatar(
                  name: pending.target.fullName,
                  photoUrl: pending.target.photoUrl,
                  radius: 34,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                pending.target.fullName,
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                '${pending.targetIsOwner ? 'Goombosend' : 'Goomboiste'} · '
                '${pending.jobTitle}',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Center(
                child: StarRow(
                  rating: _rating,
                  size: 40,
                  onChanged: (value) => setState(() {
                    _rating = value;
                    _error = null;
                  }),
                ),
              ),
              const SizedBox(height: 16),
              Text('Qu\'est-ce qui n\'a pas marché ?',
                  style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilterChip(
                    label: const Text('Tout s\'est bien passé'),
                    selected: _allGood,
                    onSelected: (selected) => setState(() {
                      _allGood = selected;
                      if (selected) _issues.clear();
                    }),
                  ),
                  for (final issue in family)
                    FilterChip(
                      label: Text(issue.label),
                      selected: _issues.contains(issue),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _issues.add(issue);
                          _allGood = false;
                        } else {
                          _issues.remove(issue);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _comment,
                maxLength: 500,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Commentaire (facultatif)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Votre avis est visible sur son profil. Avec 3 étoiles ou '
                'moins, dites ce qui n\'a pas marché.',
                style:
                    textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _sending ? null : () => _send(pending),
                  child: Text(_sending ? 'Envoi…' : 'Envoyer mon avis'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
