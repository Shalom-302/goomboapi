import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/pickers.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../domain/entities/job.dart';
import '../controllers/job_controllers.dart';
import '../widgets/job_widgets.dart';

/// M2 Explorer : tous les bara ouverts, avec recherche, filtres et tri.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  /// Montants minimums proposés (FCFA).
  static const List<int> _payFloors = [1000, 2000, 5000, 10000, 20000];

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        ref.read(exploreControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(exploreFilterProvider.notifier).setQuery(value.trim());
    });
  }

  Future<void> _pickCategory(JobFilter filter) async {
    final categories = ref.read(categoriesProvider).valueOrNull;
    if (categories == null) return;
    final picked = await pickOption<int>(
      context,
      title: 'Catégorie',
      allLabel: 'Toutes les catégories',
      selected: filter.categoryId,
      options: [for (final c in categories) PickOption(c.id, c.name)],
    );
    if (picked == null) return;
    ref.read(exploreFilterProvider.notifier).setCategory(picked.value);
  }

  Future<void> _pickCommune(JobFilter filter) async {
    final communes = ref.read(communesProvider).valueOrNull;
    final picked = await pickOption<Commune>(
      context,
      title: 'Commune',
      allLabel: 'Toutes les communes',
      selected: filter.commune,
      options: [
        if (communes != null)
          for (final c in communes)
            if (c.commune != null) PickOption(c.commune!, c.label),
        if (communes == null)
          for (final c in Commune.values) PickOption(c, c.label),
      ],
    );
    if (picked == null) return;
    ref.read(exploreFilterProvider.notifier).setCommune(picked.value);
  }

  Future<void> _pickPayMin(JobFilter filter) async {
    final picked = await pickOption<int>(
      context,
      title: 'Montant minimum',
      allLabel: 'Tous les montants',
      selected: filter.payMin,
      options: [
        for (final v in _payFloors) PickOption(v, 'Au moins ${Formatters.fcfa(v)}'),
      ],
    );
    if (picked == null) return;
    ref.read(exploreFilterProvider.notifier).setPayMin(picked.value);
  }

  Future<void> _pickSort(JobFilter filter) async {
    final picked = await pickOption<JobSort>(
      context,
      title: 'Trier par',
      selected: filter.sort,
      options: [for (final s in JobSort.values) PickOption(s, s.label)],
    );
    final sort = picked?.value;
    if (sort == null) return;
    ref.read(exploreFilterProvider.notifier).setSort(sort);
  }

  void _reset() {
    _search.clear();
    ref.read(exploreFilterProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exploreFilterProvider);
    final results = ref.watch(exploreControllerProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    ref.watch(communesProvider);
    final category =
        categories.where((c) => c.id == filter.categoryId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Explorer')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Chercher un bara (ménage, livraison…)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _onSearchChanged('');
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterPill(
                  label: category?.name ?? 'Catégorie',
                  active: filter.categoryId != null,
                  onTap: () => _pickCategory(filter),
                ),
                FilterPill(
                  label: filter.commune?.label ?? 'Commune',
                  active: filter.commune != null,
                  onTap: () => _pickCommune(filter),
                ),
                FilterPill(
                  label: filter.payMin == null
                      ? 'Montant minimum'
                      : 'Dès ${Formatters.fcfa(filter.payMin!)}',
                  active: filter.payMin != null,
                  onTap: () => _pickPayMin(filter),
                ),
                FilterPill(
                  label: filter.sort.label,
                  icon: Icons.sort_rounded,
                  active: false,
                  onTap: () => _pickSort(filter),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: results.when(
              loading: () => const LoadingSpinner(),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () =>
                    ref.read(exploreControllerProvider.notifier).refresh(),
              ),
              data: (state) {
                if (state.items.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Aucun bara trouvé',
                        message: filter.isEmpty
                            ? 'Aucun bara n\'est ouvert pour le moment. '
                                'Revenez un peu plus tard.'
                            : 'Aucun bara ne correspond à ces critères.',
                        actionLabel: filter.isEmpty ? null : 'Effacer les filtres',
                        onAction: filter.isEmpty ? null : _reset,
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(exploreControllerProvider.notifier).refresh(),
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: state.items.length + 2,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                          child: Text(
                            '${state.total} bara',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        );
                      }
                      if (index == state.items.length + 1) {
                        return LoadMoreFooter(
                          hasMore: state.hasMore,
                          loading: state.loadingMore,
                          onLoadMore: () => ref
                              .read(exploreControllerProvider.notifier)
                              .loadMore(),
                        );
                      }
                      return JobCard(job: state.items[index - 1]);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
