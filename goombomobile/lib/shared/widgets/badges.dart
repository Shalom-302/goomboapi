import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Pastille de statut (texte court sur fond teinté).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.background = AppColors.infoBg,
    this.foreground = AppColors.infoFg,
    this.icon,
  });

  const StatusBadge.success({super.key, required this.label, this.icon})
      : background = AppColors.successBg,
        foreground = AppColors.successFg;

  const StatusBadge.pending({super.key, required this.label, this.icon})
      : background = AppColors.pendingBg,
        foreground = AppColors.pendingFg;

  const StatusBadge.muted({super.key, required this.label, this.icon})
      : background = AppColors.border,
        foreground = AppColors.textSecondary;

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Réputation d'un membre : étoile + « 4,6 (12 avis) », ou « Nouveau » tant
/// qu'il n'a reçu aucun avis (jamais « 0 »).
class ReputationLabel extends StatelessWidget {
  const ReputationLabel({
    super.key,
    required this.ratingAvg,
    required this.ratingCount,
    this.compact = false,
  });

  final double? ratingAvg;
  final int ratingCount;

  /// Sans le nombre d'avis.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isNew = ratingAvg == null || ratingCount <= 0;
    if (isNew) {
      return const StatusBadge(label: 'Nouveau', icon: Icons.fiber_new_outlined);
    }
    final text = compact
        ? Formatters.rating(ratingAvg!)
        : '${Formatters.rating(ratingAvg!)} ($ratingCount avis)';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 18, color: AppColors.pendingFg),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ],
    );
  }
}

/// Une ligne de 1 à 5 étoiles (lecture seule, ou saisie avec [onChanged]).
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.rating, this.size = 18, this.onChanged});

  final int rating;
  final double size;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          onChanged == null
              ? Icon(
                  i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size,
                  color: AppColors.pendingFg,
                )
              : IconButton(
                  onPressed: () => onChanged!(i),
                  tooltip: '$i étoile${i > 1 ? 's' : ''}',
                  iconSize: size,
                  icon: Icon(
                    i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.pendingFg,
                  ),
                ),
      ],
    );
  }
}

/// Message bref en bas d'écran.
void showMessage(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : AppColors.primaryDark,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Boîte de confirmation ; renvoie vrai si l'action est confirmée.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Retour'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.error)
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Pied de liste paginée : « Voir plus » ou indicateur de chargement.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.hasMore,
    required this.loading,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool loading;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (!hasMore) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: loading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : OutlinedButton(onPressed: onLoadMore, child: const Text('Voir plus')),
      ),
    );
  }
}
