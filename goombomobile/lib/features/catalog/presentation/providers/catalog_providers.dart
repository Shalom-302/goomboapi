import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/usecase/usecase.dart';
import '../../data/datasources/catalog_mock_datasource.dart';
import '../../data/datasources/catalog_remote_datasource.dart';
import '../../data/repositories/catalog_repository_impl.dart';
import '../../domain/entities/catalog.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../domain/usecases/catalog_usecases.dart';

final catalogRemoteDataSourceProvider = Provider<CatalogRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return CatalogMockDataSource();
  return CatalogRemoteDataSourceImpl(ref.watch(dioProvider));
});

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepositoryImpl(ref.watch(catalogRemoteDataSourceProvider));
});

/// Catégories actives (gardées en mémoire pour la session).
final categoriesProvider = FutureProvider<List<JobCategory>>((ref) async {
  final result = await GetCategoriesUseCase(ref.watch(catalogRepositoryProvider))
      .call(const NoParams());
  return result.match((f) => throw f, (v) => v);
});

/// Tout le catalogue des bara, en un appel.
final jobTypesProvider = FutureProvider<List<JobType>>((ref) async {
  final result = await GetJobTypesUseCase(ref.watch(catalogRepositoryProvider))
      .call(const NoParams());
  return result.match((f) => throw f, (v) => v);
});

final skillsProvider = FutureProvider<List<Skill>>((ref) async {
  final result = await GetSkillsUseCase(ref.watch(catalogRepositoryProvider))
      .call(const NoParams());
  return result.match((f) => throw f, (v) => v);
});

final communesProvider = FutureProvider<List<CommuneRef>>((ref) async {
  final result = await GetCommunesUseCase(ref.watch(catalogRepositoryProvider))
      .call(const NoParams());
  return result.match((f) => throw f, (v) => v);
});
