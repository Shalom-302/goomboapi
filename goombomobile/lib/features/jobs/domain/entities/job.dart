import 'package:equatable/equatable.dart';

import '../../../../core/utils/geo.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../profile/domain/entities/profile.dart';
import '../../../reviews/domain/entities/review.dart';

/// Statut d'un bara (CONTRAT §3). `draft`, `published` et `disputed` sont
/// réservés : présents dans l'énumération, jamais produits.
enum JobStatus {
  broadcasting('broadcasting', 'Diffusion en cours'),
  open('open', 'Ouvert'),
  assigned('assigned', 'Complet'),
  inProgress('in_progress', 'En cours'),
  completed('completed', 'Terminé'),
  cancelled('cancelled', 'Annulé'),
  expired('expired', 'Expiré'),
  draft('draft', 'Brouillon'),
  published('published', 'Publié'),
  disputed('disputed', 'En litige');

  const JobStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static JobStatus fromApi(String? value) =>
      values.firstWhere((s) => s.apiValue == value, orElse: () => JobStatus.open);

  /// Statuts proposés comme filtre de « Mes bara » (les réservés exclus).
  static const List<JobStatus> produced = [
    broadcasting, open, assigned, inProgress, completed, cancelled, expired,
  ];

  /// Le bara est fini (plus aucune action possible dessus).
  bool get isOver =>
      this == completed || this == cancelled || this == expired;
}

/// Unité du montant.
enum PayUnit {
  forfait('forfait', 'pour la mission'),
  heure('heure', 'par heure'),
  jour('jour', 'par jour');

  const PayUnit(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static PayUnit fromApi(String? value) =>
      values.firstWhere((u) => u.apiValue == value, orElse: () => PayUnit.forfait);
}

/// Place d'un goomboiste sur un bara. `pending` est réservée.
enum CandidateStatus {
  accepted('accepted', 'Pris'),
  rejected('rejected', 'Écarté par le donneur'),
  withdrawn('withdrawn', 'Désisté'),
  pending('pending', 'En attente');

  const CandidateStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CandidateStatus? fromApi(String? value) {
    for (final s in values) {
      if (s.apiValue == value) return s;
    }
    return null;
  }

  static const List<CandidateStatus> produced = [accepted, rejected, withdrawn];
}

/// Tri de la recherche.
enum JobSort {
  recent('recent', 'Plus récents'),
  soonest('soonest', 'Bientôt'),
  payDesc('pay_desc', 'Mieux payés');

  const JobSort(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Un bara tel qu'il apparaît dans une liste (CONTRAT §5 bis, JobSummary).
class JobSummary extends Equatable {
  const JobSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.payAmount,
    required this.payUnit,
    required this.durationMinutes,
    required this.workersNeeded,
    required this.placesLeft,
    required this.scheduledAt,
    required this.commune,
    required this.communeValue,
    required this.quartier,
    required this.approxLatitude,
    required this.approxLongitude,
    this.distanceM,
    required this.status,
    this.isHidden = false,
    this.coverUrl,
    this.candidatesCount = 0,
    required this.createdTime,
    this.isMine = false,
    this.myCandidateStatus,
    this.applicationsOpen = false,
  });

  final int id;
  final String title;
  final JobCategory category;
  final int payAmount;
  final PayUnit payUnit;
  final int durationMinutes;
  final int workersNeeded;
  final int placesLeft;
  final DateTime scheduledAt;
  final Commune? commune;

  /// Valeur d'API de la commune (gardée si elle est inconnue de l'app).
  final String communeValue;
  final String quartier;

  /// Position floutée (centre de la maille de 0,005°).
  final double approxLatitude;
  final double approxLongitude;

  /// Distance arrondie à la centaine de mètres ; `null` sans ma position.
  final int? distanceM;
  final JobStatus status;
  final bool isHidden;
  final String? coverUrl;
  final int candidatesCount;
  final DateTime createdTime;
  final bool isMine;
  final CandidateStatus? myCandidateStatus;

