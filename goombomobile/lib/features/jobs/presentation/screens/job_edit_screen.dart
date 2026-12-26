import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/job_draft.dart';
import '../controllers/job_controllers.dart';
import '../widgets/job_form.dart';

/// M6 Modifier un bara : mêmes bornes que le serveur ; champs verrouillés
/// si des personnes ont déjà pris le bara.
class JobEditScreen extends ConsumerWidget {
  const JobEditScreen({super.key, required this.jobId});

  final int jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(jobDetailControllerProvider(jobId));
    final controller = ref.read(jobDetailControllerProvider(jobId).notifier);

    Future<String?> save(JobDraft changes) async {
      final result = await controller.save(changes);
      if (!context.mounted) return null;
      return result.match(
        (failure) => failure.message,
        (_) {
          showMessage(context, 'Bara modifié.');
          context.pop();
          return null;
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Modifier le bara')),
      body: state.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(error: error, onRetry: controller.refresh),
        data: (job) {
          if (!job.canEdit) {
            return const Center(
              child: EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Ce bara ne se modifie plus',
                message: 'Un bara complet, en cours ou terminé ne peut plus '
                    'être modifié.',
              ),
            );
          }
          // La clé fige le formulaire sur la version chargée : une relecture
          // en arrière-plan n'écrase pas la saisie.
          return JobForm(
            key: ValueKey('edit-${job.id}'),
            initial: job,
            submitLabel: 'Enregistrer',
            onSubmit: save,
          );
        },
      ),
    );
  }
}
