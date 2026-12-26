import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../widgets/job_widgets.dart';

/// Réponse à « Quel bara ? » : un type du catalogue, ou [type] nul pour
/// « Autre : écrire mon bara ».
class JobTypeChoice {
  const JobTypeChoice(this.type, {this.typed = ''});

  final JobType? type;

  /// Ce qui était saisi dans la recherche : sert d'intitulé de départ.
  final String typed;
}

/// « Quel bara ? » : recherche dans le catalogue, suggestions à la frappe
/// groupées par catégorie.
class JobTypePickerScreen extends ConsumerStatefulWidget {
  const JobTypePickerScreen({super.key});

  @override
  ConsumerState<JobTypePickerScreen> createState() =>
      _JobTypePickerScreenState();
}

class _JobTypePickerScreenState extends ConsumerState<JobTypePickerScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(jobTypesProvider);
    final categories = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Quel bara ?')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Décharger un camion, ménage, livraison…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: types.when(
              loading: () => const LoadingSpinner(),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(jobTypesProvider),
              ),
              data: (all) => categories.when(
                loading: () => const LoadingSpinner(),
                error: (error, _) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
                data: (cats) => _list(all, cats),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<JobType> all, List<JobCategory> categories) {
    final query = _search.text.trim();
    final found = searchJobTypes(all, query);
    // Lignes à plat : un en-tête par catégorie, puis ses types.
    final rows = <Object>[];
    for (final category in categories) {
      final mine = [
        for (final t in found)
          if (t.categoryId == category.id) t,
      ];
      if (mine.isEmpty) continue;
      rows
        ..add(category)
        ..addAll(mine);
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.successBg,
                  child: Icon(Icons.edit_outlined, color: AppColors.primary),
                ),
                title: const Text('Autre : écrire mon bara'),
                subtitle: Text(
                  found.isEmpty
                      ? 'Aucun type ne correspond : décrivez-le avec vos mots'
                      : 'Votre bara n\'est pas dans la liste',
                ),
                onTap: () => Navigator.of(context)
                    .pop(JobTypeChoice(null, typed: query)),
              ),
              const Divider(height: 1),
            ],
          );
        }
        final row = rows[index - 1];
        if (row is JobCategory) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: CategoryImage(slug: row.slug),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          );
        }
        final type = row as JobType;
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(left: 68, right: 16),
          title: Text(type.name),
          onTap: () => Navigator.of(context).pop(JobTypeChoice(type)),
        );
      },
    );
  }
}
