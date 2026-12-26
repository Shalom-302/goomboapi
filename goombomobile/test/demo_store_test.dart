import 'package:flutter_test/flutter_test.dart';
import 'package:goombo/core/error/exceptions.dart';
import 'package:goombo/core/realtime/realtime_event.dart';
import 'package:goombo/core/utils/formatters.dart';
import 'package:goombo/core/utils/geo.dart';
import 'package:goombo/features/auth/domain/entities/auth_user.dart';
import 'package:goombo/features/availability/domain/entities/availability.dart';
import 'package:goombo/features/catalog/domain/entities/catalog.dart';
import 'package:goombo/features/jobs/domain/entities/job.dart';
import 'package:goombo/features/jobs/domain/entities/job_draft.dart';
import 'package:goombo/features/notifications/domain/entities/app_notification.dart';
import 'package:goombo/features/reports/domain/entities/report.dart';
import 'package:goombo/features/reviews/domain/entities/review.dart';
import 'package:goombo/shared/mock/mock_store.dart';

/// Les règles du contrat, rejouées par le magasin du mode démonstration :
/// c'est lui que l'équipe montre sur le terrain.
void main() {
  const awa = 2;
  const koffi = 3;
  const mariam = 4;
  const serge = 5;
  const moussa = 9;
  const aya = 10;

  final store = MockStore.instance;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 6, 1, 10);
    store
      ..latency = Duration.zero
      ..simulate = false
      ..clock = (() => now)
      ..reset();
  });

  Matcher refused([int? status]) => throwsA(
        isA<ServerException>().having(
          (e) => e.statusCode,
          'statusCode',
          status ?? anyOf(400, 403, 409, 422),
        ),
      );

  /// Un bara d'Awa à Angré, dans un mois (loin des bara du jeu de démo).
  JobDetail publish({int workers = 1, int hour = 10, int? typeId, int category = 1}) {
    return store.createJob(
      awa,
      JobDraft(
        title: 'Porter des cartons au magasin',
        jobTypeId: typeId,
        categoryId: category,
        description: 'Une vingtaine de cartons à monter au premier étage.',
        payAmount: 4000,
        payUnit: PayUnit.forfait,
        durationMinutes: 60,
        workersNeeded: workers,
        scheduledAt: DateTime(2026, 6, 25, hour),
        commune: Commune.cocody,
        quartier: 'Angré 7e tranche',
        address: 'Portail vert, en face de la pharmacie',
        latitude: Geo.angre.latitude + 0.0012,
        longitude: Geo.angre.longitude + 0.0017,
      ),
    );
  }

  group('Catalogue', () {
    test('10 catégories et 204 types de bara', () {
      expect(store.categories, hasLength(10));
      expect(store.jobTypes, hasLength(204));
      final ids = {for (final c in store.categories) c.id};
      expect(store.jobTypes.every((t) => ids.contains(t.categoryId)), isTrue);
    });

    test('la recherche ignore la casse et les accents', () {
      final found = searchJobTypes(store.jobTypes, 'DECHARGER camion');
      expect(found, isNotEmpty);
      expect(found.first.name, 'Décharger un camion');
      expect(searchJobTypes(store.jobTypes, 'zzzz'), isEmpty);
      expect(searchJobTypes(store.jobTypes, '  '), hasLength(204));
    });

    test('le type choisi doit appartenir à la catégorie', () {
      final type = store.jobTypes.firstWhere((t) => t.categoryId == 1);
      expect(publish(typeId: type.id).jobType?.id, type.id);
      expect(() => publish(typeId: type.id, category: 2), refused());
    });
  });

  group('Jeu de démonstration (CONTRAT 5 ter)', () {
    test('36 bara : 2 en cours et 10 terminés', () {
      expect(store.jobs, hasLength(36));
      expect(store.jobs.where((j) => j.status == JobStatus.inProgress), hasLength(2));
      expect(store.jobs.where((j) => j.status == JobStatus.completed), hasLength(10));
    });

    test('réputations variées', () {
      (double?, int) rep(int id) {
        final p = store.publicProfile(id);
        return (p.ratingAvg, p.ratingCount);
      }

      expect(rep(koffi), (4.7, 3));
      expect(rep(mariam), (4.3, 3));
      expect(rep(serge), (3.0, 2));
      expect(rep(6), (5.0, 2));
      expect(rep(7), (3.5, 2));
      expect(rep(8), (4.5, 2));
      expect(rep(moussa), (4.0, 1));
      expect(rep(awa), (4.8, 6));
    });

    test('sans avis : « Nouveau »', () {
      final profile = store.publicProfile(aya);
      expect(profile.ratingAvg, isNull);
      expect(profile.ratingCount, 0);
      expect(profile.reputationLabel, 'Nouveau');
    });

    test('Awa doit encore un avis à Moussa', () {
      final pending = store.pendingReviews(awa);
      expect(pending, hasLength(1));
      expect(pending.single.target.id, moussa);
      expect(pending.single.targetIsOwner, isFalse);
    });

    test('un compte suspendu n\'a plus de profil public', () {
      expect(() => store.publicProfile(12), refused(404));
    });

    test('Awa a 2 messages non lus', () {
      expect(store.unreadMessages(awa), 2);
    });
  });

  group('Premier arrivé, premier pris', () {
    test('le premier qui accepte prend la place, le suivant arrive trop tard', () {
      final job = publish();
      final taken = store.applyToJob(koffi, job.id, from: Geo.angre);
      expect(taken.status, CandidateStatus.accepted);
      expect(store.getJob(awa, job.id).status, JobStatus.assigned);
      expect(
        () => store.applyToJob(mariam, job.id),
        throwsA(
          isA<ServerException>()
              .having((e) => e.message, 'message', contains('Trop tard')),
        ),
      );
    });

    test('on ne prend pas son propre bara, ni deux fois le même', () {
      final job = publish(workers: 2);
      expect(() => store.applyToJob(awa, job.id), refused());
      final place = store.applyToJob(koffi, job.id);
      // Accepter deux fois ne prend pas deux places.
      expect(store.applyToJob(koffi, job.id).id, place.id);
      expect(store.getJob(awa, job.id).placesLeft, 1);
    });

    test('deux bara qui se chevauchent : le second est refusé', () {
      final first = publish();
      final second = publish();
      final later = publish(hour: 15);
      store.applyToJob(koffi, first.id);
      expect(() => store.applyToJob(koffi, second.id), refused());
      expect(store.applyToJob(koffi, later.id).status, CandidateStatus.accepted);
    });

    test('la distance servie est arrondie à la centaine de mètres', () {
      final job = publish();
      final taken = store.applyToJob(koffi, job.id, from: Geo.angre);
      expect(taken.distanceM, isNotNull);
      expect(taken.distanceM! % 100, 0);
      expect(taken.distanceM, greaterThanOrEqualTo(100));
    });
  });

  group('Lieu exact', () {
    test('caché tant qu\'on n\'a pas pris le bara', () {
      final job = publish();
      final seen = store.getJob(mariam, job.id, from: Geo.angre);
      expect(seen.location, isNull);
      // La position servie est le centre de la maille, pas le point exact.
      final exact = store.getJob(awa, job.id).location!;
      expect(seen.approxPoint, Geo.gridCenter(exact.point, Geo.jobCell));
      expect(seen.approxPoint == exact.point, isFalse);
    });

    test('donné au donneur et au goomboiste pris', () {
      final job = publish();
      expect(store.getJob(awa, job.id).location?.address, contains('Portail vert'));
      store.applyToJob(koffi, job.id);
      expect(store.getJob(koffi, job.id).location, isNotNull);
    });

    test('repris à celui qui se désiste', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      store.withdrawFromJob(koffi, job.id);
      expect(store.getJob(koffi, job.id).location, isNull);
    });
  });

  group('Cycle d\'un bara', () {
    test('se désister ou être écarté rouvre la place', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      store.withdrawFromJob(koffi, job.id);
      var seen = store.getJob(awa, job.id);
      expect(seen.placesLeft, 1);
      expect(seen.status.isOver, isFalse);

      final place = store.applyToJob(mariam, job.id);
      store.releaseCandidate(awa, job.id, place.id);
      seen = store.getJob(awa, job.id);
      expect(seen.placesLeft, 1);
      expect(store.getJob(mariam, job.id).myCandidateStatus,
          CandidateStatus.rejected);
    });

    test('le démarrage attend une première personne, pas le complet', () {
      final job = publish(workers: 3);
      expect(store.getJob(awa, job.id).canStart, isFalse);
      expect(() => store.startJob(awa, job.id), refused());
      store.applyToJob(koffi, job.id);
      final ready = store.getJob(awa, job.id);
      expect(ready.canStart, isTrue);
      expect(store.startJob(awa, job.id).status, JobStatus.inProgress);
    });

    test('seul le donneur démarre, termine et annule', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      expect(() => store.startJob(koffi, job.id), refused(403));
      expect(store.getJob(koffi, job.id).canStart, isFalse);
      store.startJob(awa, job.id);
      expect(() => store.completeJob(koffi, job.id), refused(403));
      expect(() => store.cancelJob(koffi, job.id, 'Empêchement'), refused(403));
    });

    test('une fois le bara en cours : ni désistement, ni mise à l\'écart', () {
      final job = publish();
      final place = store.applyToJob(koffi, job.id);
      store.startJob(awa, job.id);
      expect(store.getJob(koffi, job.id).canWithdraw, isFalse);
      expect(() => store.withdrawFromJob(koffi, job.id), refused());
      expect(() => store.releaseCandidate(awa, job.id, place.id), refused());
      expect(() => store.applyToJob(mariam, job.id), refused());
    });

    test('terminer ouvre les avis croisés', () {
      final job = publish(workers: 2);
      store.applyToJob(koffi, job.id);
      store.applyToJob(mariam, job.id);
      store.startJob(awa, job.id);
      final running = store.getJob(awa, job.id);
      expect(running.canComplete, isTrue);
      expect(running.pendingReviews, isEmpty);

      final done = store.completeJob(awa, job.id);
      expect(done.status, JobStatus.completed);
      expect(done.completedAt, isNotNull);
      expect({for (final p in done.pendingReviews) p.target.id}, {koffi, mariam});
      final forKoffi = store.getJob(koffi, job.id).pendingReviews;
      expect(forKoffi.single.target.id, awa);
      expect(forKoffi.single.targetIsOwner, isTrue);
    });

    test('annuler reste possible jusqu\'à la fin, avec un motif', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      store.startJob(awa, job.id);
      expect(store.getJob(awa, job.id).canCancel, isTrue);
      final cancelled = store.cancelJob(awa, job.id, 'Le camion n\'est pas venu.');
      expect(cancelled.status, JobStatus.cancelled);
      expect(cancelled.cancelReason, contains('camion'));
      expect(cancelled.canCancel, isFalse);

      final other = publish(hour: 16);
      store.applyToJob(koffi, other.id);
      store.startJob(awa, other.id);
      store.completeJob(awa, other.id);
      expect(() => store.cancelJob(awa, other.id, 'Trop tard pour annuler'),
          refused());
    });

    test('modifier en « Autre » retire le type du catalogue', () {
      final type = store.jobTypes.firstWhere((t) => t.categoryId == 1);
      final job = publish(typeId: type.id);
      // Sans rien dire du type, il est conservé.
      expect(
        store
            .updateJob(awa, job.id, const JobDraft(title: 'Porter des sacs de riz'))
            .jobType
            ?.id,
        type.id,
      );
      final freed =
          store.updateJob(awa, job.id, const JobDraft(clearJobType: true));
      expect(freed.jobType, isNull);
      expect(freed.category.id, 1);
    });

    test('une place libérée repropose le bara à ceux qui ne l\'ont pas reçu', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      final raw = store.jobById(job.id);
      final before = raw.broadcastTo.length;
      // Aya devient disponible tout près, après la première diffusion.
      store.activateAvailability(aya, Geo.angre);
      store.withdrawFromJob(koffi, job.id);
      expect(raw.broadcastTo, contains(aya));
      expect(raw.broadcastTo.length, greaterThan(before - 1));
      final offer = store.notifications.lastWhere((n) => n.userId == aya);
      expect(offer.kind, NotificationKind.jobNearby);
      // La distance annoncée part du point flouté, comme la fiche.
      final seen = store.getJob(aya, job.id, from: Geo.angre);
      expect(offer.body, contains(Formatters.distance(seen.distanceM!)));
    });

    test('un bara dont la date passe sans personne expire', () {
      final job = publish();
      now = DateTime(2026, 6, 26, 12);
      expect(store.getJob(awa, job.id).status, JobStatus.expired);
    });

    test('des personnes ont pris le bara : montant et date verrouillés', () {
      final job = publish(workers: 2);
      expect(
        store.updateJob(awa, job.id, const JobDraft(payAmount: 6000)).payAmount,
        6000,
      );
      store.applyToJob(koffi, job.id);
      expect(store.getJob(awa, job.id).lockedFields, isTrue);
      expect(
        () => store.updateJob(awa, job.id, const JobDraft(payAmount: 7000)),
        refused(),
      );
      // La description, elle, reste modifiable.
      const text = 'Finalement une trentaine de cartons.';
      expect(
        store.updateJob(awa, job.id, const JobDraft(description: text)).description,
        text,
      );
    });
  });

  group('Avis croisés', () {
    JobDetail finished() {
      final job = publish();
      store.applyToJob(koffi, job.id);
      store.startJob(awa, job.id);
      return store.completeJob(awa, job.id);
    }

    test('pas d\'avis avant la fin du bara', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      expect(
        () => store.createReview(awa,
            jobId: job.id, targetId: koffi, rating: 5, issues: const []),
        refused(),
      );
    });

    test('un avis par personne et par bara, et la note bouge', () {
      final job = finished();
      final before = store.publicProfile(koffi);
      store.createReview(awa,
          jobId: job.id, targetId: koffi, rating: 1, issues: [ReviewIssue.late]);
      final after = store.publicProfile(koffi);
      expect(after.ratingCount, before.ratingCount + 1);
      expect(after.ratingAvg, lessThan(before.ratingAvg!));
      expect(store.getJob(awa, job.id).pendingReviews, isEmpty);
      expect(
        () => store.createReview(awa,
            jobId: job.id, targetId: koffi, rating: 5, issues: const []),
        refused(),
      );
    });

    test('3 étoiles ou moins sans explication : refusé', () {
      final job = finished();
      expect(
        () => store.createReview(awa,
            jobId: job.id, targetId: koffi, rating: 3, issues: const []),
        refused(),
      );
    });

    test('seuls ceux qui ont partagé le bara se notent', () {
      final job = finished();
      expect(
        () => store.createReview(mariam,
            jobId: job.id, targetId: koffi, rating: 5, issues: const []),
        refused(403),
      );
    });
  });

  group('Disponibilité', () {
    test('une session dure 120 minutes puis s\'éteint', () {
      final Availability on = store.activateAvailability(aya, Geo.angre);
      expect(on.isActive, isTrue);
      expect(on.remainingSeconds, 120 * 60);
      now = now.add(const Duration(minutes: 121));
      expect(store.availabilityOf(aya).isActive, isFalse);
      // La position disparaît avec la disponibilité.
      expect(store.member(aya).position, isNull);
    });

    test('prolonger garde la même session et repart pour 120 minutes', () {
      final first = store.activateAvailability(aya, Geo.angre);
      now = now.add(const Duration(minutes: 90));
      final again = store.activateAvailability(aya, Geo.angre);
      expect(again.startedAt, first.startedAt);
      expect(again.remainingSeconds, 120 * 60);
    });

    test('les goomboistes disponibles ne sont montrés que par zones', () {
      final zones = store.availabilityZones(awa, Geo.angre, 5);
      expect(zones.count, greaterThan(0));
      expect(zones.zones.fold<int>(0, (sum, z) => sum + z.count), zones.count);
      for (final zone in zones.zones) {
        final point = GeoPoint(zone.latitude, zone.longitude);
        expect(Geo.gridCenter(point, Geo.zoneCell), point);
      }
    });

    test('un bara publié prévient d\'abord les plus proches', () {
      final events = <RealtimeEvent>[];
      final sub = store.events.listen(events.add);
      store.currentUser = null;
      final job = publish();
      final detail = store.getJob(awa, job.id);
      expect(detail.status, JobStatus.broadcasting);
      expect(detail.diffusion!.circle, 1);
      expect(detail.diffusion!.notifiedCount, inInclusiveRange(1, 5));
      // Cinq minutes plus tard, le cercle s'élargit.
      now = now.add(const Duration(seconds: 301));
      expect(store.getJob(awa, job.id).diffusion!.circle, 2);
      sub.cancel();
    });
  });

  group('Messagerie', () {
    test('on s\'écrit dès que le bara est pris, plus après la fin', () {
      final job = publish();
      expect(() => store.openConversation(koffi, job.id), refused());
      store.applyToJob(koffi, job.id);
      final chat = store.openConversation(koffi, job.id);
      expect(chat.canWrite, isTrue);
      store.sendMessage(koffi, chat.id, 'Bonjour, j\'arrive dans 10 minutes.');
      expect(store.unreadMessages(awa), 3);

      store.startJob(awa, job.id);
      expect(store.markConversationRead(awa, chat.id).canWrite, isTrue);
      expect(store.unreadMessages(awa), 2);

      store.completeJob(awa, job.id);
      expect(store.markConversationRead(koffi, chat.id).canWrite, isFalse);
      expect(() => store.sendMessage(koffi, chat.id, 'Merci !'), refused());
    });

    test('une conversation ne se lit qu\'à deux', () {
      final job = publish();
      store.applyToJob(koffi, job.id);
      final chat = store.openConversation(awa, job.id, userId: koffi);
      expect(() => store.messagesOf(mariam, chat.id), refused(403));
      expect(() => store.openConversation(awa, job.id, userId: mariam), refused());
    });
  });

  group('Parcours de démonstration, hors ligne', () {
    setUp(() {
      store.currentUser = const AuthUser(
        id: awa,
        phone: '2250700000002',
        fullName: 'Awa Koné',
        roles: ['user'],
      );
    });

    test('publier, être pris, discuter, démarrer, terminer, noter', () async {
      final events = <RealtimeEvent>[];
      final sub = store.events.listen(events.add);

      // Publier, puis le goomboiste le plus proche accepte.
      final type = store.jobTypes.firstWhere((t) => t.categoryId == 1);
      final job = publish(typeId: type.id);
      store.simulateAcceptance(job.id);
      final team = store.jobCandidates(awa, job.id);
      expect(team.single.status, CandidateStatus.accepted);
      final worker = team.single.user;

      // Discuter : l'autre répond.
      final chat = store.openConversation(awa, job.id, userId: worker.id);
      store.sendMessage(awa, chat.id, 'Bonjour, vous êtes où ?');
      store.simulateReply(chat.id, worker.id);
      final messages = store.messagesOf(awa, chat.id);
      expect(messages, hasLength(2));
      expect(messages.first.isMine, isFalse);

      // Démarrer, terminer, noter ; l'autre note en retour.
      store.startJob(awa, job.id);
      store.completeJob(awa, job.id);
      store.createReview(awa,
          jobId: job.id, targetId: worker.id, rating: 5, issues: const []);
      store.simulateReviewBack(job.id, worker.id, awa);
      expect(store.getJob(awa, job.id).pendingReviews, isEmpty);
      expect(store.getJob(worker.id, job.id).pendingReviews, isEmpty);

      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      final kinds = [
        for (final e in events)
          if (e.name == RealtimeEvent.notificationNew)
            (e.data['notification'] as Map)['kind'],
      ];
      // La donneuse est prévenue en direct à chaque étape.
      expect(kinds, containsAll(['candidate_received', 'review_received']));
      expect(events.any((e) => e.name == RealtimeEvent.messageNew), isTrue);
    });

    test('un goomboiste disponible se voit proposer un bara proche', () async {
      store.currentUser = const AuthUser(
        id: koffi,
        phone: '2250700000003',
        fullName: 'Koffi Yao',
        roles: ['user'],
      );
      final events = <RealtimeEvent>[];
      final sub = store.events.listen(events.add);
      store.activateAvailability(koffi, Geo.angre);
      final job = store.simulateIncomingJob(koffi)!;
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      final offer = events
          .where((e) => e.name == RealtimeEvent.notificationNew)
          .map((e) => e.data['notification'] as Map)
          .firstWhere((n) => n['kind'] == 'job_nearby');
      expect(offer['job_id'], job.id);
      final seen = store.getJob(koffi, job.id, from: Geo.angre);
      expect(seen.applicationsOpen, isTrue);
      expect(store.applyToJob(koffi, job.id).status, CandidateStatus.accepted);
    });
  });

  group('Signalements', () {
    test('on ne signale pas deux fois la même chose, ni soi-même', () {
      final job = publish();
      const draft = ReportDraft(
        jobId: 0,
        reason: ReportReason.fakeJob,
        details: 'Le montant annoncé n\'est pas le bon.',
      );
      final mine = ReportDraft(
        jobId: job.id,
        reason: draft.reason,
        details: draft.details,
      );
      expect(store.createReport(koffi, mine).status, ReportStatus.open);
      expect(() => store.createReport(koffi, mine), refused());
      expect(() => store.createReport(awa, mine), refused());
    });
  });
}
