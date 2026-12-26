import 'package:equatable/equatable.dart';

/// « Qu'est-ce qui n'a pas marché ? » (CONTRAT §3, `ReviewIssue`).
///
/// Deux familles : ce qu'on reproche à un goomboiste, ce qu'on reproche à un
/// goombosend. `rude` appartient aux deux.
enum ReviewIssue {
  late('late', 'En retard', worker: true),
  noShow('no_show', 'N\'est pas venu', worker: true),
  poorWork('poor_work', 'Travail mal fait', worker: true),
  leftEarly('left_early', 'Parti avant la fin', worker: true),
  unpaid('unpaid', 'N\'a pas payé', owner: true),
  paidLess('paid_less', 'A payé moins que prévu', owner: true),
  jobDiffers('job_differs', 'Travail différent de l\'annonce', owner: true),
  unsafe('unsafe', 'Conditions dangereuses', owner: true),
  rude('rude', 'Comportement déplacé', worker: true, owner: true);

  const ReviewIssue(
    this.apiValue,
    this.label, {
    this.worker = false,
    this.owner = false,
  });

  final String apiValue;
  final String label;

  /// Peut être reproché à un goomboiste.
  final bool worker;

  /// Peut être reproché à un goombosend.
  final bool owner;

  static ReviewIssue? fromApi(String? value) {
    for (final i in values) {
      if (i.apiValue == value) return i;
    }
    return null;
  }

  /// Les reproches proposés selon la personne notée.
  static List<ReviewIssue> familyFor({required bool targetIsOwner}) => [
        for (final i in values)
          if (targetIsOwner ? i.owner : i.worker) i,
      ];
}

/// Une personne citée dans un avis.
class ReviewParty extends Equatable {
  const ReviewParty({required this.id, required this.fullName, this.photoUrl});

  final int id;
  final String fullName;
  final String? photoUrl;

  @override
  List<Object?> get props => [id, fullName, photoUrl];
}

/// Un avis donné après un bara.
class Review extends Equatable {
  const Review({
    required this.id,
    required this.jobId,
    required this.jobTitle,
    required this.author,
    required this.targetId,
    required this.rating,
    this.issues = const [],
    this.comment,
    required this.createdTime,
  });

  final int id;
  final int jobId;
  final String jobTitle;
  final ReviewParty author;
  final int targetId;
  final int rating;
  final List<ReviewIssue> issues;
  final String? comment;
  final DateTime createdTime;

  @override
  List<Object?> get props =>
      [id, jobId, jobTitle, author, targetId, rating, issues, comment, createdTime];
}

/// Un avis que je dois encore donner.
class PendingReview extends Equatable {
  const PendingReview({
    required this.jobId,
    required this.jobTitle,
    this.completedAt,
    required this.target,
    required this.targetIsOwner,
  });

  final int jobId;
  final String jobTitle;
  final DateTime? completedAt;
  final ReviewParty target;

  /// Vrai si la personne à noter est le goombosend : choisit la famille de
  /// reproches proposée.
  final bool targetIsOwner;

  @override
  List<Object?> get props =>
      [jobId, jobTitle, completedAt, target, targetIsOwner];
}

/// L'avis en cours de saisie (`POST /jobs/{id}/reviews`).
class ReviewDraft extends Equatable {
  const ReviewDraft({
    required this.jobId,
    required this.targetId,
    required this.targetIsOwner,
    required this.rating,
    this.issues = const [],
    this.comment,
  });

  final int jobId;
  final int targetId;
  final bool targetIsOwner;
  final int rating;
  final List<ReviewIssue> issues;
  final String? comment;

  /// Règles de l'entité Review (CONTRAT §4) ; `null` si tout est bon.
  String? validate() {
    if (rating < 1 || rating > 5) return 'Choisissez une note de 1 à 5 étoiles.';
    final text = comment?.trim() ?? '';
    if (text.length > 500) {
      return 'Le commentaire ne doit pas dépasser 500 caractères.';
    }
    if (issues.toSet().length > 5) return 'Cochez 5 points au plus.';
    final family = ReviewIssue.familyFor(targetIsOwner: targetIsOwner);
    if (issues.any((i) => !family.contains(i))) {
      return 'Ces points ne concernent pas la personne notée.';
    }
    if (rating <= 3 && issues.isEmpty && text.isEmpty) {
      return 'Dites-nous ce qui n\'a pas marché.';
    }
    return null;
  }

  @override
  List<Object?> get props =>
      [jobId, targetId, targetIsOwner, rating, issues, comment];
}
