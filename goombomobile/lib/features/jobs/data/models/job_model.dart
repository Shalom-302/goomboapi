import '../../../../core/utils/api_date.dart';
import '../../../catalog/data/models/catalog_models.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../profile/data/models/profile_model.dart';
import '../../../reviews/data/models/review_model.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';

/// Lecture / écriture JSON des bara (CONTRAT §5 bis).
class JobModel {
  const JobModel._();

  static Map<String, dynamic> _map(dynamic json) =>
      (json as Map).cast<String, dynamic>();

  static int _int(dynamic v, [int fallback = 0]) =>
      (v as num?)?.toInt() ?? fallback;

  static JobSummary summary(dynamic json) {
    final m = _map(json);
    return JobSummary(
      id: _int(m['id']),
      title: m['title'] as String? ?? '',
      category: CatalogModels.category(m['category']),
      payAmount: _int(m['pay_amount']),
      payUnit: PayUnit.fromApi(m['pay_unit'] as String?),
      durationMinutes: _int(m['duration_minutes']),
      workersNeeded: _int(m['workers_needed'], 1),
      placesLeft: _int(m['places_left']),
      scheduledAt: parseApiDate(m['scheduled_at']) ?? DateTime.now(),
      commune: Commune.fromApi(m['commune'] as String?),
      communeValue: m['commune'] as String? ?? '',
      quartier: m['quartier'] as String? ?? '',
      approxLatitude: (m['approx_latitude'] as num?)?.toDouble() ?? 0,
      approxLongitude: (m['approx_longitude'] as num?)?.toDouble() ?? 0,
      distanceM: (m['distance_m'] as num?)?.toInt(),
      status: JobStatus.fromApi(m['status'] as String?),
      isHidden: m['is_hidden'] as bool? ?? false,
      coverUrl: m['cover_url'] as String?,
      candidatesCount: _int(m['candidates_count']),
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
      isMine: m['is_mine'] as bool? ?? false,
      myCandidateStatus:
          CandidateStatus.fromApi(m['my_candidate_status'] as String?),
      applicationsOpen: m['applications_open'] as bool? ?? false,
    );
  }

  static List<JobSummary> summaries(dynamic json) =>
      [for (final e in (json as List? ?? const [])) summary(e)];

  static OwnerCard owner(dynamic json) {
    final m = _map(json);
    return OwnerCard(
      id: _int(m['id']),
      fullName: m['full_name'] as String? ?? '',
      photoUrl: m['photo_url'] as String?,
      commune: Commune.fromApi(m['commune'] as String?),
      memberSince: parseApiDate(m['member_since']),
      jobsPublished: _int(m['jobs_published']),
      ratingAvg: (m['rating_avg'] as num?)?.toDouble(),
      ratingCount: _int(m['rating_count']),
    );
  }

  static JobDetail detail(dynamic json) {
    final m = _map(json);
    final s = summary(m);
    final location = m['location'];
    final diffusion = m['diffusion'];
    return JobDetail(
      id: s.id,
      title: s.title,
      category: s.category,
      payAmount: s.payAmount,
      payUnit: s.payUnit,
      durationMinutes: s.durationMinutes,
      workersNeeded: s.workersNeeded,
      placesLeft: s.placesLeft,
      scheduledAt: s.scheduledAt,
      commune: s.commune,
      communeValue: s.communeValue,
      quartier: s.quartier,
      approxLatitude: s.approxLatitude,
      approxLongitude: s.approxLongitude,
      distanceM: s.distanceM,
      status: s.status,
      isHidden: s.isHidden,
      coverUrl: s.coverUrl,
      candidatesCount: s.candidatesCount,
      createdTime: s.createdTime,
      isMine: s.isMine,
      myCandidateStatus: s.myCandidateStatus,
      applicationsOpen: s.applicationsOpen,
      description: m['description'] as String? ?? '',
      photoUrls: [
        for (final u in (m['photo_urls'] as List? ?? const [])) u as String,
      ],
      requiredSkill: m['required_skill'] == null
          ? null
          : CatalogModels.skill(m['required_skill']),
      jobType: m['job_type'] == null ? null : CatalogModels.jobType(m['job_type']),
      startedAt: parseApiDate(m['started_at']),
      completedAt: parseApiDate(m['completed_at']),
      canStart: m['can_start'] as bool? ?? false,
      canComplete: m['can_complete'] as bool? ?? false,
      canCancel: m['can_cancel'] as bool? ?? false,
      pendingReviews: ReviewModel.pendingList(m['pending_reviews']),
      owner: owner(m['owner']),
      cancelReason: m['cancel_reason'] as String?,
      hiddenReason: m['hidden_reason'] as String?,
      location: location is Map
          ? JobLocation(
              address: location['address'] as String?,
              latitude: (location['latitude'] as num).toDouble(),
              longitude: (location['longitude'] as num).toDouble(),
            )
          : null,
      diffusion: diffusion is Map
          ? JobDiffusion(
              circle: _int(diffusion['circle']),
              radiusKm: _int(diffusion['radius_km']),
              notifiedCount: _int(diffusion['notified_count']),
              nextAt: parseApiDate(diffusion['next_at']),
            )
          : null,
    );
  }

