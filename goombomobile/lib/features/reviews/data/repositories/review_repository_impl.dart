import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/review.dart';
import '../../domain/repositories/review_repository.dart';
import '../datasources/review_remote_datasource.dart';

class ReviewRepositoryImpl implements ReviewRepository {
  ReviewRepositoryImpl(this._remote);

  final ReviewRemoteDataSource _remote;

  @override
  Future<Either<Failure, Review>> create(ReviewDraft draft) =>
      guardRepository(() => _remote.create(draft));

  @override
  Future<Either<Failure, List<PendingReview>>> pending() =>
      guardRepository(_remote.pending);

  @override
  Future<Either<Failure, Paged<Review>>> ofProfile(int userId, {int page = 1}) =>
      guardRepository(() => _remote.ofProfile(userId, page: page));
}
