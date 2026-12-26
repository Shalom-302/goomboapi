import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/app_map.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../conversations/presentation/widgets/open_chat.dart';
import '../../domain/entities/job.dart';
import '../controllers/job_controllers.dart';
import '../widgets/job_widgets.dart';

/// M3 Détail d'un bara : la fiche, et tous les gestes du goomboiste et du
/// donneur. Les gestes proposés suivent ce que le serveur autorise
/// (`applications_open`, `can_start`, `can_complete`, `can_cancel`).
class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final int jobId;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  bool _busy = false;
  Timer? _poll;

  JobDetailController get _controller =>
      ref.read(jobDetailControllerProvider(widget.jobId).notifier);

  @override
  void initState() {
    super.initState();
    // Tant que la fiche est ouverte, l'état (places, diffusion) est relu
    // régulièrement : un bara se prend en quelques secondes.
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_busy) _controller.refresh();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message, {bool error = false}) {
    if (mounted) showMessage(context, message, error: error);
  }

  Future<void> _apply(JobDetail job) async {
    final ok = await confirmAction(
      context,
      title: 'Prendre ce bara ?',
      message: '« ${job.title} », ${payText(job.payAmount, job.payUnit)}, '
          '${Formatters.dateTime(job.scheduledAt)}. Le premier qui accepte le '
          'prend : le donneur compte sur vous.',
      confirmLabel: 'J\'accepte',
    );
    if (!ok) return;
    await _guard(() async {
      final result = await _controller.apply();
      result.match(
        (failure) => _say(failure.message, error: true),
        (_) => _say('Ce bara est pour vous. L\'adresse exacte est affichée.'),
      );
    });
  }

  Future<void> _withdraw() async {
    final ok = await confirmAction(
      context,
      title: 'Vous désister ?',
      message: 'Votre place sera rendue et proposée à un autre goomboiste.',
      confirmLabel: 'Me désister',
      destructive: true,
    );
    if (!ok) return;
    await _guard(() async {
      final result = await _controller.withdraw();
      result.match(
        (failure) => _say(failure.message, error: true),
        (_) => _say('Vous vous êtes désisté de ce bara.'),
      );
    });
  }

  Future<void> _start() async {
    final ok = await confirmAction(
      context,
      title: 'Démarrer le bara ?',
      message: 'Les goomboistes pris sont prévenus que le bara commence. '
          'Plus personne ne pourra le prendre ni se désister.',
      confirmLabel: 'Démarrer',
    );
    if (!ok) return;
    await _guard(() async {
      final result = await _controller.start();
      result.match(
        (failure) => _say(failure.message, error: true),
        (_) => _say('Le bara a commencé.'),
      );
    });
  }

  Future<void> _complete() async {
    final ok = await confirmAction(
      context,
      title: 'Terminer le bara ?',
      message: 'Le travail est fini ? Vous pourrez ensuite donner votre avis '
          'sur chaque goomboiste.',
      confirmLabel: 'Terminer',
    );
    if (!ok) return;
    await _guard(() async {
      final result = await _controller.complete();
      result.match(
        (failure) => _say(failure.message, error: true),
        (job) {
          _say('Bara terminé. Donnez votre avis.');
          final first = job.pendingReviews.firstOrNull;
          if (first != null && mounted) {
            context.push(AppRoutes.jobReviewOf(job.id, first.target.id));
          }
        },
      );
    });
  }

  Future<void> _cancel() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _CancelDialog(),
    );
    if (reason == null) return;
    await _guard(() async {
      final result = await _controller.cancel(reason);
      result.match(
        (failure) => _say(failure.message, error: true),
        (_) => _say('Bara annulé. Les goomboistes pris sont prévenus.'),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(jobDetailControllerProvider(widget.jobId));
    final job = state.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bara'),
        actions: [
          if (job != null && job.canEdit)
            IconButton(
              tooltip: 'Modifier',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(AppRoutes.jobEditOf(job.id)),
            ),
          if (job != null && !job.isMine)
            PopupMenuButton<String>(
              onSelected: (_) =>
                  context.push(AppRoutes.reportOf(jobId: job.id)),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'report', child: Text('Signaler ce bara')),
              ],
            ),
        ],
      ),
      body: state.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        skipError: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) =>
            ErrorView(error: error, onRetry: _controller.refresh),
        data: (job) => RefreshIndicator(
          onRefresh: _controller.refresh,
          child: _Body(
            job: job,
            busy: _busy,
            onWithdraw: _withdraw,
            onCancel: _cancel,
          ),
        ),
      ),
      bottomNavigationBar: job == null ? null : _bottomBar(job),
    );
  }

  /// Le geste principal du moment, toujours à portée de pouce.
  Widget? _bottomBar(JobDetail job) {
    Widget? button;
    if (job.isMine) {
      if (job.canComplete) {
        button = FilledButton.icon(
          onPressed: _busy ? null : _complete,
          icon: const Icon(Icons.flag_rounded),
          label: const Text('Terminer'),
        );
      } else if (job.canStart) {
        button = FilledButton.icon(
          onPressed: _busy ? null : _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Démarrer le bara'),
        );
      }
    } else if (job.iAmAccepted) {
      if (!job.status.isOver) {
        button = FilledButton.icon(
          onPressed: _busy ? null : () => openChat(context, ref, job.id),
          icon: const Icon(Icons.chat_bubble_outline_rounded),
          label: const Text('Écrire au donneur'),
        );
      }
    } else if (job.applicationsOpen) {
      button = FilledButton.icon(
        onPressed: _busy ? null : () => _apply(job),
        icon: const Icon(Icons.handshake_rounded),
        label: const Text('J\'accepte ce bara'),
      );
    }
    if (button == null) return null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(height: 52, child: button),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.job,
    required this.busy,
    required this.onWithdraw,
    required this.onCancel,
  });

  final JobDetail job;
  final bool busy;
  final VoidCallback onWithdraw;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final location = job.location;
    final category = CategoryImage(slug: job.category.slug);

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        // Les photos du bara, sinon l'image de sa catégorie.
        SizedBox(
          height: 210,
          child: job.photoUrls.isEmpty
              ? category
              : PageView(
                  children: [
                    for (final url in job.photoUrls)
                      AppImage(url: url, fallback: category),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  JobStatusBadge(status: job.status),
                  StatusBadge.muted(label: job.category.name),
                  if (job.isMine) const StatusBadge(label: 'Votre bara'),
                  if (job.iAmAccepted)
                    const StatusBadge.success(
                      label: 'Ce bara est pour vous',
                      icon: Icons.check_rounded,
                    ),
                  if (job.myCandidateStatus == CandidateStatus.rejected)
                    const StatusBadge.muted(label: 'Le donneur vous a écarté'),
                  if (job.myCandidateStatus == CandidateStatus.withdrawn)
                    const StatusBadge.muted(label: 'Vous vous êtes désisté'),
                ],
              ),
              const SizedBox(height: 10),
              Text(job.title, style: textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                payText(job.payAmount, job.payUnit),
                style: AppTheme.display(
                  size: 20,
                  weight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              if (job.isHidden)
                _Banner(
                  icon: Icons.visibility_off_outlined,
                  text: job.hiddenReason == null
                      ? 'Ce bara est masqué par la modération.'
                      : 'Bara masqué par la modération : ${job.hiddenReason}',
                ),
              if (job.status == JobStatus.cancelled)
                _Banner(
                  icon: Icons.cancel_outlined,
                  text: job.cancelReason == null
                      ? 'Ce bara a été annulé par le donneur.'
                      : 'Annulé par le donneur : ${job.cancelReason}',
                ),
              if (job.status == JobStatus.expired)
                const _Banner(
                  icon: Icons.timer_off_outlined,
                  text: 'Ce bara a expiré : sa date est passée.',
                ),
              if (!job.isMine &&
                  !job.iAmAccepted &&
                  !job.applicationsOpen &&
                  !job.status.isOver)
                const _Banner(
                  icon: Icons.lock_clock_outlined,
                  text: 'Trop tard, ce bara vient d\'être pris.',
                ),
              const SizedBox(height: 10),
              InfoRow(
                icon: Icons.event_rounded,
                text: Formatters.dateTime(job.scheduledAt),
                strong: true,
              ),
              InfoRow(
                icon: Icons.schedule_rounded,
                text: 'Durée prévue : ${Formatters.duration(job.durationMinutes)}',
              ),
              InfoRow(
                icon: Icons.groups_2_outlined,
                text: job.placesLeft > 0
                    ? '${job.placesLeft} place${job.placesLeft > 1 ? 's' : ''} '
                        'restante${job.placesLeft > 1 ? 's' : ''} sur '
                        '${job.workersNeeded}'
                    : 'Complet (${job.workersNeeded} '
                        'personne${job.workersNeeded > 1 ? 's' : ''})',
              ),
              InfoRow(
                icon: Icons.place_outlined,
                text: [
                  job.place,
                  if (job.distanceM != null) Formatters.distance(job.distanceM!),
                ].join(' · '),
              ),
              if (job.requiredSkill != null)
                InfoRow(
                  icon: Icons.verified_outlined,
                  text: 'Compétence demandée : ${job.requiredSkill!.name}',
                ),
              if (job.startedAt != null)
                InfoRow(
                  icon: Icons.play_circle_outline_rounded,
                  text: 'Démarré ${Formatters.dateTime(job.startedAt!)}',
                ),
              if (job.completedAt != null)
                InfoRow(
                  icon: Icons.flag_outlined,
                  text: 'Terminé ${Formatters.dateTime(job.completedAt!)}',
                ),
              const SectionTitle('Le travail'),
              Text(job.description, style: textTheme.bodyMedium),

              // --- Avis à donner ---
              if (job.pendingReviews.isNotEmpty) ...[
                const SectionTitle('Votre avis'),
                for (final pending in job.pendingReviews)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: AppColors.pendingBg,
                    child: ListTile(
                      leading: UserAvatar(
                        name: pending.target.fullName,
                        photoUrl: pending.target.photoUrl,
                        radius: 20,
                      ),
                      title: Text(pending.target.fullName),
                      subtitle: Text(
                        pending.targetIsOwner
                            ? 'Noter le goombosend'
                            : 'Donner mon avis',
                      ),
                      trailing: const Icon(
                        Icons.star_rounded,
                        color: AppColors.pendingFg,
                      ),
                      onTap: () => context.push(
                        AppRoutes.jobReviewOf(job.id, pending.target.id),
                      ),
                    ),
                  ),
              ],

              // --- Donneur : équipe et diffusion ---
              if (job.isMine) ...[
                const SectionTitle('Votre équipe'),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(
                      Icons.groups_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Équipe (${job.acceptedCount} / ${job.workersNeeded})',
                    ),
                    subtitle: Text(
                      job.acceptedCount == 0
                          ? 'Personne n\'a encore pris ce bara'
                          : 'Écrire aux goomboistes, voir leurs profils',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () =>
                        context.push(AppRoutes.jobCandidatesOf(job.id)),
                  ),
                ),
                if (job.diffusion != null &&
                    (job.status == JobStatus.broadcasting ||
                        job.status == JobStatus.open))
                  _Diffusion(job: job),
              ],

              // --- Lieu ---
              const SectionTitle('Le lieu'),
              if (location != null) ...[
                if (location.address != null && location.address!.isNotEmpty)
                  InfoRow(
                    icon: Icons.pin_drop_outlined,
                    text: location.address!,
                    strong: true,
                  ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Zone approximative. L\'adresse exacte est donnée à celui '
                    'qui prend le bara.',
                    style: textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox(
                  height: 190,
                  child: location != null
                      ? AppMap(
                          key: const ValueKey('exact'),
                          center: location.point,
                          zoom: 15.5,
                          interactive: false,
                          markers: [
                            pinMarker(location.point, icon: Icons.place_rounded),
                          ],
                        )
                      : AppMap(
                          key: const ValueKey('approx'),
                          center: job.approxPoint,
                          zoom: 14,
                          interactive: false,
                          circles: [zoneCircle(job.approxPoint, radiusM: 350)],
                        ),
                ),
              ),

              // --- Donneur ---
              if (!job.isMine) ...[
                const SectionTitle('Le donneur'),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: UserAvatar(
                      name: job.owner.fullName,
                      photoUrl: job.owner.photoUrl,
                    ),
                    title: Text(job.owner.fullName),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        ReputationLabel(
                          ratingAvg: job.owner.ratingAvg,
                          ratingCount: job.owner.ratingCount,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (job.owner.commune != null)
                              job.owner.commune!.label,
                            '${job.owner.jobsPublished} bara '
                                'publié${job.owner.jobsPublished > 1 ? 's' : ''}',
                          ].join(' · '),
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context
                        .push(AppRoutes.publicProfileOf(job.owner.id, jobId: job.id)),
                  ),
                ),
              ],

              // --- Gestes secondaires ---
              const SizedBox(height: 20),
              if (job.canWithdraw)
                OutlinedButton.icon(
                  onPressed: busy ? null : onWithdraw,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Me désister'),
                ),
              if (job.isMine && job.canCancel)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  onPressed: busy ? null : onCancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Annuler ce bara'),
                ),
              if (!job.isMine && job.iAmAccepted && job.status.isOver)
                OutlinedButton.icon(
                  onPressed: () => context.push(
                    AppRoutes.reportOf(jobId: job.id, userId: job.owner.id),
                  ),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Signaler le donneur'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pendingBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.pendingFg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: AppColors.pendingFg)),
          ),
        ],
      ),
    );
  }
}

