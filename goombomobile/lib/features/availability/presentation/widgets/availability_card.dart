import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/badges.dart';
import '../../domain/entities/availability.dart';
import '../controllers/availability_controller.dart';

/// Carte de disponibilité de l'accueil : « Je suis disponible », puis compte
/// à rebours, « Prolonger de 2 h » et « Me rendre indisponible ».
class AvailabilityCard extends ConsumerStatefulWidget {
  const AvailabilityCard({super.key});

  @override
  ConsumerState<AvailabilityCard> createState() => _AvailabilityCardState();
}

class _AvailabilityCardState extends ConsumerState<AvailabilityCard> {
  Timer? _timer;
  bool _busy = false;
  bool _wasAvailable = false;

  @override
  void initState() {
    super.initState();
    // Le compte à rebours avance chaque seconde.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final availability = ref.read(availabilityControllerProvider).valueOrNull;
    final available = availability?.isAvailableAt(DateTime.now()) ?? false;
    // La session vient d'échoir : on relit l'état du serveur.
    if (_wasAvailable && !available) {
      ref.read(availabilityControllerProvider.notifier).refresh();
    }
    _wasAvailable = available;
    if (available) setState(() {});
  }

  Future<void> _run(
    Future<Either<Failure, Availability>> Function() action,
    String success,
  ) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    result.match(
      (failure) => showMessage(context, failure.message, error: true),
      (_) => showMessage(context, success),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(availabilityControllerProvider);
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(availabilityControllerProvider.notifier);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: state.when(
          loading: () => const SizedBox(
            height: 72,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          ),
          error: (error, _) => Row(
            children: [
              const Icon(Icons.cloud_off_rounded, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  error is Failure
                      ? error.message
                      : 'Disponibilité illisible pour le moment.',
                  style: textTheme.bodyMedium,
                ),
              ),
              TextButton(onPressed: controller.refresh, child: const Text('Réessayer')),
            ],
          ),
          data: (availability) {
            final now = DateTime.now();
            if (!availability.isAvailableAt(now)) {
              return _Off(
                availability: availability,
                busy: _busy,
                onActivate: () => _run(
                  controller.activate,
                  'Vous êtes disponible. Les bara proches vous seront proposés.',
                ),
              );
            }
            final left = availability.remainingAt(now);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const StatusBadge.success(
                      label: 'Disponible',
                      icon: Icons.bolt_rounded,
                    ),
                    const Spacer(),
                    Text(
                      Formatters.countdown(left),
                      style: AppTheme.display(
                        size: 22,
                        weight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Les nouveaux bara dans un rayon de ${availability.radiusKm} km '
                  'vous sont proposés en premier.',
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                  controller.activate,
                                  'Disponibilité prolongée.',
                                ),
                        child: Text(availability.extendLabel),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                  controller.deactivate,
                                  'Vous n\'êtes plus disponible.',
                                ),
                        child: const Text(
                          'Me rendre indisponible',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Off extends StatelessWidget {
  const _Off({
    required this.availability,
    required this.busy,
    required this.onActivate,
  });

  final Availability availability;
  final bool busy;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hours = availability.durationMinutes ~/ 60;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Prêt à prendre un bara ?', style: textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Rendez-vous disponible pendant $hours h : les bara publiés près de '
          'vous vous sont proposés en premier. Votre position n\'est lue qu\'à '
          'ce moment-là.',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : onActivate,
            icon: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bolt_rounded),
            label: const Text('Je suis disponible'),
          ),
        ),
      ],
    );
  }
}