  static Candidate candidate(dynamic json) {
    final m = _map(json);
    return Candidate(
      id: _int(m['id']),
      jobId: _int(m['job_id']),
      status: CandidateStatus.fromApi(m['status'] as String?) ??
          CandidateStatus.pending,
      distanceM: (m['distance_m'] as num?)?.toInt(),
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
      decidedAt: parseApiDate(m['decided_at']),
    );
  }

  static CandidateCard candidateCard(dynamic json) {
    final m = _map(json);
    final c = candidate(m);
    return CandidateCard(
      id: c.id,
      jobId: c.jobId,
      status: c.status,
      distanceM: c.distanceM,
      createdTime: c.createdTime,
      decidedAt: c.decidedAt,
      user: ProfileModel.fromJson(m['user']),
    );
  }

  static MyCandidate myCandidate(Map<String, dynamic> m) {
    final c = candidate(m);
    return MyCandidate(
      id: c.id,
      jobId: c.jobId,
      status: c.status,
      distanceM: c.distanceM,
      createdTime: c.createdTime,
      decidedAt: c.decidedAt,
      job: summary(m['job']),
    );
  }

  static UploadedPhoto photo(dynamic json) {
    final m = _map(json);
    return UploadedPhoto(key: m['key'] as String? ?? '', url: m['url'] as String? ?? '');
  }

  /// Corps de `POST /jobs` et de `PATCH /jobs/{id}` : seuls les champs
  /// renseignés sont envoyés.
  static Map<String, dynamic> draftToJson(JobDraft d) => {
        if (d.title != null) 'title': d.title!.trim(),
        // `null` explicite : le bara n'a plus de type du catalogue.
        if (d.clearJobType)
          'job_type_id': null
        else if (d.jobTypeId != null)
          'job_type_id': d.jobTypeId,
        if (d.categoryId != null) 'category_id': d.categoryId,
        if (d.description != null) 'description': d.description!.trim(),
        if (d.payAmount != null) 'pay_amount': d.payAmount,
        if (d.payUnit != null) 'pay_unit': d.payUnit!.apiValue,
        if (d.durationMinutes != null) 'duration_minutes': d.durationMinutes,
        if (d.workersNeeded != null) 'workers_needed': d.workersNeeded,
        // UTC explicite (`…Z`) : aucune ambiguïté de fuseau côté serveur.
        if (d.scheduledAt != null)
          'scheduled_at': d.scheduledAt!.toUtc().toIso8601String(),
        if (d.commune != null) 'commune': d.commune!.apiValue,
        if (d.quartier != null) 'quartier': d.quartier!.trim(),
        if (d.address != null) 'address': d.address!.trim(),
        if (d.latitude != null) 'latitude': d.latitude,
        if (d.longitude != null) 'longitude': d.longitude,
        if (d.clearRequiredSkill)
          'required_skill_id': null
        else if (d.requiredSkillId != null)
          'required_skill_id': d.requiredSkillId,
        if (d.photos != null) 'photos': d.photos,
      };

  /// Paramètres de `GET /jobs`.
  static Map<String, dynamic> filterToQuery(JobFilter f) => {
        if (f.query.trim().isNotEmpty) 'q': f.query.trim(),
        if (f.categoryId != null) 'category_id': f.categoryId,
        if (f.commune != null) 'commune': f.commune!.apiValue,
        if (f.payMin != null) 'pay_min': f.payMin,
        'sort': f.sort.apiValue,
      };
}
