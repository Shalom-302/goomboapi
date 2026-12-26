import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../shared/widgets/badges.dart';
import '../../domain/entities/job_draft.dart';
import '../controllers/job_controllers.dart';
import '../widgets/job_form.dart';

/// M4 Publier : un seul formulaire court, qui commence par « Quel bara ? ».
class PublishScreen extends ConsumerStatefulWidget {
  const PublishScreen({super.key});

  @override
  ConsumerState<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends ConsumerState<PublishScreen> {
  /// Changer de clé vide le formulaire après une publication.
  int _formVersion = 0;

  Future<String?> _publish(JobDraft draft) async {
    final result = await ref.read(publishJobProvider)(draft);
    if (!mounted) return null;
    return result.match(
      (failure) => failure.message,
      (job) {
        setState(() => _formVersion++);
        showMessage(
          context,
          'Bara publié. Les goomboistes proches sont prévenus.',
        );
        context.push(AppRoutes.jobDetailOf(job.id));
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Publier un bara')),
      body: JobForm(
        key: ValueKey(_formVersion),
        submitLabel: 'Publier le bara',
        onSubmit: _publish,
      ),
    );
  }
}
