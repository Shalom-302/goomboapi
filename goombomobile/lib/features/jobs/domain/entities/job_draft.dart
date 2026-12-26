import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/catalog.dart';
import 'job.dart';

/// Les champs d'un bara en cours de saisie. Sert à la création (tous les
/// champs obligatoires renseignés) et à la modification (seuls les champs
/// non nuls sont envoyés).
class JobDraft extends Equatable {
  const JobDraft({
    this.title,
    this.jobTypeId,
    this.clearJobType = false,
    this.categoryId,
    this.description,
    this.payAmount,
    this.payUnit,
    this.durationMinutes,
    this.workersNeeded,
    this.scheduledAt,
    this.commune,
    this.quartier,
    this.address,
    this.latitude,
    this.longitude,
    this.requiredSkillId,
    this.clearRequiredSkill = false,
    this.photos,
  });

  // Bornes du serveur (CONTRAT §4, Job).
  static const int titleMin = 5;
  static const int titleMax = 80;
  static const int descriptionMin = 10;
  static const int descriptionMax = 1000;
  static const int payMin = 100;
  static const int payMax = 1000000;
  static const int durationMin = 15;
  static const int durationMax = 1440;
  static const int workersMin = 1;
  static const int workersMax = 20;
  static const int quartierMin = 2;
  static const int quartierMax = 80;
  static const int addressMax = 200;
  static const int maxPhotos = 4;
  static const int maxDaysAhead = 60;

  final String? title;
  final int? jobTypeId;

  /// Modification : retirer le type du catalogue (« Autre : écrire mon
  /// bara ») ; `job_type_id: null` est alors envoyé.
  final bool clearJobType;
  final int? categoryId;
  final String? description;
  final int? payAmount;
  final PayUnit? payUnit;
  final int? durationMinutes;
  final int? workersNeeded;
  final DateTime? scheduledAt;
  final Commune? commune;
  final String? quartier;

  /// Chaîne vide = effacer l'adresse (modification).
  final String? address;
  final double? latitude;
  final double? longitude;
  final int? requiredSkillId;

  /// Modification : retirer la compétence exigée.
  final bool clearRequiredSkill;

  /// Clés renvoyées par `POST /jobs/photos`.
  final List<String>? photos;

  bool get isEmpty =>
      title == null &&
      jobTypeId == null &&
      !clearJobType &&
      categoryId == null &&
      description == null &&
      payAmount == null &&
      payUnit == null &&
      durationMinutes == null &&
      workersNeeded == null &&
      scheduledAt == null &&
      commune == null &&
      quartier == null &&
      address == null &&
      latitude == null &&
      longitude == null &&
      requiredSkillId == null &&
      !clearRequiredSkill &&
      photos == null;

  /// Vérifie les bornes des champs RENSEIGNÉS ; avec [creating], exige en
  /// plus tous les champs obligatoires. Renvoie le premier message d'erreur.
  String? validate({required bool creating, DateTime? now}) {
    if (creating) {
      if (title == null || title!.trim().isEmpty) return 'Dites quel bara vous proposez.';
      if (categoryId == null) return 'Choisissez une catégorie.';
      if (description == null) return 'Décrivez le travail à faire.';
      if (payAmount == null) return 'Indiquez le montant proposé.';
      if (payUnit == null) return 'Précisez l\'unité du montant.';
      if (durationMinutes == null) return 'Indiquez la durée prévue.';
      if (workersNeeded == null) return 'Indiquez le nombre de personnes.';
      if (scheduledAt == null) return 'Choisissez la date et l\'heure.';
      if (commune == null) return 'Choisissez la commune.';
      if (quartier == null) return 'Indiquez le quartier.';
      if (latitude == null || longitude == null) {
        return 'Placez le lieu du bara sur la carte.';
      }
    }
    if (title != null) {
      final n = title!.trim().length;
      if (n < titleMin || n > titleMax) {
        return 'L\'intitulé doit compter entre $titleMin et $titleMax caractères.';
      }
    }
    if (description != null) {
      final n = description!.trim().length;
      if (n < descriptionMin || n > descriptionMax) {
        return 'La description doit compter entre $descriptionMin et '
            '$descriptionMax caractères.';
      }
    }
    if (payAmount != null && (payAmount! < payMin || payAmount! > payMax)) {
      return 'Le montant doit être compris entre 100 et 1 000 000 FCFA.';
    }
    if (durationMinutes != null &&
        (durationMinutes! < durationMin || durationMinutes! > durationMax)) {
      return 'La durée doit être comprise entre 15 minutes et 24 heures.';
    }
    if (workersNeeded != null &&
        (workersNeeded! < workersMin || workersNeeded! > workersMax)) {
      return 'Le nombre de personnes doit être compris entre 1 et 20.';
    }
    if (scheduledAt != null) {
      final current = now ?? DateTime.now();
      if (!scheduledAt!.isAfter(current)) {
        return 'Choisissez une date et une heure à venir.';
      }
      if (scheduledAt!.isAfter(current.add(const Duration(days: maxDaysAhead)))) {
        return 'Le bara doit avoir lieu dans les 60 jours.';
      }
    }
    if (quartier != null) {
      final n = quartier!.trim().length;
      if (n < quartierMin || n > quartierMax) {
        return 'Le quartier doit compter entre $quartierMin et $quartierMax caractères.';
      }
    }
    if (address != null && address!.trim().length > addressMax) {
      return 'L\'adresse ne doit pas dépasser $addressMax caractères.';
    }
    if (photos != null && photos!.length > maxPhotos) {
      return '$maxPhotos photos au plus par bara.';
    }
    return null;
  }

  @override
  List<Object?> get props => [
        title, jobTypeId, clearJobType, categoryId, description, payAmount, payUnit,
        durationMinutes, workersNeeded, scheduledAt, commune, quartier,
        address, latitude, longitude, requiredSkillId, clearRequiredSkill,
        photos,
      ];
}
