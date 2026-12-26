import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/paged.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/review.dart';
import 'review_remote_datasource.dart';

class ReviewMockDataSource implements ReviewRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<Review> create(ReviewDraft draft) async {
    await _store.wait();
    return _store.createReview(
      _store.me,
      jobId: draft.jobId,
      targetId: draft.targetId,
      rating: draft.rating,
      issues: draft.issues,
      comment: draft.comment,
    );
  }

  @override
  Future<List<PendingReview>> pending() async {
    await _store.wait();
    return _store.pendingReviews(_store.me);
  }

  @override
  Future<Paged<Review>> ofProfile(int userId, {int page = 1}) async {
    await _store.wait();
    _store.publicProfile(userId);
    return _store.reviewsOf(userId, page: page, size: AppConstants.defaultPageSize);
  }
}
