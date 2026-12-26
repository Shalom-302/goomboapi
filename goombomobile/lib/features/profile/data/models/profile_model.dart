import '../../../../core/utils/api_date.dart';
import '../../../catalog/data/models/catalog_models.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../domain/entities/profile.dart';

/// Lecture / écriture JSON des profils (MyProfile, PublicProfile).
class ProfileModel {
  const ProfileModel._();

  static Profile fromJson(dynamic json) {
    final m = (json as Map).cast<String, dynamic>();
    return Profile(
      id: (m['id'] as num).toInt(),
      fullName: m['full_name'] as String? ?? '',
      phone: m['phone'] as String?,
      photoUrl: m['photo_url'] as String?,
      commune: Commune.fromApi(m['commune'] as String?),
      quartier: m['quartier'] as String?,
      bio: m['bio'] as String?,
      skills: CatalogModels.list(m['skills'], CatalogModels.skill),
      memberSince: parseApiDate(m['member_since']),
      jobsPublished: (m['jobs_published'] as num?)?.toInt() ?? 0,
      candidaturesAccepted: (m['candidatures_accepted'] as num?)?.toInt() ?? 0,
      ratingAvg: (m['rating_avg'] as num?)?.toDouble(),
      ratingCount: (m['rating_count'] as num?)?.toInt() ?? 0,
      jobsDone: (m['jobs_done'] as num?)?.toInt() ?? 0,
      isAvailable: m['is_available'] as bool? ?? false,
    );
  }

  static Map<String, dynamic> updateToJson(ProfileUpdate update) => {
        'full_name': update.fullName.trim(),
        'commune': update.commune?.apiValue,
        'quartier': _blankToNull(update.quartier),
        'bio': _blankToNull(update.bio),
        'skill_ids': update.skillIds.toSet().toList(),
      };

  static String? _blankToNull(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
