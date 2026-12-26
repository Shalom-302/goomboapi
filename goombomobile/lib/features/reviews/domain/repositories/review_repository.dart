import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/paged.dart';
import '../entities/review.dart';

abstract interface class ReviewRepository {
  Future<Either<Failure, Review>> create(ReviewDraft draft);
  Future<Either<Failure, List<PendingReview>>> pending();
  Future<Either<Failure, Paged<Review>>> ofProfile(int userId, {int page = 1});
}
