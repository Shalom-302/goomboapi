import 'dart:async';

import '../../core/error/exceptions.dart';
import '../../core/realtime/realtime_event.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart';
import '../../core/utils/paged.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/availability/domain/entities/availability.dart';
import '../../features/catalog/domain/entities/catalog.dart';
import '../../features/conversations/domain/entities/conversation.dart';
import '../../features/jobs/domain/entities/job.dart';
import '../../features/jobs/domain/entities/job_draft.dart';
import '../../features/notifications/domain/entities/app_notification.dart';
import '../../features/profile/domain/entities/profile.dart';
import '../../features/reports/domain/entities/report.dart';
import '../../features/reviews/domain/entities/review.dart';
import 'mock_catalog.dart';
import 'mock_records.dart';
import 'mock_seed.dart';

/// « Base de données » en mémoire partagée par toutes les *datasources*
/// simulées (`AppEnvironment.useMockData == true`).
///
/// Un seul magasin pour toute l'app : ce qu'un écran crée se retrouve dans
/// les autres. Les données sont perdues au redémarrage. Les identifiants
/// sont des ENTIERS, comme ceux du backend.
///
/// Le magasin rejoue les RÈGLES du serveur (CONTRAT §4 et §5) : premier
/// arrivé premier pris, positions floutées, cycle d'un bara, avis croisés.
/// L'APK de démonstration déroule ainsi tout le parcours hors ligne, et les
/// tests vérifient ces règles sans réseau.
class MockStore {
  MockStore._() {
    reset();
  }

  static final MockStore instance = MockStore._();

  // --- Réglages du serveur repris tels quels (CONTRAT §10) ---
  static const int availabilityMinutes = 120;
  static const int firstCircleSize = 5;
  static const int initialRadiusKm = 5;
  static const int circleDelaySeconds = 300;
  static const List<int> radiusStepsKm = [10, 20];
  static const int autocompleteHours = 24;
  static const String adminRefusal =
      'Les comptes administrateurs n\'utilisent pas cette fonction.';

  /// Utilisateur connecté en mode simulé (`null` = personne, ou application
  /// redémarrée : la session vient alors du stockage de l'appareil et
  /// l'application la recopie ici).
  AuthUser? currentUser;

  /// Délai simulé de chaque appel (zéro dans les tests).
  Duration latency = const Duration(milliseconds: 350);

  /// Active les événements simulés (réponse dans une conversation, bara
  /// proche qui arrive, goomboiste qui accepte). Désactivé dans les tests.
  bool simulate = true;

  /// Horloge (remplaçable dans les tests).
  DateTime Function() clock = DateTime.now;

  DateTime get now => clock();

  final List<MockMember> members = [];
  final List<MockJob> jobs = [];
  final List<MockCandidate> candidates = [];
  final List<MockConversation> conversations = [];
  final List<MockNotification> notifications = [];
  final List<MockReview> reviews = [];
  final List<MockReport> reports = [];

  List<JobCategory> categories = const [];
  List<JobType> jobTypes = const [];
  List<Skill> skills = const [];

  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();

  /// Événements « temps réel » du mode démonstration.
  Stream<RealtimeEvent> get events => _events.stream;

  final List<Timer> _timers = [];
  bool _incomingJobSimulated = false;
  int _replyIndex = 0;
  int _sequence = 1000;

  /// Prochain identifiant libre pour un objet créé en mode simulé.
  int nextId() => _sequence++;

  /// Attend le délai simulé d'un appel réseau.
  Future<void> wait() =>
      latency == Duration.zero ? Future<void>.value() : Future<void>.delayed(latency);

  /// Remet le magasin dans l'état du jeu de démonstration (CONTRAT §9).
  void reset() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    members.clear();
    jobs.clear();
    candidates.clear();
    conversations.clear();
    notifications.clear();
    reviews.clear();
    reports.clear();
    _incomingJobSimulated = false;
    _replyIndex = 0;
    _sequence = 1000;

