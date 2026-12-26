import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/availability_mock_datasource.dart';
import '../../data/datasources/availability_remote_datasource.dart';
import '../../data/repositories/availability_repository_impl.dart';
import '../../domain/repositories/availability_repository.dart';
import '../../domain/usecases/availability_usecases.dart';

final availabilityRemoteDataSourceProvider =
    Provider<AvailabilityRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return AvailabilityMockDataSource();
  return AvailabilityRemoteDataSourceImpl(ref.watch(dioProvider));
});

final availabilityRepositoryProvider = Provider<AvailabilityRepository>((ref) {
  return AvailabilityRepositoryImpl(ref.watch(availabilityRemoteDataSourceProvider));
});

final getMyAvailabilityUseCaseProvider = Provider<GetMyAvailabilityUseCase>((ref) {
  return GetMyAvailabilityUseCase(ref.watch(availabilityRepositoryProvider));
});

final activateAvailabilityUseCaseProvider =
    Provider<ActivateAvailabilityUseCase>((ref) {
  return ActivateAvailabilityUseCase(ref.watch(availabilityRepositoryProvider));
});

final deactivateAvailabilityUseCaseProvider =
    Provider<DeactivateAvailabilityUseCase>((ref) {
  return DeactivateAvailabilityUseCase(ref.watch(availabilityRepositoryProvider));
});

final getAvailabilityZonesUseCaseProvider =
    Provider<GetAvailabilityZonesUseCase>((ref) {
  return GetAvailabilityZonesUseCase(ref.watch(availabilityRepositoryProvider));
});
