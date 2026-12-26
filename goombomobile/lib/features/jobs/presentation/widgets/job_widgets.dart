import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../domain/entities/job.dart';

/// « 5 000 FCFA pour la mission », « 1 500 FCFA par heure ».
String payText(int amount, PayUnit unit) =>
    '${Formatters.fcfa(amount)} ${unit.label}';

/// « 1 / 3 pourvues ».
String placesText(JobSummary job) =>
    '${job.acceptedCount} / ${job.workersNeeded} '
    'pourvue${job.workersNeeded > 1 ? 's' : ''}';

/// Image d'illustration d'une catégorie : `assets/categories/<slug>.jpg`,
/// ou celle des « autres petits travaux » pour une catégorie inconnue.
class CategoryImage extends StatelessWidget {
  const CategoryImage({super.key, required this.slug, this.fit = BoxFit.cover});

  static const String fallbackSlug = 'autres-petits-travaux';

  static String assetOf(String slug) => 'assets/categories/$slug.jpg';

  final String slug;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetOf(slug.isEmpty ? fallbackSlug : slug),
      fit: fit,
      errorBuilder: (_, __, ___) => Image.asset(
        assetOf(fallbackSlug),
        fit: fit,
        errorBuilder: (_, __, ___) => const ColoredBox(
          color: AppColors.successBg,
          child: Center(
            child: Icon(Icons.handyman_outlined, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

/// L'image d'un bara : sa photo si elle existe, sinon celle de sa catégorie.
class JobImage extends StatelessWidget {
  const JobImage({super.key, required this.categorySlug, this.url});

  JobImage.of(JobSummary job, {super.key})
      : categorySlug = job.category.slug,
        url = job.coverUrl;

  final String categorySlug;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final category = CategoryImage(slug: categorySlug);
    if (url == null || url!.isEmpty) return category;
    return AppImage(url: url, fallback: category);
  }
}

/// Pastille du statut d'un bara.
class JobStatusBadge extends StatelessWidget {
  const JobStatusBadge({super.key, required this.status});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      JobStatus.broadcasting => StatusBadge.pending(
          label: status.label,
          icon: Icons.podcasts_rounded,
        ),
      JobStatus.open => StatusBadge.success(label: status.label),
      JobStatus.assigned => StatusBadge(label: status.label),
      JobStatus.inProgress => StatusBadge.pending(
          label: status.label,
          icon: Icons.play_arrow_rounded,
        ),
      JobStatus.completed => StatusBadge.success(
          label: status.label,
          icon: Icons.check_rounded,
        ),
      _ => StatusBadge.muted(label: status.label),
    };
  }
}

/// Un bara dans une liste : toucher ouvre sa fiche.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, this.trailing, this.showStatus = false});

  final JobSummary job;

  /// Pastille supplémentaire (statut de ma place, par exemple).
  final Widget? trailing;

  /// Affiche le statut du bara (listes « Mes bara »).
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.jobDetailOf(job.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: JobImage.of(job),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      payText(job.payAmount, job.payUnit),
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        job.place,
                        if (job.distanceM != null) Formatters.distance(job.distanceM!),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Formatters.dateTime(job.scheduledAt)} · '
                      '${Formatters.duration(job.durationMinutes)}',
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (showStatus)
                          JobStatusBadge(status: job.status)
                        else if (job.applicationsOpen)
                          StatusBadge.success(
                            label: job.placesLeft > 1
                                ? '${job.placesLeft} places'
                                : '1 place',
                          ),
                        if (job.isHidden)
                          const StatusBadge.muted(label: 'Masqué'),
                        if (job.isMine && !showStatus)
                          const StatusBadge(label: 'Votre bara'),
                        if (trailing != null) trailing!,
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne « icône + texte » des fiches.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.text, this.strong = false});

  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Titre de section d'une fiche.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