    categories = [
      for (var i = 0; i < mockCategories.length; i++)
        JobCategory(id: i + 1, name: mockCategories[i].$1, slug: mockCategories[i].$2),
    ];
    skills = [
      for (var i = 0; i < mockSkills.length; i++)
        Skill(id: i + 1, name: mockSkills[i]),
    ];
    var typeId = 1;
    jobTypes = [
      for (final entry in mockJobTypes.entries)
        for (final name in entry.value)
          JobType(id: typeId++, name: name, categoryId: entry.key),
    ];
    seedDemo(this);
  }

  // ---------------------------------------------------------------------
  // Accès de base
  // ---------------------------------------------------------------------

  /// Identifiant du compte connecté ; crée sa ligne s'il vient de s'inscrire.
  int get me {
    final user = currentUser;
    if (user == null) throw const UnauthorizedException();
    final existing = memberOrNull(user.id);
    if (existing == null) {
      members.add(
        MockMember(
          id: user.id,
          phone: user.phone,
          fullName: user.fullName,
          isAdmin: user.isAdmin,
          memberSince: now,
        ),
      );
    } else if (existing.fullName.trim().isEmpty) {
      existing.fullName = user.fullName;
    }
    return user.id;
  }

  MockMember? memberOrNull(int id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  MockMember member(int id) =>
      memberOrNull(id) ??
      (throw const ServerException(message: 'Membre introuvable.', statusCode: 404));

  MockJob jobById(int id) {
    for (final j in jobs) {
      if (j.id == id) return j;
    }
    throw const ServerException(message: 'Ce bara est introuvable.', statusCode: 404);
  }

  JobCategory categoryById(int id) => categories.firstWhere(
        (c) => c.id == id,
        orElse: () => throw const ServerException(
          message: 'Cette catégorie n\'est pas disponible.',
          statusCode: 400,
        ),
      );

  Skill? skillById(int? id) {
    for (final s in skills) {
      if (s.id == id) return s;
    }
    return null;
  }

  JobType? jobTypeById(int? id) {
    for (final t in jobTypes) {
      if (t.id == id) return t;
    }
    return null;
  }

  MockCandidate? candidateOf(int jobId, int userId) {
    for (final c in candidates) {
      if (c.jobId == jobId && c.userId == userId) return c;
    }
    return null;
  }

  List<MockCandidate> acceptedOf(int jobId) => [
        for (final c in candidates)
          if (c.jobId == jobId && c.status == CandidateStatus.accepted) c,
      ];

  int acceptedCount(int jobId) => acceptedOf(jobId).length;

  int placesLeft(MockJob job) {
    final left = job.workersNeeded - acceptedCount(job.id);
    return left < 0 ? 0 : left;
  }

  /// « Candidatures ouvertes » (CONTRAT §3).
  bool applicationsOpen(MockJob job) =>
      (job.status == JobStatus.broadcasting || job.status == JobStatus.open) &&
      job.scheduledAt.isAfter(now) &&
      !job.isHidden;

  /// Le lieu exact n'est dû qu'au donneur et aux goomboistes pris.
  bool seesExactLocation(MockJob job, int viewer) =>
      job.ownerId == viewer ||
      candidateOf(job.id, viewer)?.status == CandidateStatus.accepted;

  String _firstName(int userId) => member(userId).fullName.trim().split(' ').first;

  // ---------------------------------------------------------------------
  // Temps qui passe : diffusion, expirations (tâches périodiques du serveur)
  // ---------------------------------------------------------------------

  /// Rejoue les tâches périodiques du serveur avant chaque lecture.
  void tick() {
    final current = now;
    for (final m in members) {
      if (m.position != null &&
          m.availableUntil != null &&
          !m.availableUntil!.isAfter(current)) {
        // Règle d'or 2 : la position disparaît avec la disponibilité.
        m.position = null;
        m.availableSince = null;
        m.availableUntil = null;
        notify(
          m.id,
          NotificationKind.availabilityExpired,
          'Disponibilité terminée',
          'Vous ne recevez plus les bara proches. Réactivez « Je suis '
              'disponible » quand vous voulez.',
        );
      }
    }
    for (final job in jobs) {
      if (job.status == JobStatus.broadcasting &&
          !job.isHidden &&
          job.nextDiffusionAt != null &&
          !job.nextDiffusionAt!.isAfter(current) &&
          job.scheduledAt.isAfter(current)) {
        runNextCircle(job);
      }
      // Date passée : un bara que personne n'a pris expire tout de suite ;
      // s'il est pris, il reste démarrable (même en retard) jusqu'au délai.
      final pending =
          job.status == JobStatus.broadcasting || job.status == JobStatus.open;
      if (pending &&
          !job.scheduledAt.isAfter(current) &&
          acceptedCount(job.id) == 0) {
        job.status = JobStatus.expired;
        job.nextDiffusionAt = null;
        notify(
          job.ownerId,
          NotificationKind.jobExpired,
          'Bara expiré',
          '« ${job.title} » a expiré : sa date est passée sans que toutes '
              'les places soient pourvues.',
          jobId: job.id,
        );
      }
      final limit = job.endsAt.add(const Duration(hours: autocompleteHours));
      if (job.status == JobStatus.inProgress && !limit.isAfter(current)) {
        _complete(job);
      } else if ((job.status == JobStatus.assigned ||
              job.status == JobStatus.broadcasting ||
              job.status == JobStatus.open) &&
          !limit.isAfter(current)) {
        job.status = JobStatus.expired;
        job.nextDiffusionAt = null;
      }
    }
  }

  bool _overlaps(MockJob a, MockJob b) =>
      a.scheduledAt.isBefore(b.endsAt) && b.scheduledAt.isBefore(a.endsAt);

  /// Vrai si [userId] est déjà pris sur un bara dont le créneau coupe [job].
  bool hasOverlap(int userId, MockJob job) {
    for (final c in candidates) {
      if (c.userId != userId ||
          c.jobId == job.id ||
          c.status != CandidateStatus.accepted) {
        continue;
      }
      final other = jobById(c.jobId);
      const blocking = {
        JobStatus.broadcasting,
        JobStatus.open,
        JobStatus.assigned,
        JobStatus.inProgress,
      };
      if (blocking.contains(other.status) && _overlaps(other, job)) return true;
    }
    return false;
  }

  /// Goomboistes admissibles pour [job] dans [radiusKm], du plus proche au
  /// plus éloigné (CONTRAT §4, moteur de diffusion).
  List<(MockMember, int)> eligibleFor(MockJob job, int radiusKm) {
    final current = now;
    final found = <(MockMember, int)>[];
    for (final m in members) {
      if (!m.isAvailableAt(current)) continue;
      if (m.id == job.ownerId) continue;
      if (job.broadcastTo.contains(m.id)) continue;
      if (candidateOf(job.id, m.id) != null) continue;
      if (job.requiredSkillId != null && !m.skillIds.contains(job.requiredSkillId)) {
        continue;
      }
      if (hasOverlap(m.id, job)) continue;
      final distance = Geo.haversineM(m.position!, job.point).round();
      if (distance > radiusKm * 1000) continue;
      found.add((m, distance));
    }
    found.sort((a, b) => a.$2.compareTo(b.$2));
    return found;
  }

  int get totalCircles => 2 + radiusStepsKm.length;

  /// Distance annoncée dans la notification « Nouveau bara » : elle part du
  /// point flouté du bara, comme la fiche (CONTRAT 5 ter).
  int announcedDistance(MockJob job, GeoPoint from) => Geo.roundDistance(
        Geo.haversineM(from, Geo.gridCenter(job.point, Geo.jobCell)),
      );

  void _broadcast(MockJob job, List<(MockMember, int)> targets) {
    for (final (m, _) in targets) {
      job.broadcastTo.add(m.id);
      notify(
        m.id,
        NotificationKind.jobNearby,
        'Nouveau bara près de vous',
        'Nouveau bara ${Formatters.distance(announcedDistance(job, m.position!))} : '
            '${job.title} — ${Formatters.fcfa(job.payAmount)}',
        jobId: job.id,
      );
    }
  }

  /// Une place vient de se libérer (désistement ou mise à l'écart) : le bara
  /// est reproposé tout de suite, sur son rayon courant, aux admissibles qui
  /// ne l'ont pas encore reçu. Cercle, statut et échéance ne changent pas.
  int rebroadcast(MockJob job) {
    final openNow = (job.status == JobStatus.broadcasting ||
            job.status == JobStatus.open) &&
        job.scheduledAt.isAfter(now) &&
        !job.isHidden;
    if (!openNow || job.diffusionCircle < 1) return 0;
    final targets = eligibleFor(job, job.diffusionRadiusKm);
    _broadcast(job, targets);
    return targets.length;
  }

  /// Avance la diffusion d'un cercle.
  void runNextCircle(MockJob job) {
    if (job.status != JobStatus.broadcasting) return;
    final circle = job.diffusionCircle + 1;
    final radius = circle <= 2 ? initialRadiusKm : radiusStepsKm[circle - 3];
    var selected = eligibleFor(job, radius);
    if (circle == 1) selected = selected.take(firstCircleSize).toList();
    _broadcast(job, selected);
    job.diffusionCircle = circle;
    job.diffusionRadiusKm = radius;
    if (circle >= totalCircles) {
      job.status = JobStatus.open;
      job.nextDiffusionAt = null;
    } else {
      job.nextDiffusionAt = now.add(const Duration(seconds: circleDelaySeconds));
    }
  }

  // ---------------------------------------------------------------------
  // Notifications et événements
  // ---------------------------------------------------------------------

  int unreadNotifications(int userId) =>
      notifications.where((n) => n.userId == userId && !n.isRead).length;

  AppNotification notificationView(MockNotification n) => AppNotification(
        id: n.id,
        kind: n.kind,
        title: n.title,
        body: n.body,
        jobId: n.jobId,
        conversationId: n.conversationId,
        isRead: n.isRead,
        createdTime: n.createdTime,
      );

  /// Seul point d'entrée des notifications, comme `notification_service`.
  /// Pousse `notification_new` si le destinataire est le compte connecté.
  MockNotification notify(
    int userId,
    NotificationKind kind,
    String title,
    String body, {
    int? jobId,
    int? conversationId,
    DateTime? at,
    bool isRead = false,
    bool silent = false,
  }) {
    final n = MockNotification(
      id: nextId(),
      userId: userId,
      kind: kind,
      title: title,
      body: body,
      jobId: jobId,
      conversationId: conversationId,
      isRead: isRead,
      createdTime: at ?? now,
    );
    notifications.add(n);
    if (!silent && currentUser?.id == userId) {
      _emit(
        RealtimeEvent(RealtimeEvent.notificationNew, {
          'notification': {
            'id': n.id,
            'kind': n.kind.apiValue,
            'title': n.title,
            'body': n.body,
            'job_id': n.jobId,
            'conversation_id': n.conversationId,
            'is_read': n.isRead,
            'created_time': n.createdTime.toUtc().toIso8601String(),
          },
          'unread_count': unreadNotifications(userId),
        }),
      );
    }
    return n;
  }

  void _emit(RealtimeEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  void _later(Duration delay, void Function() action) {
    if (!simulate) return;
    late final Timer timer;
    timer = Timer(delay, () {
      _timers.remove(timer);
      try {
        action();
      } catch (_) {
        // Une simulation qui n'a plus lieu d'être (bara annulé…) est ignorée.
      }
    });
    _timers.add(timer);
  }

  // ---------------------------------------------------------------------
  // Profils et réputation
  // ---------------------------------------------------------------------

  /// (note moyenne à une décimale ou null, nombre d'avis).
  (double?, int) ratingOf(int userId) {
    final received = [for (final r in reviews) if (r.targetId == userId) r.rating];
    if (received.isEmpty) return (null, 0);
    final avg = received.reduce((a, b) => a + b) / received.length;
    return ((avg * 10).round() / 10, received.length);
  }

  int jobsDoneOf(int userId) => candidates
      .where(
        (c) =>
            c.userId == userId &&
            c.status == CandidateStatus.accepted &&
            jobById(c.jobId).status == JobStatus.completed,
      )
      .length;

  Profile profileOf(int userId, {bool mine = false}) {
    final m = member(userId);
    final (avg, count) = ratingOf(userId);
    return Profile(
      id: m.id,
      fullName: m.fullName,
      phone: mine ? m.phone : null,
      photoUrl: m.photoUrl,
      commune: m.commune,
      quartier: m.quartier,
      bio: m.bio,
      skills: [
        for (final s in skills)
          if (m.skillIds.contains(s.id)) s,
      ],
      memberSince: m.memberSince,
      jobsPublished: jobs.where((j) => j.ownerId == userId).length,
      candidaturesAccepted: candidates
          .where((c) => c.userId == userId && c.status == CandidateStatus.accepted)
          .length,
      ratingAvg: avg,
      ratingCount: count,
      jobsDone: jobsDoneOf(userId),
      isAvailable: !mine && m.isAvailableAt(now),
    );
  }

  Profile publicProfile(int userId) {
    final m = memberOrNull(userId);
    if (m == null || !m.isActive) {
      throw const ServerException(message: 'Ce profil est introuvable.', statusCode: 404);
    }
    return profileOf(userId);
  }

  Profile updateProfile(int uid, ProfileUpdate update) {
    final m = member(uid);
    final ids = update.skillIds.toSet().toList();
    if (ids.length > ProfileUpdate.maxSkills) {
      throw const ServerException(
        message: 'Choisissez 8 compétences au plus.',
        statusCode: 422,
      );
    }
    if (ids.any((id) => skillById(id) == null)) {
      throw const ServerException(
        message: 'Une des compétences choisies n\'existe plus.',
        statusCode: 400,
      );
    }
    String? blank(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    m.fullName = update.fullName.trim();
    m.commune = update.commune;
    m.quartier = blank(update.quartier);
    m.bio = blank(update.bio);
    m.skillIds = ids;
    if (currentUser?.id == uid) {
      currentUser = currentUser!.copyWith(fullName: m.fullName);
    }
    return profileOf(uid, mine: true);
  }

  // ---------------------------------------------------------------------
  // Disponibilité
  // ---------------------------------------------------------------------

  Availability availabilityOf(int uid) {
    tick();
    final m = member(uid);
    final current = now;
    if (!m.isAvailableAt(current)) {
      return const Availability.off(
        durationMinutes: availabilityMinutes,
        radiusKm: initialRadiusKm,
      );
    }
    return Availability(
      isActive: true,
      startedAt: m.availableSince,
      expiresAt: m.availableUntil,
      remainingSeconds: m.availableUntil!.difference(current).inSeconds,
      durationMinutes: availabilityMinutes,
      radiusKm: initialRadiusKm,
      readAt: current,
    );
  }

  /// Crée ou renouvelle la disponibilité (même session, nouvelle position,
  /// échéance repoussée à maintenant + 2 h).
  Availability activateAvailability(int uid, GeoPoint position) {
    final m = member(uid);
    if (m.isAdmin) {
      throw const ServerException(message: adminRefusal, statusCode: 403);
    }
    final current = now;
    if (!m.isAvailableAt(current)) m.availableSince = current;
    m.position = position;
    m.availableUntil = current.add(const Duration(minutes: availabilityMinutes));
    if (uid == currentUser?.id && !_incomingJobSimulated) {
      _incomingJobSimulated = true;
      _later(const Duration(seconds: 6), () => simulateIncomingJob(uid));
    }
    return availabilityOf(uid);
  }

  Availability deactivateAvailability(int uid) {
    final m = member(uid);
    m.position = null;
    m.availableSince = null;
    m.availableUntil = null;
    return availabilityOf(uid);
  }

  /// Goomboistes disponibles autour de [from], par mailles de 0,01° : un
  /// compte par maille, aucun identifiant, l'appelant n'est pas compté.
  AvailabilityZones availabilityZones(int uid, GeoPoint from, int radiusKm) {
    tick();
    final current = now;
    final cells = <GeoPoint, int>{};
    for (final m in members) {
      if (m.id == uid || !m.isAvailableAt(current)) continue;
      if (Geo.haversineM(from, m.position!) > radiusKm * 1000) continue;
      final cell = Geo.gridCenter(m.position!, Geo.zoneCell);
      cells[cell] = (cells[cell] ?? 0) + 1;
    }
    return AvailabilityZones(
      count: cells.values.fold(0, (a, b) => a + b),
      zones: [
        for (final e in cells.entries)
          AvailabilityZone(
            latitude: e.key.latitude,
            longitude: e.key.longitude,
            count: e.value,
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Bara : vues
  // ---------------------------------------------------------------------

  int? _distance(MockJob job, int viewer, GeoPoint? from) {
    if (from == null) return null;
    // Qui n'a pas droit au lieu exact voit une distance calculée depuis le
    // point flouté : plusieurs lectures ne permettent pas de le retrouver.
    final target = seesExactLocation(job, viewer)
        ? job.point
        : Geo.gridCenter(job.point, Geo.jobCell);
    return Geo.roundDistance(Geo.haversineM(from, target));
  }

  JobSummary summaryOf(MockJob job, int viewer, {GeoPoint? from}) =>
      detailOf(job, viewer, from: from);

  /// Avis que [uid] doit encore donner. Sans [jobId] (`/reviews/pending`),
  /// seuls les bara finis depuis moins de 30 jours comptent.
  List<PendingReview> pendingReviews(int uid, {int? jobId}) {
    final current = now;
    final result = <PendingReview>[];
    for (final job in jobs) {
      if (jobId != null && job.id != jobId) continue;
      final finished = job.status == JobStatus.completed ||
          (job.status == JobStatus.cancelled && job.startedAt != null);
      if (!finished) continue;
      final end = job.completedAt ?? job.endsAt;
      if (jobId == null && current.difference(end).inDays >= 30) continue;
      bool done(int target) => reviews.any(
            (r) => r.jobId == job.id && r.authorId == uid && r.targetId == target,
          );
      ReviewParty party(int id) {
        final m = member(id);
        return ReviewParty(id: m.id, fullName: m.fullName, photoUrl: m.photoUrl);
      }

      if (job.ownerId == uid) {
        for (final c in acceptedOf(job.id)) {
          if (!done(c.userId)) {
            result.add(
              PendingReview(
                jobId: job.id,
                jobTitle: job.title,
                completedAt: job.completedAt,
                target: party(c.userId),
                targetIsOwner: false,
              ),
            );
          }
        }
      } else if (candidateOf(job.id, uid)?.status == CandidateStatus.accepted &&
          !done(job.ownerId)) {
        result.add(
          PendingReview(
            jobId: job.id,
            jobTitle: job.title,
            completedAt: job.completedAt,
            target: party(job.ownerId),
            targetIsOwner: true,
          ),
        );
      }
    }
    return result;
  }

  JobDetail detailOf(MockJob job, int viewer, {GeoPoint? from}) {
    final owner = member(job.ownerId);
    final isMine = job.ownerId == viewer;
    final approx = Geo.gridCenter(job.point, Geo.jobCell);
    final accepted = acceptedCount(job.id);
    final exact = seesExactLocation(job, viewer);
    final (ownerAvg, ownerCount) = ratingOf(owner.id);
    return JobDetail(
      id: job.id,
      title: job.title,
      category: categoryById(job.categoryId),
      payAmount: job.payAmount,
      payUnit: job.payUnit,
      durationMinutes: job.durationMinutes,
      workersNeeded: job.workersNeeded,
      placesLeft: placesLeft(job),
      scheduledAt: job.scheduledAt,
      commune: job.commune,
      communeValue: job.commune.apiValue,
      quartier: job.quartier,
      approxLatitude: approx.latitude,
      approxLongitude: approx.longitude,
      distanceM: _distance(job, viewer, from),
      status: job.status,
      isHidden: job.isHidden,
      coverUrl: job.photos.isEmpty ? null : job.photos.first,
      candidatesCount: accepted,
      createdTime: job.createdTime,
      isMine: isMine,
      myCandidateStatus: candidateOf(job.id, viewer)?.status,
      applicationsOpen: applicationsOpen(job),
      description: job.description,
      photoUrls: List.of(job.photos),
      requiredSkill: skillById(job.requiredSkillId),
      jobType: jobTypeById(job.jobTypeId),
      startedAt: job.startedAt,
      completedAt: job.completedAt,
      canStart: isMine && _startable.contains(job.status) && accepted >= 1,
      canComplete: isMine && job.status == JobStatus.inProgress,
      canCancel: isMine &&
          const {
            JobStatus.broadcasting,
            JobStatus.open,
            JobStatus.assigned,
            JobStatus.inProgress,
          }.contains(job.status),
      pendingReviews: pendingReviews(viewer, jobId: job.id),
      owner: OwnerCard(
        id: owner.id,
        fullName: owner.fullName,
        photoUrl: owner.photoUrl,
        commune: owner.commune,
        memberSince: owner.memberSince,
        jobsPublished: jobs.where((j) => j.ownerId == owner.id).length,
        ratingAvg: ownerAvg,
        ratingCount: ownerCount,
      ),
      cancelReason: job.cancelReason,
      hiddenReason: isMine ? job.hiddenReason : null,
      location: exact
          ? JobLocation(
              address: job.address,
              latitude: job.point.latitude,
              longitude: job.point.longitude,
            )
          : null,
      diffusion: isMine
          ? JobDiffusion(
              circle: job.diffusionCircle,
              radiusKm: job.diffusionRadiusKm,
              notifiedCount: job.broadcastTo.length,
              nextAt: job.nextDiffusionAt,
            )
          : null,
    );
  }

  Candidate candidateView(MockCandidate c) => Candidate(
        id: c.id,
        jobId: c.jobId,
        status: c.status,
        distanceM:
            c.distanceM == null ? null : Geo.roundDistance(c.distanceM!),
        createdTime: c.createdTime,
        decidedAt: c.decidedAt,
      );

  CandidateCard candidateCard(MockCandidate c) => CandidateCard(
        id: c.id,
        jobId: c.jobId,
        status: c.status,
        distanceM:
            c.distanceM == null ? null : Geo.roundDistance(c.distanceM!),
        createdTime: c.createdTime,
        decidedAt: c.decidedAt,
        user: profileOf(c.userId),
      );

  // ---------------------------------------------------------------------
  // Bara : lectures
  // ---------------------------------------------------------------------

  List<JobSummary> nearbyJobs(
    int uid,
    GeoPoint from, {
    int radiusKm = 5,
    int? categoryId,
  }) {
    tick();
    final result = <JobSummary>[];
    for (final job in jobs) {
      if (!applicationsOpen(job)) continue;
      if (categoryId != null && job.categoryId != categoryId) continue;
      final summary = summaryOf(job, uid, from: from);
      if ((summary.distanceM ?? 0) > radiusKm * 1000) continue;
      result.add(summary);
    }
    result.sort((a, b) => (a.distanceM ?? 0).compareTo(b.distanceM ?? 0));
    return result.take(100).toList();
  }

  Paged<JobSummary> searchJobs(
    int uid,
    JobFilter filter, {
    GeoPoint? from,
    int page = 1,
    int size = 20,
  }) {
    tick();
    final q = foldText(filter.query);
    final found = <MockJob>[
      for (final job in jobs)
        if (applicationsOpen(job) &&
            (filter.categoryId == null || job.categoryId == filter.categoryId) &&
            (filter.commune == null || job.commune == filter.commune) &&
            (filter.payMin == null || job.payAmount >= filter.payMin!) &&
            (q.isEmpty ||
                foldText(job.title).contains(q) ||
                foldText(job.description).contains(q)))
          job,
    ];
    switch (filter.sort) {
      case JobSort.recent:
        found.sort((a, b) => b.createdTime.compareTo(a.createdTime));
      case JobSort.soonest:
        found.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      case JobSort.payDesc:
        found.sort((a, b) => b.payAmount.compareTo(a.payAmount));
    }
    final paged = Paged.slice(found, page, size);
    return Paged<JobSummary>(
      items: [for (final j in paged.items) summaryOf(j, uid, from: from)],
      total: paged.total,
      page: page,
      size: size,
    );
  }

  Paged<JobSummary> myJobs(int uid, {JobStatus? status, int page = 1, int size = 20}) {
    tick();
    final found = [
      for (final j in jobs)
        if (j.ownerId == uid && (status == null || j.status == status)) j,
    ]..sort((a, b) => b.createdTime.compareTo(a.createdTime));
    final paged = Paged.slice(found, page, size);
    return Paged<JobSummary>(
      items: [for (final j in paged.items) summaryOf(j, uid)],
      total: paged.total,
      page: page,
      size: size,
    );
  }

  JobDetail getJob(int uid, int id, {GeoPoint? from}) {
    tick();
    final job = jobById(id);
    if (job.isHidden && job.ownerId != uid && candidateOf(id, uid) == null) {
      throw const ServerException(message: 'Ce bara est introuvable.', statusCode: 404);
    }
    return detailOf(job, uid, from: from);
  }

  Paged<MyCandidate> myCandidates(
    int uid, {
    CandidateStatus? status,
    int page = 1,
    int size = 20,
  }) {
    tick();
    final found = [
      for (final c in candidates)
        if (c.userId == uid && (status == null || c.status == status)) c,
    ]..sort((a, b) => b.createdTime.compareTo(a.createdTime));
    final paged = Paged.slice(found, page, size);
    return Paged<MyCandidate>(
      items: [
        for (final c in paged.items)
          MyCandidate(
            id: c.id,
            jobId: c.jobId,
            status: c.status,
            distanceM:
            c.distanceM == null ? null : Geo.roundDistance(c.distanceM!),
            createdTime: c.createdTime,
            decidedAt: c.decidedAt,
            job: summaryOf(jobById(c.jobId), uid),
          ),
      ],
      total: paged.total,
      page: page,
      size: size,
    );
  }

  /// L'équipe d'un bara : donneur seulement ; pris d'abord, puis écartés ;
  /// les désistés sont exclus.
  List<CandidateCard> jobCandidates(int uid, int jobId) {
    final job = jobById(jobId);
    _ownerOnly(job, uid, 'Seul le donneur voit l\'équipe de ce bara.');
    int rank(MockCandidate c) => c.status == CandidateStatus.accepted ? 0 : 1;
    final team = [
      for (final c in candidates)
        if (c.jobId == jobId && c.status != CandidateStatus.withdrawn) c,
    ]..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.createdTime.compareTo(b.createdTime);
      });
    return [for (final c in team) candidateCard(c)];
  }

  // ---------------------------------------------------------------------
  // Bara : écritures
  // ---------------------------------------------------------------------

  /// Démarrable dès qu'une personne a pris le bara, même en diffusion.
  static const Set<JobStatus> _startable = {
    JobStatus.broadcasting,
    JobStatus.open,
    JobStatus.assigned,
  };

  /// Le type choisi doit appartenir à la catégorie du bara.
  int? _checkedType(int? typeId, int categoryId) {
    if (typeId == null) return null;
    final type = jobTypeById(typeId);
    if (type == null || type.categoryId != categoryId) {
      throw const ServerException(
        message: 'Ce type de bara n\'appartient pas à la catégorie choisie.',
        statusCode: 400,
      );
    }
    return type.id;
  }

  void _ownerOnly(MockJob job, int uid, String message) {
    if (job.ownerId != uid) {
      throw ServerException(message: message, statusCode: 403);
    }
  }

  void _notifyAccepted(
    MockJob job,
    NotificationKind kind,
    String title,
    String body,
  ) {
    for (final c in acceptedOf(job.id)) {
      notify(c.userId, kind, title, body, jobId: job.id);
    }
  }

  JobDetail createJob(int uid, JobDraft draft) {
    final owner = member(uid);
    if (owner.isAdmin) {
      throw const ServerException(message: adminRefusal, statusCode: 403);
    }
    final error = draft.validate(creating: true, now: now);
    if (error != null) throw ServerException(message: error, statusCode: 422);
    categoryById(draft.categoryId!);
    final job = MockJob(
      id: nextId(),
      ownerId: uid,
      categoryId: draft.categoryId!,
      jobTypeId: _checkedType(draft.jobTypeId, draft.categoryId!),
      requiredSkillId: skillById(draft.requiredSkillId)?.id,
      title: draft.title!.trim(),
      description: draft.description!.trim(),
      payAmount: draft.payAmount!,
      payUnit: draft.payUnit!,
      durationMinutes: draft.durationMinutes!,
      workersNeeded: draft.workersNeeded!,
      scheduledAt: draft.scheduledAt!,
      commune: draft.commune!,
      quartier: draft.quartier!.trim(),
      address: (draft.address?.trim().isEmpty ?? true) ? null : draft.address!.trim(),
      point: GeoPoint(draft.latitude!, draft.longitude!),
      photos: List.of(draft.photos ?? const []),
      createdTime: now,
    );
    jobs.add(job);
    runNextCircle(job);
    if (uid == currentUser?.id) {
      _later(const Duration(seconds: 7), () => simulateAcceptance(job.id));
    }
    return detailOf(job, uid);
  }

  JobDetail updateJob(int uid, int id, JobDraft d) {
    final job = jobById(id);
    _ownerOnly(job, uid, 'Seul le donneur peut modifier ce bara.');
    if (job.status != JobStatus.broadcasting && job.status != JobStatus.open) {
      throw const ServerException(
        message: 'Ce bara ne peut plus être modifié.',
        statusCode: 400,
      );
    }
    final error = d.validate(creating: false, now: now);
    if (error != null) throw ServerException(message: error, statusCode: 422);
    final accepted = acceptedCount(id);
    if (accepted > 0) {
      final locked = (d.payAmount != null && d.payAmount != job.payAmount) ||
          (d.payUnit != null && d.payUnit != job.payUnit) ||
          (d.scheduledAt != null && !d.scheduledAt!.isAtSameMomentAs(job.scheduledAt)) ||
          (d.durationMinutes != null && d.durationMinutes != job.durationMinutes) ||
          (d.latitude != null && d.latitude != job.point.latitude) ||
          (d.longitude != null && d.longitude != job.point.longitude);
      if (locked) {
        throw const ServerException(
          message: 'Des personnes ont déjà pris ce bara : annulez et republiez '
              'pour changer ces informations.',
          statusCode: 400,
        );
      }
    }
    if (d.workersNeeded != null && d.workersNeeded! < accepted) {
      throw const ServerException(
        message: 'Le nombre de personnes ne peut pas descendre sous les '
            'places déjà prises.',
        statusCode: 400,
      );
    }
    final categoryId =
        d.categoryId == null ? job.categoryId : categoryById(d.categoryId!).id;
    // « Autre : écrire mon bara » retire le type ; un type devenu étranger
    // à la nouvelle catégorie est refusé par [_checkedType].
    final typeId = d.clearJobType
        ? null
        : _checkedType(d.jobTypeId ?? job.jobTypeId, categoryId);
    job.categoryId = categoryId;
    job.jobTypeId = typeId;
    if (d.title != null) job.title = d.title!.trim();
    if (d.description != null) job.description = d.description!.trim();
    if (d.payAmount != null) job.payAmount = d.payAmount!;
    if (d.payUnit != null) job.payUnit = d.payUnit!;
    if (d.durationMinutes != null) job.durationMinutes = d.durationMinutes!;
    if (d.workersNeeded != null) job.workersNeeded = d.workersNeeded!;
    if (d.scheduledAt != null) job.scheduledAt = d.scheduledAt!;
    if (d.commune != null) job.commune = d.commune!;
    if (d.quartier != null) job.quartier = d.quartier!.trim();
    if (d.address != null) {
      job.address = d.address!.trim().isEmpty ? null : d.address!.trim();
    }
    if (d.latitude != null && d.longitude != null) {
      job.point = GeoPoint(d.latitude!, d.longitude!);
    }
    if (d.clearRequiredSkill) {
      job.requiredSkillId = null;
    } else if (d.requiredSkillId != null) {
      job.requiredSkillId = skillById(d.requiredSkillId)?.id;
    }
    if (d.photos != null) job.photos = List.of(d.photos!);
    // Ramener le nombre de places à celles déjà prises rend le bara complet.
    if (accepted > 0 && job.workersNeeded == accepted) {
      job.status = JobStatus.assigned;
      job.nextDiffusionAt = null;
    }
    _notifyAccepted(
      job,
      NotificationKind.jobUpdated,
      'Bara modifié',
      'Le donneur a modifié « ${job.title} ». Relisez la fiche.',
    );
    return detailOf(job, uid);
  }

  JobDetail cancelJob(int uid, int id, String reason) {
    final job = jobById(id);
    _ownerOnly(job, uid, 'Seul le donneur peut annuler ce bara.');
    if (job.status == JobStatus.cancelled) return detailOf(job, uid);
    const cancellable = {
      JobStatus.broadcasting,
      JobStatus.open,
      JobStatus.assigned,
      JobStatus.inProgress,
    };
    if (!cancellable.contains(job.status)) {
      throw const ServerException(
        message: 'Ce bara ne peut plus être annulé.',
        statusCode: 400,
      );
    }
    job.status = JobStatus.cancelled;
    job.cancelReason = reason.trim();
    job.nextDiffusionAt = null;
    _notifyAccepted(
      job,
      NotificationKind.jobCancelled,
      'Bara annulé',
      '« ${job.title} » a été annulé par le donneur. Motif : ${job.cancelReason}',
    );
    return detailOf(job, uid);
  }

  /// « Démarrer le bara » : les places restantes sont fermées.
  JobDetail startJob(int uid, int id) {
    final job = jobById(id);
    _ownerOnly(job, uid, 'Seul le donneur peut démarrer ce bara.');
    if (job.status == JobStatus.inProgress) return detailOf(job, uid);
    if (!_startable.contains(job.status)) {
      throw const ServerException(
        message: 'Ce bara ne peut pas être démarré.',
        statusCode: 400,
      );
    }
    if (acceptedCount(id) < 1) {
      throw const ServerException(
        message: 'Personne n\'a encore pris ce bara.',
        statusCode: 400,
      );
    }
    job.status = JobStatus.inProgress;
    job.startedAt = now;
    job.nextDiffusionAt = null;
    _notifyAccepted(
      job,
      NotificationKind.jobStarted,
      'Le bara commence',
      '« ${job.title} » a démarré. Bon travail !',
    );
    return detailOf(job, uid);
  }

  void _complete(MockJob job) {
    job.status = JobStatus.completed;
    job.completedAt = now;
    const title = 'Bara terminé : donnez votre avis';
    notify(
      job.ownerId,
      NotificationKind.jobCompleted,
      title,
      '« ${job.title} » est terminé. Dites comment cela s\'est passé.',
      jobId: job.id,
    );
    _notifyAccepted(
      job,
      NotificationKind.jobCompleted,
      title,
      '« ${job.title} » est terminé. Notez le goombosend.',
    );
  }

  /// « Terminer ».
  JobDetail completeJob(int uid, int id) {
    final job = jobById(id);
    _ownerOnly(job, uid, 'Seul le donneur peut terminer ce bara.');
    if (job.status == JobStatus.completed) return detailOf(job, uid);
    if (job.status != JobStatus.inProgress) {
      throw const ServerException(
        message: 'Ce bara n\'est pas en cours.',
        statusCode: 400,
      );
    }
    _complete(job);
    return detailOf(job, uid);
  }

  /// « J'accepte ce bara » : pris immédiatement s'il reste une place.
  Candidate applyToJob(int uid, int id, {GeoPoint? from}) {
    tick();
    final user = member(uid);
    final job = jobById(id);
    if (user.isAdmin) {
      throw const ServerException(message: adminRefusal, statusCode: 403);
    }
    if (job.ownerId == uid) {
      throw const ServerException(
        message: 'Vous ne pouvez pas accepter votre propre bara.',
        statusCode: 400,
      );
    }
    final existing = candidateOf(id, uid);
    if (existing?.status == CandidateStatus.accepted) return candidateView(existing!);
    if (existing?.status == CandidateStatus.rejected) {
      throw const ServerException(
        message: 'Le donneur ne vous a pas retenu pour ce bara.',
        statusCode: 400,
      );
    }
    if (job.status == JobStatus.assigned ||
        (applicationsOpen(job) && placesLeft(job) <= 0)) {
      throw const ServerException(
        message: 'Trop tard, ce bara vient d\'être pris.',
        statusCode: 400,
      );
    }
    if (!applicationsOpen(job)) {
      throw const ServerException(
        message: 'Ce bara n\'accepte plus de monde.',
        statusCode: 400,
      );
    }
    if (hasOverlap(uid, job)) {
      throw const ServerException(
        message: 'Vous avez déjà un bara sur ce créneau.',
        statusCode: 400,
      );
    }
    final origin = user.isAvailableAt(now) ? user.position : from;
    final distance =
        origin == null ? null : Geo.haversineM(origin, job.point).round();
    final MockCandidate row;
    if (existing != null) {
      existing
        ..status = CandidateStatus.accepted
        ..distanceM = distance
        ..decidedAt = now;
      row = existing;
    } else {
      row = MockCandidate(
        id: nextId(),
        jobId: id,
        userId: uid,
        status: CandidateStatus.accepted,
        distanceM: distance,
        createdTime: now,
        decidedAt: now,
      );
      candidates.add(row);
    }
    notify(
      job.ownerId,
      NotificationKind.candidateReceived,
      'Un goomboiste a accepté votre bara',
      '${user.fullName} a accepté « ${job.title} ». Vous pouvez lui écrire.',
      jobId: id,
    );
    notify(
      uid,
      NotificationKind.candidateAccepted,
      'Ce bara est pour vous',
      '« ${job.title} » est pour vous. L\'adresse exacte est sur la fiche et '
          'vous pouvez écrire au donneur.',
      jobId: id,
    );
    if (placesLeft(job) == 0) {
      job.status = JobStatus.assigned;
      job.nextDiffusionAt = null;
      notify(
        job.ownerId,
        NotificationKind.jobFull,
        'Votre bara est complet',
        'Toutes les places de « ${job.title} » sont prises.',
        jobId: id,
      );
    }
    return candidateView(row);
  }

  void _reopenIfAssigned(MockJob job) {
    if (job.status == JobStatus.assigned && job.scheduledAt.isAfter(now)) {
      job.status = JobStatus.open;
    }
  }

  /// « Me désister » : refusé une fois le bara démarré.
  Candidate withdrawFromJob(int uid, int id) {
    final job = jobById(id);
    final row = candidateOf(id, uid);
    if (row == null) {
      throw const ServerException(
        message: 'Vous n\'avez pas pris ce bara.',
        statusCode: 400,
      );
    }
    if (row.status == CandidateStatus.withdrawn) return candidateView(row);
    if (row.status != CandidateStatus.accepted) {
      throw const ServerException(
        message: 'Vous n\'êtes plus sur ce bara.',
        statusCode: 400,
      );
    }
    if (job.status == JobStatus.inProgress || job.status.isOver) {
      throw const ServerException(
        message: 'Le bara a commencé : contactez le goombosend ou faites un '
            'signalement.',
        statusCode: 400,
      );
    }
    row
      ..status = CandidateStatus.withdrawn
      ..decidedAt = now;
    _reopenIfAssigned(job);
    rebroadcast(job);
    notify(
      job.ownerId,
      NotificationKind.candidateWithdrawn,
      'Un goomboiste s\'est désisté',
      '${member(uid).fullName} s\'est désisté de « ${job.title} ». La place '
          'est de nouveau à prendre.',
      jobId: id,
    );
    return candidateView(row);
  }

  /// « Écarter » : la place est rouverte.
  CandidateCard releaseCandidate(int uid, int jobId, int candidateId) {
    final job = jobById(jobId);
    _ownerOnly(job, uid, 'Seul le donneur peut écarter un goomboiste.');
    final row = candidates.firstWhere(
      (c) => c.id == candidateId && c.jobId == jobId,
      orElse: () => throw const ServerException(
        message: 'Cette personne n\'est pas sur ce bara.',
        statusCode: 404,
      ),
    );
    if (row.status == CandidateStatus.rejected) return candidateCard(row);
    if (job.status == JobStatus.inProgress || job.status == JobStatus.completed) {
      throw const ServerException(
        message: 'Le bara a commencé : l\'équipe ne change plus. Donnez votre '
            'avis ou faites un signalement.',
        statusCode: 400,
      );
    }
    if (row.status != CandidateStatus.accepted) {
      throw const ServerException(
        message: 'Cette personne n\'est plus sur ce bara.',
        statusCode: 400,
      );
    }
    row
      ..status = CandidateStatus.rejected
      ..decidedAt = now;
    _reopenIfAssigned(job);
    rebroadcast(job);
    notify(
      row.userId,
      NotificationKind.candidateRejected,
      'Le donneur vous a écarté',
      'Le donneur de « ${job.title} » ne vous a pas retenu pour ce bara.',
      jobId: jobId,
    );
    return candidateCard(row);
  }

  // ---------------------------------------------------------------------
  // Messagerie
  // ---------------------------------------------------------------------

  MockConversation conversationById(int id) => conversations.firstWhere(
        (c) => c.id == id,
        orElse: () => throw const ServerException(
          message: 'Cette conversation est introuvable.',
          statusCode: 404,
        ),
      );

  void _partyOnly(MockConversation c, int uid) {
    if (c.workerId != uid && jobById(c.jobId).ownerId != uid) {
      throw const ServerException(
        message: 'Cette conversation ne vous concerne pas.',
        statusCode: 403,
      );
    }
  }

  /// On s'écrit tant que la personne est prise et que le bara n'est pas fini.
  bool canWrite(MockConversation c) {
    final job = jobById(c.jobId);
    const live = {
      JobStatus.broadcasting,
      JobStatus.open,
      JobStatus.assigned,
      JobStatus.inProgress,
    };
    return candidateOf(c.jobId, c.workerId)?.status == CandidateStatus.accepted &&
        live.contains(job.status);
  }

  Message messageView(MockMessage m, int viewer) => Message(
        id: m.id,
        conversationId: m.conversationId,
        senderId: m.senderId,
        body: m.body,
        createdTime: m.createdTime,
        isMine: m.senderId == viewer,
      );

  ConversationSummary conversationView(MockConversation c, int viewer) {
    final job = jobById(c.jobId);
    final iAmOwner = job.ownerId == viewer;
    final other = member(iAmOwner ? c.workerId : job.ownerId);
    return ConversationSummary(
      id: c.id,
      jobId: job.id,
      jobTitle: job.title,
      jobStatus: job.status,
      otherId: other.id,
      otherName: other.fullName,
      otherPhotoUrl: other.photoUrl,
      iAmOwner: iAmOwner,
      lastMessage: c.messages.isEmpty ? null : messageView(c.messages.last, viewer),
      unreadCount: iAmOwner ? c.ownerUnread : c.workerUnread,
      canWrite: canWrite(c),
    );
  }

  ConversationSummary openConversation(int uid, int jobId, {int? userId}) {
    final job = jobById(jobId);
    final int workerId;
    if (job.ownerId == uid) {
      if (userId == null) {
        throw const ServerException(
          message: 'Précisez à quel goomboiste vous écrivez.',
          statusCode: 400,
        );
      }
      workerId = userId;
    } else {
      workerId = uid;
    }
    for (final c in conversations) {
      if (c.jobId == jobId && c.workerId == workerId) return conversationView(c, uid);
    }
    if (candidateOf(jobId, workerId)?.status != CandidateStatus.accepted) {
      throw const ServerException(
        message: 'Vous pourrez écrire une fois le bara accepté.',
        statusCode: 400,
      );
    }
    final created = MockConversation(id: nextId(), jobId: jobId, workerId: workerId);
    conversations.add(created);
    return conversationView(created, uid);
  }

  Paged<ConversationSummary> myConversations(int uid, {int page = 1, int size = 20}) {
    final mine = [
      for (final c in conversations)
        if (c.messages.isNotEmpty &&
            (c.workerId == uid || jobById(c.jobId).ownerId == uid))
          c,
    ]..sort(
        (a, b) => b.messages.last.createdTime.compareTo(a.messages.last.createdTime),
      );
    final paged = Paged.slice(mine, page, size);
    return Paged<ConversationSummary>(
      items: [for (final c in paged.items) conversationView(c, uid)],
      total: paged.total,
      page: page,
      size: size,
    );
  }

  int unreadMessages(int uid) {
    var total = 0;
    for (final c in conversations) {
      if (jobById(c.jobId).ownerId == uid) {
        total += c.ownerUnread;
      } else if (c.workerId == uid) {
        total += c.workerUnread;
      }
    }
    return total;
  }

  /// Du plus récent au plus ancien.
  List<Message> messagesOf(int uid, int conversationId, {int? beforeId, int size = 30}) {
    final c = conversationById(conversationId);
    _partyOnly(c, uid);
    final ordered = c.messages.reversed
        .where((m) => beforeId == null || m.id < beforeId)
        .take(size.clamp(1, 50));
    return [for (final m in ordered) messageView(m, uid)];
  }

  Message sendMessage(int uid, int conversationId, String body) {
    final c = conversationById(conversationId);
    _partyOnly(c, uid);
    final text = body.trim();
    if (text.isEmpty || text.length > Message.maxLength) {
      throw const ServerException(
        message: 'Un message compte entre 1 et 1 000 caractères.',
        statusCode: 422,
      );
    }
    if (!canWrite(c)) {
      throw const ServerException(
        message: 'Cette conversation est terminée.',
        statusCode: 400,
      );
    }
    final job = jobById(c.jobId);
    final senderIsOwner = job.ownerId == uid;
    final otherId = senderIsOwner ? c.workerId : job.ownerId;
    final message = MockMessage(
      id: nextId(),
      conversationId: c.id,
      senderId: uid,
      body: text,
      createdTime: now,
    );
    c.messages.add(message);
    final before = senderIsOwner ? c.workerUnread : c.ownerUnread;
    if (senderIsOwner) {
      c.workerUnread++;
    } else {
      c.ownerUnread++;
    }
    if (otherId == currentUser?.id) {
      _emit(
        RealtimeEvent(RealtimeEvent.messageNew, {
          'conversation_id': c.id,
          'message': {
            'id': message.id,
            'conversation_id': c.id,
            'sender_id': uid,
            'body': text,
            'created_time': message.createdTime.toUtc().toIso8601String(),
            'is_mine': false,
          },
        }),
      );
    }
    // Une notification seulement quand le compteur passe de 0 à 1.
    if (before == 0) {
      notify(
        otherId,
        NotificationKind.messageNew,
        'Nouveau message',
        '${member(uid).fullName} : $text',
        jobId: job.id,
        conversationId: c.id,
      );
    }
    if (uid == currentUser?.id) {
      _later(const Duration(milliseconds: 1200), () {
        markConversationRead(otherId, c.id);
      });
      _later(const Duration(milliseconds: 2800), () {
        simulateReply(c.id, otherId);
      });
    }
    return messageView(message, uid);
  }

  ConversationSummary markConversationRead(int uid, int conversationId) {
    final c = conversationById(conversationId);
    _partyOnly(c, uid);
    final job = jobById(c.jobId);
    final iAmOwner = job.ownerId == uid;
    final had = iAmOwner ? c.ownerUnread : c.workerUnread;
    if (iAmOwner) {
      c.ownerUnread = 0;
    } else {
      c.workerUnread = 0;
    }
    for (final n in notifications) {
      if (n.userId == uid &&
          n.kind == NotificationKind.messageNew &&
          n.conversationId == c.id) {
        n.isRead = true;
      }
    }
    final otherId = iAmOwner ? c.workerId : job.ownerId;
    if (had > 0 && otherId == currentUser?.id) {
      _emit(RealtimeEvent(RealtimeEvent.conversationRead, {'conversation_id': c.id}));
    }
    return conversationView(c, uid);
  }

  // ---------------------------------------------------------------------
  // Avis
  // ---------------------------------------------------------------------

  Review reviewView(MockReview r) {
    final author = member(r.authorId);
    return Review(
      id: r.id,
      jobId: r.jobId,
      jobTitle: jobById(r.jobId).title,
      author: ReviewParty(
        id: author.id,
        fullName: author.fullName,
        photoUrl: author.photoUrl,
      ),
      targetId: r.targetId,
      rating: r.rating,
      issues: List.of(r.issues),
      comment: r.comment,
      createdTime: r.createdTime,
    );
  }

  Review createReview(
    int uid, {
    required int jobId,
    required int targetId,
    required int rating,
    List<ReviewIssue> issues = const [],
    String? comment,
  }) {
    final job = jobById(jobId);
    final finished = job.status == JobStatus.completed ||
        (job.status == JobStatus.cancelled && job.startedAt != null);
    if (!finished) {
      throw const ServerException(
        message: 'Vous pourrez donner votre avis une fois le bara terminé.',
        statusCode: 400,
      );
    }
    bool taken(int id) =>
        candidateOf(jobId, id)?.status == CandidateStatus.accepted;
    final ownerNotesWorker = job.ownerId == uid && taken(targetId);
    final workerNotesOwner = taken(uid) && targetId == job.ownerId;
    if (job.ownerId != uid && !taken(uid)) {
      throw const ServerException(
        message: 'Vous n\'avez pas participé à ce bara.',
        statusCode: 403,
      );
    }
    if (!ownerNotesWorker && !workerNotesOwner) {
      throw const ServerException(
        message: 'Vous ne pouvez noter que les personnes de ce bara.',
        statusCode: 400,
      );
    }
    final draft = ReviewDraft(
      jobId: jobId,
      targetId: targetId,
      targetIsOwner: workerNotesOwner,
      rating: rating,
      issues: issues,
      comment: comment,
    );
    final error = draft.validate();
    if (error != null) throw ServerException(message: error, statusCode: 400);
    if (reviews.any(
      (r) => r.jobId == jobId && r.authorId == uid && r.targetId == targetId,
    )) {
      throw const ServerException(
        message: 'Vous avez déjà donné votre avis.',
        statusCode: 400,
      );
    }
    final text = comment?.trim() ?? '';
    final review = MockReview(
      id: nextId(),
      jobId: jobId,
      authorId: uid,
      targetId: targetId,
      rating: rating,
      issues: issues.toSet().toList(),
      comment: text.isEmpty ? null : text,
      createdTime: now,
    );
    reviews.add(review);
    notify(
      targetId,
      NotificationKind.reviewReceived,
      'Vous avez reçu un avis',
      '${member(uid).fullName} vous a donné $rating étoile${rating > 1 ? 's' : ''} '
          'pour « ${job.title} ».',
      jobId: jobId,
    );
    if (uid == currentUser?.id) {
      _later(const Duration(seconds: 5), () => simulateReviewBack(jobId, targetId, uid));
    }
    return reviewView(review);
  }

  Paged<Review> reviewsOf(int userId, {int page = 1, int size = 20}) {
    final received = [
      for (final r in reviews)
        if (r.targetId == userId) r,
    ]..sort((a, b) => b.createdTime.compareTo(a.createdTime));
    final paged = Paged.slice(received, page, size);
    return Paged<Review>(
      items: [for (final r in paged.items) reviewView(r)],
      total: paged.total,
      page: page,
      size: size,
    );
  }

  // ---------------------------------------------------------------------
  // Signalements
  // ---------------------------------------------------------------------

  Report createReport(int uid, ReportDraft draft) {
    final error = draft.validate();
    if (error != null) throw ServerException(message: error, statusCode: 422);
    final target = draft.targetUserId;
    final job = draft.jobId == null ? null : jobById(draft.jobId!);
    if (target == uid) {
      throw const ServerException(
        message: 'Vous ne pouvez pas vous signaler vous-même.',
        statusCode: 400,
      );
    }
    if (target == null && job!.ownerId == uid) {
      throw const ServerException(
        message: 'Vous ne pouvez pas signaler votre propre bara.',
        statusCode: 400,
      );
    }
    if (target != null) {
      // Il faut avoir partagé ce bara : l'un est le donneur, l'autre y a
      // (eu) une place, quel que soit son statut.
      final shared = (job!.ownerId == uid && candidateOf(job.id, target) != null) ||
          (job.ownerId == target && candidateOf(job.id, uid) != null);
      if (!shared) {
        throw const ServerException(
          message: 'Vous ne pouvez signaler que les personnes avec qui vous '
              'avez partagé un bara.',
          statusCode: 400,
        );
      }
    }
    if (reports.any(
      (r) =>
          r.reporterId == uid &&
          r.targetUserId == target &&
          r.jobId == draft.jobId &&
          r.status == ReportStatus.open,
    )) {
      throw const ServerException(
        message: 'Vous avez déjà signalé ceci, notre équipe s\'en occupe.',
        statusCode: 400,
      );
    }
    final report = MockReport(
      id: nextId(),
      reporterId: uid,
      targetUserId: target,
      jobId: draft.jobId,
      reason: draft.reason!,
      details: draft.details.trim(),
      createdTime: now,
    );
    reports.add(report);
    return Report(
      id: report.id,
      reason: report.reason,
      details: report.details,
      status: report.status,
      jobId: report.jobId,
      targetUserId: report.targetUserId,
      createdTime: report.createdTime,
    );
  }

  // ---------------------------------------------------------------------
  // Simulations du mode démonstration (esprit « application de VTC »)
  // ---------------------------------------------------------------------

  static const List<String> _workerReplies = [
    'D\'accord, c\'est noté.',
    'Je suis en route, j\'arrive dans une dizaine de minutes.',
    'Pas de souci. Vous pouvez m\'envoyer un repère pour trouver l\'endroit ?',
    'Bien reçu, merci !',
  ];

  static const List<String> _ownerReplies = [
    'Merci ! Je vous attends sur place.',
    'Parfait. Appelez-moi au portail en arrivant.',
    'D\'accord. Le paiement se fait à la fin du travail, comme convenu.',
    'Bien reçu, à tout à l\'heure.',
  ];

  /// L'autre partie répond dans la conversation.
  void simulateReply(int conversationId, int authorId) {
    final c = conversationById(conversationId);
    if (!canWrite(c)) return;
    final isOwner = jobById(c.jobId).ownerId == authorId;
    final lines = isOwner ? _ownerReplies : _workerReplies;
    sendMessage(authorId, conversationId, lines[_replyIndex++ % lines.length]);
  }

  /// Un nouveau bara est publié près du goomboiste disponible : il reçoit
  /// la notification `job_nearby`, comme une course qui arrive.
  MockJob? simulateIncomingJob(int uid) {
    final user = member(uid);
    if (!user.isAvailableAt(now)) return null;
    final ownerId = uid == 6 ? 4 : 6; // Fatou, sinon Mariam.
    final type = jobTypes.firstWhere(
      (t) => t.name == 'Porter des bagages',
      orElse: () => jobTypes.first,
    );
    final start = now.add(const Duration(minutes: 90));
    final job = MockJob(
      id: nextId(),
      ownerId: ownerId,
      categoryId: type.categoryId,
      jobTypeId: type.id,
      title: type.name,
      description: 'Six valises et deux cartons à monter au 3e étage sans '
          'ascenseur. Une demi-heure de travail pour des bras solides.',
      payAmount: 2000,
      payUnit: PayUnit.forfait,
      durationMinutes: 45,
      workersNeeded: 1,
      scheduledAt: start,
      commune: Commune.cocody,
      quartier: 'Angré Les Oscars',
      address: 'Résidence Les Oscars, bâtiment D',
      point: Geo.offset(user.position!, 600, 75),
      createdTime: now,
    );
    jobs.add(job);
    runNextCircle(job);
    return job;
  }

  /// Le goomboiste disponible le plus proche accepte le bara que le compte
  /// connecté vient de publier.
  void simulateAcceptance(int jobId) {
    final job = jobById(jobId);
    if (!applicationsOpen(job) || placesLeft(job) <= 0) return;
    final current = now;
    final nearest = [
      for (final m in members)
        if (m.id != job.ownerId &&
            m.isAvailableAt(current) &&
            candidateOf(jobId, m.id) == null &&
            !hasOverlap(m.id, job))
          (m, Geo.haversineM(m.position!, job.point)),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    if (nearest.isEmpty) return;
    applyToJob(nearest.first.$1.id, jobId);
  }

  /// La personne que je viens de noter me note à son tour.
  void simulateReviewBack(int jobId, int authorId, int targetId) {
    if (reviews.any(
      (r) => r.jobId == jobId && r.authorId == authorId && r.targetId == targetId,
    )) {
      return;
    }
    createReview(
      authorId,
      jobId: jobId,
      targetId: targetId,
      rating: 5,
      comment: 'Tout s\'est bien passé, merci ${_firstName(targetId)} !',
    );
  }
}