/// État de la diffusion, pour le donneur : qui a été prévenu, et quand le
/// cercle s'élargit.
class _Diffusion extends StatelessWidget {
  const _Diffusion({required this.job});

  final JobDetail job;

  @override
  Widget build(BuildContext context) {
    final diffusion = job.diffusion!;
    final next = diffusion.nextAt;
    final wait = next?.difference(DateTime.now());
    final notified = diffusion.notifiedCount;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.podcasts_rounded, color: AppColors.infoFg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              [
                notified == 0
                    ? 'Aucun goomboiste disponible prévenu pour le moment'
                    : '$notified goomboiste${notified > 1 ? 's' : ''} '
                        'prévenu${notified > 1 ? 's' : ''}',
                'rayon de ${diffusion.radiusKm} km',
                if (job.status == JobStatus.broadcasting &&
                    wait != null &&
                    !wait.isNegative)
                  'élargissement dans ${Formatters.countdown(wait)}',
                if (job.status == JobStatus.open)
                  'visible de tous dans Explorer',
              ].join(' · '),
              style: const TextStyle(color: AppColors.infoFg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Motif d'annulation (5 à 300 caractères, comme le serveur).
class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reason.text.trim();
    if (text.length < 5 || text.length > 300) {
      setState(() => _error = 'Donnez le motif (5 à 300 caractères).');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Annuler ce bara ?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Les goomboistes qui l\'ont pris seront prévenus, avec votre motif.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            autofocus: true,
            maxLength: 300,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(
              labelText: 'Motif de l\'annulation',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Retour'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: _submit,
          child: const Text('Annuler le bara'),
        ),
      ],
    );
  }
}
