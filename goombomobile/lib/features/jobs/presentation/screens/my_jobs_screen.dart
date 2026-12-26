import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/paged.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/pickers.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../navigation/navigation_container.dart';
import '../../domain/entities/job.dart';
import '../controllers/job_controllers.dart';
import '../widgets/job_widgets.dart';

/// M8 Mes bara : ceux que j'ai publiés, ceux que j'ai acceptés.
class MyJobsScreen extends StatelessWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes bara'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Publiés'), Tab(text: 'Acceptés')],
          ),
        ),
        body: const TabBarView(children: [_PublishedTab(), _AcceptedTab()]),
      ),
    );
  }
}

class _PublishedTab extends ConsumerWidget {
  const _PublishedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(myJobsStatusProvider);
    final state = ref.watch(myJobsControllerProvider);
    final controller = ref.read(myJobsControllerProvider.notifier);
    return Column(
      children: [
        _StatusBar<JobStatus>(
          selected: status,
          options: [for (final s in JobStatus.produced) PickOption(s, s.label)],
          onChanged: (value) =>
              ref.read(myJobsStatusProvider.notifier).state = value,
        ),
        Expanded(
          child: _PagedList<JobSummary>(
            state: state,
            onRetry: controller.refresh,
            onLoadMore: controller.loadMore,
            empty: EmptyState(
              icon: Icons.campaign_outlined,
              title: status == null ? 'Aucun bara publié' : 'Rien dans ce statut',
              message: status == null
                  ? 'Publiez votre premier bara : les goomboistes proches '
                      'sont prévenus aussitôt.'
                  : 'Aucun de vos bara n\'a ce statut.',
              actionLabel: status == null ? 'Publier un bara' : null,
              onAction: status == null
                  ? () {
                      ref.read(selectedTabProvider.notifier).state =
                          NavigationContainer.publishTab;
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  : null,
            ),
            itemBuilder: (job) => JobCard(job: job, showStatus: true),
          ),
        ),
      ],
    );
  }
}

class _AcceptedTab extends ConsumerWidget {
  const _AcceptedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(myCandidatesStatusProvider);
    final state = ref.watch(myCandidatesControllerProvider);
    final controller = ref.read(myCandidatesControllerProvider.notifier);
    return Column(
      children: [
        _StatusBar<CandidateStatus>(
          selected: status,
          options: [
            for (final s in CandidateStatus.produced) PickOption(s, s.label),
          ],
          onChanged: (value) =>
              ref.read(myCandidatesStatusProvider.notifier).state = value,
        ),
        Expanded(
          child: _PagedList<MyCandidate>(
            state: state,
            onRetry: controller.refresh,
            onLoadMore: controller.loadMore,
            empty: EmptyState(
              icon: Icons.handshake_outlined,
              title: status == null ? 'Aucun bara accepté' : 'Rien dans ce statut',
              message: status == null
                  ? 'Rendez-vous disponible sur l\'accueil : le premier qui '
                      'accepte un bara le prend.'
                  : 'Aucun de vos bara n\'a ce statut.',
            ),
            itemBuilder: (candidate) => JobCard(
              job: candidate.job,
              showStatus: true,
              trailing: switch (candidate.status) {
                CandidateStatus.accepted =>
                  StatusBadge.success(label: candidate.status.label),
                _ => StatusBadge.muted(label: candidate.status.label),
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Filtre de statut : « Tous » puis une puce par statut.
class _StatusBar<T> extends StatelessWidget {
  const _StatusBar({
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  final T? selected;
  final List<PickOption<T>> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Tous'),
              selected: selected == null,
              onSelected: (_) => onChanged(null),
            ),
          ),
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(option.label),
                selected: selected == option.value,
                onSelected: (_) => onChanged(option.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _PagedList<T> extends StatelessWidget {
  const _PagedList({
    required this.state,
    required this.onRetry,
    required this.onLoadMore,
    required this.empty,
    required this.itemBuilder,
  });

  final AsyncValue<PagedState<T>> state;
  final Future<void> Function() onRetry;
  final VoidCallback onLoadMore;
  final Widget empty;
  final Widget Function(T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return state.when(
      loading: () => const LoadingSpinner(),
      error: (error, _) => ErrorView(error: error, onRetry: onRetry),
      data: (page) {
        if (page.items.isEmpty) {
          return Center(child: SingleChildScrollView(child: empty));
        }
        return RefreshIndicator(
          onRefresh: onRetry,
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: page.items.length + 1,
            itemBuilder: (context, index) {
              if (index == page.items.length) {
                return LoadMoreFooter(
                  hasMore: page.hasMore,
                  loading: page.loadingMore,
                  onLoadMore: onLoadMore,
                );
              }
              return itemBuilder(page.items[index]);
            },
          ),
        );
      },
    );
  }
}
