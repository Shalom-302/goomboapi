import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/catalog.dart';

/// Profil d'un membre. [phone] n'est servi que pour MON profil ;
/// [isAvailable] que pour la fiche publique (CONTRAT §5 bis).
class Profile extends Equatable {
  const Profile({
    required this.id,
    required this.fullName,
    this.phone,
    this.photoUrl,
    this.commune,
    this.quartier,
    this.bio,
    this.skills = const [],
    this.memberSince,
    this.jobsPublished = 0,
    this.candidaturesAccepted = 0,
    this.ratingAvg,
    this.ratingCount = 0,
    this.jobsDone = 0,
    this.isAvailable = false,
  });

  final int id;
  final String fullName;
  final String? phone;
  final String? photoUrl;
  final Commune? commune;
  final String? quartier;
  final String? bio;
  final List<Skill> skills;
  final DateTime? memberSince;
  final int jobsPublished;
  final int candidaturesAccepted;

  /// Note moyenne (une décimale) ; `null` tant qu'aucun avis n'a été reçu.
  final double? ratingAvg;
  final int ratingCount;

  /// Bara terminés où la personne était prise.
  final int jobsDone;
  final bool isAvailable;

  /// « Cocody, Angré 8e tranche », ou la seule partie connue.
  String get place => [
        if (commune != null) commune!.label,
        if (quartier != null && quartier!.trim().isNotEmpty) quartier!.trim(),
      ].join(', ');

  String get reputationLabel => reputationText(ratingAvg, ratingCount);

  @override
  List<Object?> get props => [
        id, fullName, phone, photoUrl, commune, quartier, bio, skills,
        memberSince, jobsPublished, candidaturesAccepted, ratingAvg,
        ratingCount, jobsDone, isAvailable,
      ];
}

/// Réputation affichée : « Nouveau » sans avis, jamais « 0 »
/// (CONTRAT §4, Review) ; sinon « 4,6 (12 avis) ».
String reputationText(double? ratingAvg, int ratingCount) {
  if (ratingAvg == null || ratingCount <= 0) return 'Nouveau';
  final avg = ratingAvg.toStringAsFixed(1).replaceAll('.', ',');
  return '$avg ($ratingCount avis)';
}

/// Champs modifiables de mon profil (`PUT /profile/me`).
class ProfileUpdate extends Equatable {
  const ProfileUpdate({
    required this.fullName,
    this.commune,
    this.quartier,
    this.bio,
    this.skillIds = const [],
  });

  static const int maxSkills = 8;

  final String fullName;
  final Commune? commune;
  final String? quartier;
  final String? bio;
  final List<int> skillIds;

  /// Message d'erreur si une borne du serveur n'est pas respectée.
  String? validate() {
    final name = fullName.trim();
    if (name.length < 2 || name.length > 40) {
      return 'Votre nom ou pseudo doit compter entre 2 et 40 caractères.';
    }
    if ((quartier?.trim().length ?? 0) > 80) {
      return 'Le quartier ne doit pas dépasser 80 caractères.';
    }
    if ((bio?.trim().length ?? 0) > 500) {
      return 'La description ne doit pas dépasser 500 caractères.';
    }
    if (skillIds.toSet().length > maxSkills) {
      return 'Choisissez $maxSkills compétences au plus.';
    }
    return null;
  }

  @override
  List<Object?> get props => [fullName, commune, quartier, bio, skillIds];
}
