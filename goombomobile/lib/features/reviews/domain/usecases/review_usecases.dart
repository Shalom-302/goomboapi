import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../entities/review.dart';
import '../repositories/review_repository.dart';

class CreateReviewUseCase implements UseCase<Review, ReviewDraft> {
  const CreateReviewUseCase(this._repository);
  final ReviewRepository _repository;

  @override
  Future<Either<Failure, Review>> call(ReviewDraft params) async {
    final error = params.validate();
    if (error != null) return Left(ValidationFailure(error));
    return _repository.create(params);
  }
}

class GetPendingReviewsUseCase implements UseCase<List<PendingReview>, NoParams> {
  const GetPendingReviewsUseCase(this._repository);
  final ReviewRepository _repository;

  @override
  Future<Either<Failure, List<PendingReview>>> call(NoParams params) =>
      _repository.pending();
}

class GetProfileReviewsUseCase
    implements UseCase<Paged<Review>, ProfileReviewsParams> {
  const GetProfileReviewsUseCase(this._repository);
  final ReviewRepository _repository;

  @override
  Future<Either<Failure, Paged<Review>>> call(ProfileReviewsParams params) =>
      _repository.ofProfile(params.userId, page: params.page);
}

class ProfileReviewsParams extends Equatable {
  const ProfileReviewsParams(this.userId, {this.page = 1});

  final int userId;
  final int page;

  @override
  List<Object?> get props => [userId, page];
}