  /// « Candidatures ouvertes », calculé par le serveur.
  final bool applicationsOpen;

  int get acceptedCount =>
      (workersNeeded - placesLeft).clamp(0, workersNeeded);

  bool get iAmAccepted => myCandidateStatus == CandidateStatus.accepted;

  GeoPoint get approxPoint => GeoPoint(approxLatitude, approxLongitude);

  /// « Cocody, Angré 7e tranche ».
  String get place =>
      [commune?.label ?? communeValue, quartier].where((s) => s.isNotEmpty).join(', ');

  @override
  List<Object?> get props => [
        id, title, category, payAmount, payUnit, durationMinutes,
        workersNeeded, placesLeft, scheduledAt, communeValue, quartier,
        approxLatitude, approxLongitude, distanceM, status, isHidden,
        coverUrl, candidatesCount, createdTime, isMine, myCandidateStatus,
        applicationsOpen,
      ];
}

/// Le donneur, tel qu'il apparaît sur la fiche d'un bara.
class OwnerCard extends Equatable {
  const OwnerCard({
    required this.id,
    required this.fullName,
    this.photoUrl,
    this.commune,
    this.memberSince,
    this.jobsPublished = 0,
    this.ratingAvg,
    this.ratingCount = 0,
  });

  final int id;
  final String fullName;
  final String? photoUrl;
  final Commune? commune;
  final DateTime? memberSince;
  final int jobsPublished;
  final double? ratingAvg;
  final int ratingCount;

  String get reputationLabel => reputationText(ratingAvg, ratingCount);

  @override
  List<Object?> get props => [
        id, fullName, photoUrl, commune, memberSince, jobsPublished,
        ratingAvg, ratingCount,
      ];
}

/// Lieu exact : servi au donneur et aux goomboistes pris, à personne d'autre.
class JobLocation extends Equatable {
  const JobLocation({this.address, required this.latitude, required this.longitude});

  final String? address;
  final double latitude;
  final double longitude;

  GeoPoint get point => GeoPoint(latitude, longitude);

  @override
  List<Object?> get props => [address, latitude, longitude];
}

/// État de la diffusion (donneur seulement).
class JobDiffusion extends Equatable {
  const JobDiffusion({
    required this.circle,
    required this.radiusKm,
    required this.notifiedCount,
    this.nextAt,
  });

  final int circle;
  final int radiusKm;
  final int notifiedCount;
  final DateTime? nextAt;

  @override
  List<Object?> get props => [circle, radiusKm, notifiedCount, nextAt];
}

/// La fiche complète d'un bara (JobDetail).
class JobDetail extends JobSummary {
  const JobDetail({
    required super.id,
    required super.title,
    required super.category,
    required super.payAmount,
    required super.payUnit,
    required super.durationMinutes,
    required super.workersNeeded,
    required super.placesLeft,
    required super.scheduledAt,
    required super.commune,
    required super.communeValue,
    required super.quartier,
    required super.approxLatitude,
    required super.approxLongitude,
    super.distanceM,
    required super.status,
    super.isHidden,
    super.coverUrl,
    super.candidatesCount,
    required super.createdTime,
    super.isMine,
    super.myCandidateStatus,
    super.applicationsOpen,
    required this.description,
    this.photoUrls = const [],
    this.requiredSkill,
    this.jobType,
    this.startedAt,
    this.completedAt,
    this.canStart = false,
    this.canComplete = false,
    this.canCancel = false,
    this.pendingReviews = const [],
    required this.owner,
    this.cancelReason,
    this.hiddenReason,
    this.location,
    this.diffusion,
  });

  final String description;
  final List<String> photoUrls;
  final Skill? requiredSkill;
  final JobType? jobType;
  final DateTime? startedAt;
  final DateTime? completedAt;

