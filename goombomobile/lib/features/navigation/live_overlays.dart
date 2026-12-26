import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_theme.dart';
import '../../core/location/location_service.dart';
import '../../core/routing/app_routes.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_image.dart';
import '../../shared/widgets/badges.dart';
import '../conversations/domain/usecases/conversation_usecases.dart';
import '../conversations/presentation/providers/conversation_providers.dart';
import '../jobs/domain/entities/job.dart';
import '../jobs/domain/usecases/job_usecases.dart';
import '../jobs/presentation/controllers/job_controllers.dart';
import '../jobs/presentation/providers/job_providers.dart';
import '../jobs/presentation/widgets/job_widgets.dart';

/// Carte « Nouveau bara à 800 m » : s'ouvre par-dessus l'écran en cours
/// quand un bara proche est proposé (comme une course qui arrive).
class NewJobSheet extends ConsumerStatefulWidget {
  const NewJobSheet({super.key, required this.job});

  final JobDetail job;

  @override
  ConsumerState<NewJobSheet> createState() => _NewJobSheetState();
}

class _NewJobSheetState extends ConsumerState<NewJobSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref.read(applyJobUseCaseProvider).call(
          ApplyJobParams(widget.job.id, from: ref.read(lastPositionProvider)),
        );
    if (!mounted) return;
    result.match(
      (failure) => setState(() {
        _busy = false;
        // « Trop tard, ce bara vient d'être pris. »
        _error = failure.message;
      }),
      (_) {
        ref.invalidate(nearbyControllerProvider);
        ref.invalidate(myCandidatesControllerProvider);
        ref.invalidate(jobDetailControllerProvider(widget.job.id));
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        router.push(AppRoutes.jobDetailOf(widget.job.id));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              job.distanceM == null
                  ? 'Nouveau bara près de vous'
                  : 'Nouveau bara ${Formatters.distance(job.distanceM!)}',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: SizedBox(width: 92, height: 92, child: JobImage.of(job)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(job.title, style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        payText(job.payAmount, job.payUnit),
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${Formatters.dateTime(job.scheduledAt)} · '
                        '${Formatters.duration(job.durationMinutes)}',
                        style: textTheme.bodySmall,
                      ),
                      Text(job.place, style: textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                UserAvatar(
                  name: job.owner.fullName,
                  photoUrl: job.owner.photoUrl,
                  radius: 14,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(job.owner.fullName, style: textTheme.bodyMedium),
                ),
                ReputationLabel(
                  ratingAvg: job.owner.ratingAvg,
                  ratingCount: job.owner.ratingCount,
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _busy || _error != null ? null : _accept,
                icon: const Icon(Icons.handshake_rounded),
                label: Text(_busy ? 'Un instant…' : 'J\'accepte'),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push(AppRoutes.jobDetailOf(job.id));
                    },
                    child: const Text('Voir le détail'),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Plus tard'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte « Koffi arrive sur votre bara » : un goomboiste vient d'accepter.
class WorkerAcceptedSheet extends ConsumerStatefulWidget {
  const WorkerAcceptedSheet({
    super.key,
    required this.jobId,
    required this.jobTitle,
    required this.worker,
  });

  final int jobId;
  final String jobTitle;
  final CandidateCard worker;

  @override
  ConsumerState<WorkerAcceptedSheet> createState() =>
      _WorkerAcceptedSheetState();
}

class _WorkerAcceptedSheetState extends ConsumerState<WorkerAcceptedSheet> {
  bool _busy = false;

  Future<void> _write() async {
    setState(() => _busy = true);
    final result = await ref.read(openConversationUseCaseProvider).call(
          OpenConversationParams(widget.jobId, userId: widget.worker.user.id),
        );
    if (!mounted) return;
    final router = GoRouter.of(context);
    result.match(
      (failure) {
        setState(() => _busy = false);
        showMessage(context, failure.message, error: true);
      },
      (conversation) {
        Navigator.of(context).pop();
        router.push(AppRoutes.conversationOf(conversation.id));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.worker.user;
    final distance = widget.worker.distanceM;
    final textTheme = Theme.of(context).textTheme;
    final firstName = user.fullName.trim().split(RegExp(r'\s+')).first;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(name: user.fullName, photoUrl: user.photoUrl, radius: 34),
            const SizedBox(height: 12),
            Text(
              '$firstName arrive sur votre bara',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              widget.jobTitle,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ReputationLabel(
                  ratingAvg: user.ratingAvg,
                  ratingCount: user.ratingCount,
                ),
                if (distance != null)
                  Text(
                    'à environ '
                    '${Formatters.distance(distance).replaceFirst('à ', '')}',
                    style: textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _busy ? null : _write,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Lui écrire'),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push(AppRoutes.jobCandidatesOf(widget.jobId));
                    },
                    child: const Text('Voir l\'équipe'),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fermer'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
