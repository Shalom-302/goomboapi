import 'package:equatable/equatable.dart';

/// Nature d'une notification (CONTRAT §3).
enum NotificationKind {
  jobNearby('job_nearby', 'Nouveau bara près de vous'),
  candidateReceived('candidate_received', 'Un goomboiste a accepté votre bara'),
  candidateAccepted('candidate_accepted', 'Ce bara est pour vous'),
  candidateRejected('candidate_rejected', 'Le donneur vous a écarté'),
  candidateWithdrawn('candidate_withdrawn', 'Un goomboiste s\'est désisté'),
  jobFull('job_full', 'Votre bara est complet'),
  accountSuspended('account_suspended', 'Compte suspendu'),
  jobStarted('job_started', 'Le bara commence'),
  jobCompleted('job_completed', 'Bara terminé : donnez votre avis'),
  reviewReceived('review_received', 'Vous avez reçu un avis'),
  jobUpdated('job_updated', 'Bara modifié'),
  jobCancelled('job_cancelled', 'Bara annulé'),
  jobExpired('job_expired', 'Bara expiré'),
  jobHidden('job_hidden', 'Bara masqué par la modération'),
  availabilityExpiring('availability_expiring', 'Disponibilité bientôt terminée'),
  availabilityExpired('availability_expired', 'Disponibilité terminée'),
  messageNew('message_new', 'Nouveau message'),
  other('other', 'Notification');

  const NotificationKind(this.apiValue, this.label);

  final String apiValue;
  final String label;

  /// Une nature inconnue (serveur plus récent) reste affichable.
  static NotificationKind fromApi(String? value) =>
      values.firstWhere((k) => k.apiValue == value, orElse: () => other);
}

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.jobId,
    this.conversationId,
    required this.isRead,
    required this.createdTime,
  });

  final int id;
  final NotificationKind kind;
  final String title;
  final String body;
  final int? jobId;
  final int? conversationId;
  final bool isRead;
  final DateTime createdTime;

  AppNotification asRead() => AppNotification(
        id: id,
        kind: kind,
        title: title,
        body: body,
        jobId: jobId,
        conversationId: conversationId,
        isRead: true,
        createdTime: createdTime,
      );

  @override
  List<Object?> get props =>
      [id, kind, title, body, jobId, conversationId, isRead, createdTime];
}
