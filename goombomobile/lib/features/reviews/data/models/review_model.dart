import '../../../../core/utils/api_date.dart';
import '../../domain/entities/review.dart';

/// Lecture / écriture JSON des avis (Review, PendingReview).
class ReviewModel {
  const ReviewModel._();

  static Map<String, dynamic> _map(dynamic json) =>
      (json as Map).cast<String, dynamic>();

  static ReviewParty party(dynamic json) {
    final m = _map(json);
    return ReviewParty(
      id: (m['id'] as num).toInt(),
      fullName: m['full_name'] as String? ?? '',
      photoUrl: m['photo_url'] as String?,
    );
  }

  static Review fromJson(dynamic json) {
    final m = _map(json);
    return Review(
      id: (m['id'] as num).toInt(),
      jobId: (m['job_id'] as num?)?.toInt() ?? 0,
      jobTitle: m['job_title'] as String? ?? '',
      author: party(m['author']),
      targetId: (m['target_id'] as num?)?.toInt() ?? 0,
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      issues: [
        for (final raw in (m['issues'] as List? ?? const []))
          if (ReviewIssue.fromApi(raw as String?) case final issue?) issue,
      ],
      comment: m['comment'] as String?,
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
    );
  }

  static PendingReview pendingFromJson(dynamic json) {
    final m = _map(json);
    final job = _map(m['job']);
    return PendingReview(
      jobId: (job['id'] as num).toInt(),
      jobTitle: job['title'] as String? ?? '',
      completedAt: parseApiDate(job['completed_at']),
      target: party(m['target']),
      targetIsOwner: m['target_is_owner'] as bool? ?? false,
    );
  }

  static List<PendingReview> pendingList(dynamic json) =>
      [for (final e in (json as List? ?? const [])) pendingFromJson(e)];

  static Map<String, dynamic> draftToJson(ReviewDraft draft) {
    final comment = draft.comment?.trim() ?? '';
    return {
      'target_id': draft.targetId,
      'rating': draft.rating,
      'issues': [for (final i in draft.issues.toSet()) i.apiValue],
      if (comment.isNotEmpty) 'comment': comment,
    };
  }
}
