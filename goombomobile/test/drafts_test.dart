import 'package:flutter_test/flutter_test.dart';
import 'package:goombo/features/catalog/domain/entities/catalog.dart';
import 'package:goombo/features/jobs/data/models/job_model.dart';
import 'package:goombo/features/jobs/domain/entities/job.dart';
import 'package:goombo/features/jobs/domain/entities/job_draft.dart';
import 'package:goombo/features/profile/domain/entities/profile.dart';
import 'package:goombo/features/reports/domain/entities/report.dart';
import 'package:goombo/features/reviews/domain/entities/review.dart';

void main() {
  final now = DateTime(2026, 6, 1, 12);

  JobDraft draft({
    String? title = 'Décharger un camion',
    int? pay = 5000,
    int? duration = 120,
    int? workers = 2,
    DateTime? at,
    double? latitude = 5.396,
  }) {
    return JobDraft(
      title: title,
      categoryId: 1,
      description: 'Un camion de cartons à décharger.',
      payAmount: pay,
      payUnit: PayUnit.forfait,
      durationMinutes: duration,
      workersNeeded: workers,
      scheduledAt: at ?? now.add(const Duration(days: 1)),
      commune: Commune.cocody,
      quartier: 'Angré',
      latitude: latitude,
      longitude: -3.99,
    );
  }

  group('Publier un bara : bornes du serveur', () {
    test('un bara complet est accepté', () {
      expect(draft().validate(creating: true, now: now), isNull);
    });

    test('le lieu sur la carte est obligatoire', () {
      expect(draft(latitude: null).validate(creating: true, now: now), isNotNull);
    });

    test('montant entre 100 et 1 000 000 FCFA', () {
      expect(draft(pay: 99).validate(creating: true, now: now), isNotNull);
      expect(draft(pay: 100).validate(creating: true, now: now), isNull);
      expect(draft(pay: 1000001).validate(creating: true, now: now), isNotNull);
    });

    test('durée entre 15 minutes et 24 heures', () {
      expect(draft(duration: 10).validate(creating: true, now: now), isNotNull);
      expect(draft(duration: 1441).validate(creating: true, now: now), isNotNull);
    });

    test('1 à 20 personnes', () {
      expect(draft(workers: 0).validate(creating: true, now: now), isNotNull);
      expect(draft(workers: 21).validate(creating: true, now: now), isNotNull);
    });

    test('date à venir, dans les 60 jours', () {
      expect(
        draft(at: now.subtract(const Duration(minutes: 1)))
            .validate(creating: true, now: now),
        isNotNull,
      );
      expect(
        draft(at: now.add(const Duration(days: 61)))
            .validate(creating: true, now: now),
        isNotNull,
      );
    });

    test('intitulé de 5 à 80 caractères', () {
      expect(draft(title: 'Abc').validate(creating: true, now: now), isNotNull);
    });

    test('une modification ne vérifie que les champs envoyés', () {
      const changes = JobDraft(description: 'Nouvelle description du travail.');
      expect(changes.validate(creating: false, now: now), isNull);
      expect(const JobDraft(payAmount: 50).validate(creating: false, now: now),
          isNotNull);
    });
  });

  group('Modifier un bara : ce qui part au serveur', () {
    test('« Autre » envoie job_type_id nul, sinon le champ est absent', () {
      final cleared = JobModel.draftToJson(const JobDraft(clearJobType: true));
      expect(cleared.containsKey('job_type_id'), isTrue);
      expect(cleared['job_type_id'], isNull);
      expect(const JobDraft(clearJobType: true).isEmpty, isFalse);

      final untouched = JobModel.draftToJson(const JobDraft(title: 'Porter des sacs'));
      expect(untouched.containsKey('job_type_id'), isFalse);
      expect(JobModel.draftToJson(const JobDraft(jobTypeId: 7))['job_type_id'], 7);
    });

    test('retirer la compétence envoie required_skill_id nul', () {
      final json = JobModel.draftToJson(const JobDraft(clearRequiredSkill: true));
      expect(json.containsKey('required_skill_id'), isTrue);
      expect(json['required_skill_id'], isNull);
    });
  });

  group('Donner mon avis', () {
    ReviewDraft review(int rating,
            {List<ReviewIssue> issues = const [],
            String? comment,
            bool owner = false}) =>
        ReviewDraft(
          jobId: 1,
          targetId: 2,
          targetIsOwner: owner,
          rating: rating,
          issues: issues,
          comment: comment,
        );

    test('une note de 1 à 5 est obligatoire', () {
      expect(review(0).validate(), isNotNull);
      expect(review(6).validate(), isNotNull);
      expect(review(5).validate(), isNull);
    });

    test('3 étoiles ou moins : il faut dire ce qui n\'a pas marché', () {
      expect(review(3).validate(), isNotNull);
      expect(review(3, issues: [ReviewIssue.late]).validate(), isNull);
      expect(review(2, comment: 'Arrivé très en retard.').validate(), isNull);
      expect(review(4).validate(), isNull);
    });

    test('les reproches suivent la personne notée', () {
      final toWorker = ReviewIssue.familyFor(targetIsOwner: false);
      final toOwner = ReviewIssue.familyFor(targetIsOwner: true);
      expect(toWorker, contains(ReviewIssue.late));
      expect(toWorker, isNot(contains(ReviewIssue.unpaid)));
      expect(toOwner, contains(ReviewIssue.unpaid));
      expect(toOwner, isNot(contains(ReviewIssue.late)));
      // « Comportement déplacé » vaut pour les deux.
      expect(toWorker, contains(ReviewIssue.rude));
      expect(toOwner, contains(ReviewIssue.rude));
      // On ne reproche pas à un goomboiste de ne pas avoir payé.
      expect(review(2, issues: [ReviewIssue.unpaid]).validate(), isNotNull);
      expect(review(2, issues: [ReviewIssue.unpaid], owner: true).validate(),
          isNull);
    });
  });

  group('Signaler', () {
    test('on signale un bara, ou une personne depuis un bara partagé', () {
      const details = 'Il ne s\'est jamais présenté.';
      expect(
        const ReportDraft(reason: ReportReason.noShow, details: details)
            .validate(),
        isNotNull,
      );
      expect(
        const ReportDraft(
          targetUserId: 4,
          reason: ReportReason.noShow,
          details: details,
        ).validate(),
        isNotNull,
      );
      expect(
        const ReportDraft(
          targetUserId: 4,
          jobId: 9,
          reason: ReportReason.noShow,
          details: details,
        ).validate(),
        isNull,
      );
    });

    test('motif et précisions (10 caractères au moins) obligatoires', () {
      expect(
        const ReportDraft(jobId: 9, reason: null, details: 'Annonce trompeuse.')
            .validate(),
        isNotNull,
      );
      expect(
        const ReportDraft(jobId: 9, reason: ReportReason.fakeJob, details: 'Faux')
            .validate(),
        isNotNull,
      );
    });
  });

  group('Mon profil', () {
    test('nom ou pseudo de 2 à 40 caractères, 8 compétences au plus', () {
      expect(const ProfileUpdate(fullName: 'K').validate(), isNotNull);
      expect(const ProfileUpdate(fullName: 'Koffi').validate(), isNull);
      expect(
        const ProfileUpdate(
          fullName: 'Koffi',
          skillIds: [1, 2, 3, 4, 5, 6, 7, 8, 9],
        ).validate(),
        isNotNull,
      );
    });
  });
}
