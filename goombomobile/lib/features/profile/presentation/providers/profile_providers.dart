import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/profile_mock_datasource.dart';
import '../../data/datasources/profile_remote_datasource.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/usecases/profile_usecases.dart';

final profileRemoteDataSourceProvider = Provider<ProfileRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return ProfileMockDataSource();
  return ProfileRemoteDataSourceImpl(ref.watch(dioProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(profileRemoteDataSourceProvider));
});

final getMyProfileUseCaseProvider = Provider<GetMyProfileUseCase>((ref) {
  return GetMyProfileUseCase(ref.watch(profileRepositoryProvider));
});

final updateMyProfileUseCaseProvider = Provider<UpdateMyProfileUseCase>((ref) {
  return UpdateMyProfileUseCase(ref.watch(profileRepositoryProvider));
});

final uploadProfilePhotoUseCaseProvider = Provider<UploadProfilePhotoUseCase>((ref) {
  return UploadProfilePhotoUseCase(ref.watch(profileRepositoryProvider));
});

final getPublicProfileUseCaseProvider = Provider<GetPublicProfileUseCase>((ref) {
  return GetPublicProfileUseCase(ref.watch(profileRepositoryProvider));
});
