import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/job_mock_datasource.dart';
import '../../data/datasources/job_remote_datasource.dart';
import '../../data/repositories/job_repository_impl.dart';
import '../../domain/repositories/job_repository.dart';
import '../../domain/usecases/job_usecases.dart';

final jobRemoteDataSourceProvider = Provider<JobRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return JobMockDataSource();
  return JobRemoteDataSourceImpl(ref.watch(dioProvider));
});

final jobRepositoryProvider = Provider<JobRepository>((ref) {
  return JobRepositoryImpl(ref.watch(jobRemoteDataSourceProvider));
});

final getNearbyJobsUseCaseProvider = Provider<GetNearbyJobsUseCase>(
  (ref) => GetNearbyJobsUseCase(ref.watch(jobRepositoryProvider)),
);
final searchJobsUseCaseProvider = Provider<SearchJobsUseCase>(
  (ref) => SearchJobsUseCase(ref.watch(jobRepositoryProvider)),
);
final getMyJobsUseCaseProvider = Provider<GetMyJobsUseCase>(
  (ref) => GetMyJobsUseCase(ref.watch(jobRepositoryProvider)),
);
final uploadJobPhotoUseCaseProvider = Provider<UploadJobPhotoUseCase>(
  (ref) => UploadJobPhotoUseCase(ref.watch(jobRepositoryProvider)),
);
final createJobUseCaseProvider = Provider<CreateJobUseCase>(
  (ref) => CreateJobUseCase(ref.watch(jobRepositoryProvider)),
);
final getJobUseCaseProvider = Provider<GetJobUseCase>(
  (ref) => GetJobUseCase(ref.watch(jobRepositoryProvider)),
);
final updateJobUseCaseProvider = Provider<UpdateJobUseCase>(
  (ref) => UpdateJobUseCase(ref.watch(jobRepositoryProvider)),
);
final cancelJobUseCaseProvider = Provider<CancelJobUseCase>(
  (ref) => CancelJobUseCase(ref.watch(jobRepositoryProvider)),
);
final startJobUseCaseProvider = Provider<StartJobUseCase>(
  (ref) => StartJobUseCase(ref.watch(jobRepositoryProvider)),
);
final completeJobUseCaseProvider = Provider<CompleteJobUseCase>(
  (ref) => CompleteJobUseCase(ref.watch(jobRepositoryProvider)),
);
final applyJobUseCaseProvider = Provider<ApplyJobUseCase>(
  (ref) => ApplyJobUseCase(ref.watch(jobRepositoryProvider)),
);
final withdrawJobUseCaseProvider = Provider<WithdrawJobUseCase>(
  (ref) => WithdrawJobUseCase(ref.watch(jobRepositoryProvider)),
);
final getJobCandidatesUseCaseProvider = Provider<GetJobCandidatesUseCase>(
  (ref) => GetJobCandidatesUseCase(ref.watch(jobRepositoryProvider)),
);
final releaseCandidateUseCaseProvider = Provider<ReleaseCandidateUseCase>(
  (ref) => ReleaseCandidateUseCase(ref.watch(jobRepositoryProvider)),
);
final getMyCandidatesUseCaseProvider = Provider<GetMyCandidatesUseCase>(
  (ref) => GetMyCandidatesUseCase(ref.watch(jobRepositoryProvider)),
);
