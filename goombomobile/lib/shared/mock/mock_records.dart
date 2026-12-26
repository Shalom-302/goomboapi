import '../../core/utils/geo.dart';
import '../../features/catalog/domain/entities/catalog.dart';
import '../../features/jobs/domain/entities/job.dart';
import '../../features/notifications/domain/entities/app_notification.dart';
import '../../features/reports/domain/entities/report.dart';
import '../../features/reviews/domain/entities/review.dart';

/// Lignes de la « base » en mémoire du mode démonstration : mêmes champs que
/// les tables du backend (CONTRAT §4), y compris ce qui ne sort JAMAIS de
/// l'API (position exacte, téléphone). Les vues servies aux écrans sont
/// construites par `MockStore`, avec les mêmes règles de confidentialité.

class MockMember {
  MockMember({
    required this.id,
    required this.phone,
    required this.fullName,
    this.isAdmin = false,
    this.isActive = true,
    this.commune,
    this.quartier,
    this.bio,
    List<int>? skillIds,
    this.photoUrl,
    required this.memberSince,
    this.position,
    this.availableSince,
    this.availableUntil,
  }) : skillIds = skillIds ?? [];

  final int id;
  final String phone;
  String fullName;
  final bool isAdmin;
  bool isActive;
  Commune? commune;
  String? quartier;
  String? bio;
  List<int> skillIds;
  String? photoUrl;
  final DateTime memberSince;

  /// Position : n'existe que pendant la disponibilité (règle d'or 2).
  GeoPoint? position;
  DateTime? availableSince;
  DateTime? availableUntil;

  bool isAvailableAt(DateTime now) =>
      isActive &&
      !isAdmin &&
      position != null &&
      availableUntil != null &&
      availableUntil!.isAfter(now);
}

class MockJob {
  MockJob({
    required this.id,
    required this.ownerId,
    required this.categoryId,
    this.jobTypeId,
    this.requiredSkillId,
    required this.title,
    required this.description,
    required this.payAmount,
    required this.payUnit,
    required this.durationMinutes,
    required this.workersNeeded,
    required this.scheduledAt,
    required this.commune,
    required this.quartier,
    this.address,
    required this.point,
    List<String>? photos,
    this.status = JobStatus.broadcasting,
    this.cancelReason,
    this.isHidden = false,
    this.hiddenReason,
    this.diffusionCircle = 0,
    this.diffusionRadiusKm = 5,
    this.nextDiffusionAt,
    required this.createdTime,
    this.startedAt,
    this.completedAt,
  }) : photos = photos ?? [];

  final int id;
  final int ownerId;
  int categoryId;
  int? jobTypeId;
  int? requiredSkillId;
  String title;
  String description;
  int payAmount;
  PayUnit payUnit;
  int durationMinutes;
  int workersNeeded;
  DateTime scheduledAt;
  Commune commune;
  String quartier;
  String? address;

  /// Lieu exact (privé).
  GeoPoint point;
  List<String> photos;
  JobStatus status;
  String? cancelReason;
  bool isHidden;
  String? hiddenReason;
  int diffusionCircle;
  int diffusionRadiusKm;
  DateTime? nextDiffusionAt;
  final DateTime createdTime;
  DateTime? startedAt;
  DateTime? completedAt;

  /// Journal de diffusion : qui a déjà été notifié de ce bara.
  final Set<int> broadcastTo = {};

  DateTime get endsAt => scheduledAt.add(Duration(minutes: durationMinutes));
}

class MockCandidate {
  MockCandidate({
    required this.id,
    required this.jobId,
    required this.userId,
    required this.status,
    this.distanceM,
    required this.createdTime,
    this.decidedAt,
  });

  final int id;
  final int jobId;
  final int userId;
  CandidateStatus status;
  int? distanceM;
  final DateTime createdTime;
  DateTime? decidedAt;
}

class MockMessage {
  MockMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdTime,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String body;
  final DateTime createdTime;
}

class MockConversation {
  MockConversation({
    required this.id,
    required this.jobId,
    required this.workerId,
    this.ownerUnread = 0,
    this.workerUnread = 0,
  });

  final int id;
  final int jobId;
  final int workerId;
  int ownerUnread;
  int workerUnread;
  final List<MockMessage> messages = [];
}

class MockNotification {
  MockNotification({
    required this.id,
    required this.userId,
    required this.kind,
    required this.title,
    required this.body,
    this.jobId,
    this.conversationId,
    this.isRead = false,
    required this.createdTime,
  });

  final int id;
  final int userId;
  final NotificationKind kind;
  final String title;
  final String body;
  final int? jobId;
  final int? conversationId;
  bool isRead;
  final DateTime createdTime;
}

class MockReview {
  MockReview({
    required this.id,
    required this.jobId,
    required this.authorId,
    required this.targetId,
    required this.rating,
    List<ReviewIssue>? issues,
    this.comment,
    required this.createdTime,
  }) : issues = issues ?? [];

  final int id;
  final int jobId;
  final int authorId;
  final int targetId;
  final int rating;
  final List<ReviewIssue> issues;
  final String? comment;
  final DateTime createdTime;
}

class MockReport {
  MockReport({
    required this.id,
    required this.reporterId,
    this.targetUserId,
    this.jobId,
    required this.reason,
    required this.details,
    this.status = ReportStatus.open,
    this.adminNote,
    required this.createdTime,
  });

  final int id;
  final int reporterId;
  final int? targetUserId;
  final int? jobId;
  final ReportReason reason;
  final String details;
  ReportStatus status;
  String? adminNote;
  final DateTime createdTime;
}
