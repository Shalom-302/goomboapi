import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/review_mock_datasource.dart';
import '../../data/datasources/review_remote_datasource.dart';
import '../../data/repositories/review_repository_impl.dart';
import '../../domain/repositories/review_repository.dart';
import '../../domain/usecases/review_usecases.dart';

final reviewRemoteDataSourceProvider = Provider<ReviewRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return ReviewMockDataSource();
  return ReviewRemoteDataSourceImpl(ref.watch(dioProvider));
});

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepositoryImpl(ref.watch(reviewRemoteDataSourceProvider));
});

final createReviewUseCaseProvider = Provider<CreateReviewUseCase>((ref) {
  return CreateReviewUseCase(ref.watch(reviewRepositoryProvider));
});

final getPendingReviewsUseCaseProvider = Provider<GetPendingReviewsUseCase>((ref) {
  return GetPendingReviewsUseCase(ref.watch(reviewRepositoryProvider));
});

final getProfileReviewsUseCaseProvider = Provider<GetProfileReviewsUseCase>((ref) {
  return GetProfileReviewsUseCase(ref.watch(reviewRepositoryProvider));
});
