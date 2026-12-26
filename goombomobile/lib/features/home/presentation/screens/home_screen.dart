import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_map.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../availability/presentation/controllers/availability_controller.dart';
import '../../../availability/presentation/widgets/availability_card.dart';
import '../../../conversations/presentation/controllers/conversation_controllers.dart';
import '../../../jobs/domain/entities/job.dart';
import '../../../jobs/presentation/controllers/job_controllers.dart';
import '../../../jobs/presentation/widgets/job_widgets.dart';
import '../../../navigation/navigation_container.dart';
import '../../../reviews/domain/entities/review.dart';
import '../../../reviews/presentation/controllers/review_controllers.dart';

/// M1 Accueil : ma disponibilité et les bara proches, en carte ou en liste.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _showMap = true;

  Future<void> _refresh() async {
    ref.invalidate(pendingReviewsProvider);
    await Future.wait([
      ref.read(nearbyControllerProvider.notifier).refresh(),
      ref.read(availabilityControllerProvider.notifier).refresh(),
      ref.read(conversationsUnreadProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final nearby = ref.watch(nearbyControllerProvider);
    final radius = ref.watch(homeRadiusProvider);
    final showZones = ref.watch(homeShowZonesProvider);
    final unreadMessages = ref.watch(conversationsUnreadProvider);
    final pending = ref.watch(pendingReviewsProvider).valueOrNull ?? const [];
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppConstants.appName,
          style: AppTheme.display(
            size: 22,
            weight: FontWeight.w800,
            color: AppColors.primaryDark,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.conversations),
            icon: Badge(
              isLabelVisible: unreadMessages > 0,
              label: Text(unreadMessages > 99 ? '99+' : '$unreadMessages'),
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (pending.isNotEmpty) _PendingReviewsCard(pending: pending),
            const AvailabilityCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Bara près de vous', style: textTheme.titleMedium),
                  ),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Carte'),
                        icon: Icon(Icons.map_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Liste'),
                        icon: Icon(Icons.list_rounded, size: 18),
                      ),
                    ],
                    selected: {_showMap},
                    onSelectionChanged: (value) =>
                        setState(() => _showMap = value.first),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final km in const [5, 10, 20])
                    ChoiceChip(
                      label: Text('$km km'),
                      selected: radius == km,
                      onSelected: (_) =>
                          ref.read(homeRadiusProvider.notifier).state = km,
                    ),
                  FilterChip(
                    label: const Text('Goomboistes disponibles'),
                    selected: showZones,
                    onSelected: (value) =>
                        ref.read(homeShowZonesProvider.notifier).state = value,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            nearby.when(
              skipLoadingOnRefresh: true,
              skipLoadingOnReload: true,
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: LoadingSpinner(),
              ),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () =>
                    ref.read(nearbyControllerProvider.notifier).refresh(),
              ),
              data: (state) {
                if (state.position == null) {
                  return _NoPosition(message: state.locationError);
                }
                return _Nearby(
                  state: state,
                  showMap: _showMap,
                  radiusKm: radius,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Rappel : il reste des avis à donner.
class _PendingReviewsCard extends StatelessWidget {
  const _PendingReviewsCard({required this.pending});

  final List<PendingReview> pending;

  @override
  Widget build(BuildContext context) {
    final first = pending.first;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      color: AppColors.pendingBg,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.star_rounded, color: AppColors.pendingFg, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pending.length > 1
                        ? 'Vous avez ${pending.length} avis à donner'
                        : 'Vous avez un avis à donner',
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Comment s\'est passé « ${first.jobTitle} » avec '
                    '${first.target.fullName} ?',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => context.push(
                AppRoutes.jobReviewOf(first.jobId, first.target.id),
              ),
              child: const Text('Noter'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Position inconnue : on propose le geste, ou la recherche par commune.
class _NoPosition extends ConsumerWidget {
  const _NoPosition({this.message});

  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        EmptyState(
          icon: Icons.location_searching_rounded,
          title: 'Où êtes-vous ?',
          message: message ??
              'Votre position sert à trouver les bara autour de vous. Elle '
                  'n\'est lue que lorsque vous le demandez.',
          actionLabel: 'Utiliser ma position',
          onAction: () => ref.read(nearbyControllerProvider.notifier).locate(),
        ),
        TextButton(
          onPressed: () => ref.read(selectedTabProvider.notifier).state =
              NavigationContainer.exploreTab,
          child: const Text('Voir les bara par commune'),
        ),
      ],
    );
  }
}

class _Nearby extends ConsumerWidget {
  const _Nearby({
    required this.state,
    required this.showMap,
    required this.radiusKm,
  });

  final NearbyState state;
  final bool showMap;
  final int radiusKm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = state.jobs;
    final position = state.position!;
    final zones = state.zones;
    final textTheme = Theme.of(context).textTheme;

    final summary = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Text(
        [
          jobs.isEmpty
              ? 'Aucun bara dans un rayon de $radiusKm km'
              : '${jobs.length} bara dans un rayon de $radiusKm km',
          if (zones != null)
            '${zones.count} goomboiste${zones.count > 1 ? 's' : ''} '
                'disponible${zones.count > 1 ? 's' : ''}',
        ].join(' · '),
        style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
      ),
    );

    if (showMap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          summary,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                height: 360,
                child: AppMap(
                  // La carte se recentre quand le rayon change.
                  key: ValueKey('home-map-$radiusKm'),
                  center: position,
                  zoom: switch (radiusKm) { 5 => 13.2, 10 => 12.2, _ => 11.2 },
                  circles: [
                    if (zones != null)
                      for (final zone in zones.zones)
                        zoneCircle(
                          GeoPoint(zone.latitude, zone.longitude),
                          radiusM: 550,
                          color: AppColors.accent,
                        ),
                  ],
                  markers: [
                    pinMarker(position),
                    for (final job in jobs)
                      jobMarker(
                        point: job.approxPoint,
                        label: Formatters.fcfaShort(job.payAmount),
                        highlighted: job.isMine,
                        onTap: () => _preview(context, job),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (jobs.isEmpty) const _NoJobs(),
        ],
      );
    }

    if (jobs.isEmpty) {
      return Column(children: [summary, const _NoJobs()]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        summary,
        for (final job in jobs) JobCard(job: job),
      ],
    );
  }

  /// Marqueur touché : aperçu du bara, puis sa fiche.
  void _preview(BuildContext context, JobSummary job) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IgnorePointer(child: JobCard(job: job)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.push(AppRoutes.jobDetailOf(job.id));
                    },
                    child: const Text('Voir le bara'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoJobs extends ConsumerWidget {
  const _NoJobs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Rien tout près pour le moment',
        message: 'Élargissez le rayon, ou rendez-vous disponible : les '
            'nouveaux bara vous seront proposés dès leur publication.',
        actionLabel: 'Explorer tous les bara',
        onAction: () => ref.read(selectedTabProvider.notifier).state =
            NavigationContainer.exploreTab,
      ),
    );
  }
}