  /// Gestes du goombosend, décidés par le serveur (faux pour les autres).
  final bool canStart;
  final bool canComplete;
  final bool canCancel;

  /// Les avis que JE dois encore donner sur ce bara.
  final List<PendingReview> pendingReviews;
  final OwnerCard owner;
  final String? cancelReason;
  final String? hiddenReason;
  final JobLocation? location;
  final JobDiffusion? diffusion;

  /// Le donneur peut encore modifier le bara (`PATCH /jobs/{id}`).
  bool get canEdit =>
      isMine && (status == JobStatus.broadcasting || status == JobStatus.open);

  /// Des personnes ont déjà pris le bara : montant, unité, date, durée et
  /// lieu ne se modifient plus (CONTRAT §5, PATCH).
  bool get lockedFields => acceptedCount > 0;

  /// Le goomboiste peut encore se désister : pas une fois le bara démarré.
  bool get canWithdraw =>
      iAmAccepted &&
      (status == JobStatus.broadcasting ||
          status == JobStatus.open ||
          status == JobStatus.assigned);

  @override
  List<Object?> get props => [
        ...super.props, description, photoUrls, requiredSkill, jobType,
        startedAt, completedAt, canStart, canComplete, canCancel,
        pendingReviews, owner, cancelReason, hiddenReason, location, diffusion,
      ];
}

/// Une place prise sur un bara (Candidate).
class Candidate extends Equatable {
  const Candidate({
    required this.id,
    required this.jobId,
    required this.status,
    this.distanceM,
    required this.createdTime,
    this.decidedAt,
  });

  final int id;
  final int jobId;
  final CandidateStatus status;
  final int? distanceM;
  final DateTime createdTime;
  final DateTime? decidedAt;

  @override
  List<Object?> get props =>
      [id, jobId, status, distanceM, createdTime, decidedAt];
}

/// Un membre de l'équipe, vu par le donneur (CandidateCard).
class CandidateCard extends Candidate {
  const CandidateCard({
    required super.id,
    required super.jobId,
    required super.status,
    super.distanceM,
    required super.createdTime,
    super.decidedAt,
    required this.user,
  });

  final Profile user;

  @override
  List<Object?> get props => [...super.props, user];
}

/// Un bara que j'ai accepté (MyCandidate).
class MyCandidate extends Candidate {
  const MyCandidate({
    required super.id,
    required super.jobId,
    required super.status,
    super.distanceM,
    required super.createdTime,
    super.decidedAt,
    required this.job,
  });

  final JobSummary job;

  @override
  List<Object?> get props => [...super.props, job];
}

/// Photo téléversée (`POST /jobs/photos`).
class UploadedPhoto extends Equatable {
  const UploadedPhoto({required this.key, required this.url});

  final String key;
  final String url;

  @override
  List<Object?> get props => [key, url];
}

/// Critères de la recherche (`GET /jobs`).
class JobFilter extends Equatable {
  const JobFilter({
    this.query = '',
    this.categoryId,
    this.commune,
    this.payMin,
    this.sort = JobSort.recent,
  });

  final String query;
  final int? categoryId;
  final Commune? commune;
  final int? payMin;
  final JobSort sort;

  bool get isEmpty =>
      query.trim().isEmpty &&
      categoryId == null &&
      commune == null &&
      payMin == null;

  JobFilter copyWith({
    String? query,
    int? categoryId,
    bool clearCategory = false,
    Commune? commune,
    bool clearCommune = false,
    int? payMin,
    bool clearPayMin = false,
    JobSort? sort,
  }) {
    return JobFilter(
      query: query ?? this.query,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      commune: clearCommune ? null : (commune ?? this.commune),
      payMin: clearPayMin ? null : (payMin ?? this.payMin),
      sort: sort ?? this.sort,
    );
  }

  @override
  List<Object?> get props => [query, categoryId, commune, payMin, sort];
}
