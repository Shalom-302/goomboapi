import 'package:equatable/equatable.dart';

/// Motif d'un signalement (CONTRAT §3).
enum ReportReason {
  noShow('no_show', 'Ne s\'est pas présenté'),
  unpaid('unpaid', 'N\'a pas payé'),
  fakeJob('fake_job', 'Annonce fausse ou trompeuse'),
  inappropriate('inappropriate', 'Comportement déplacé'),
  unsafe('unsafe', 'Travail dangereux ou illégal'),
  other('other', 'Autre');

  const ReportReason(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReportReason fromApi(String? value) =>
      values.firstWhere((r) => r.apiValue == value, orElse: () => other);
}

enum ReportStatus {
  open('open', 'À traiter'),
  resolved('resolved', 'Traité'),
  dismissed('dismissed', 'Classé sans suite');

  const ReportStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReportStatus fromApi(String? value) =>
      values.firstWhere((s) => s.apiValue == value, orElse: () => open);
}

class Report extends Equatable {
  const Report({
    required this.id,
    required this.reason,
    required this.details,
    required this.status,
    this.jobId,
    this.targetUserId,
    required this.createdTime,
  });

  final int id;
  final ReportReason reason;
  final String details;
  final ReportStatus status;
  final int? jobId;
  final int? targetUserId;
  final DateTime createdTime;

  @override
  List<Object?> get props =>
      [id, reason, details, status, jobId, targetUserId, createdTime];
}

/// Le signalement en cours de saisie (`POST /reports`).
class ReportDraft extends Equatable {
  const ReportDraft({
    this.targetUserId,
    this.jobId,
    required this.reason,
    required this.details,
  });

  final int? targetUserId;
  final int? jobId;
  final ReportReason? reason;
  final String details;

  /// Règles de l'entité Report (CONTRAT §4) ; `null` si tout est bon.
  String? validate() {
    if (targetUserId == null && jobId == null) {
      return 'Précisez le bara ou la personne que vous signalez.';
    }
    if (targetUserId != null && jobId == null) {
      return 'Signalez une personne depuis le bara que vous avez partagé.';
    }
    if (reason == null) return 'Choisissez un motif.';
    final n = details.trim().length;
    if (n < 10 || n > 1000) {
      return 'Expliquez ce qui s\'est passé (10 à 1 000 caractères).';
    }
    return null;
  }

  @override
  List<Object?> get props => [targetUserId, jobId, reason, details];
}
