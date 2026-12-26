import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/catalog.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../datasources/catalog_remote_datasource.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  CatalogRepositoryImpl(this._remote);

  final CatalogRemoteDataSource _remote;

  @override
  Future<Either<Failure, List<JobCategory>>> getCategories() =>
      guardRepository(_remote.getCategories);

  @override
  Future<Either<Failure, List<JobType>>> getJobTypes() =>
      guardRepository(_remote.getJobTypes);

  @override
  Future<Either<Failure, List<Skill>>> getSkills() =>
      guardRepository(_remote.getSkills);

  @override
  Future<Either<Failure, List<CommuneRef>>> getCommunes() =>
      guardRepository(_remote.getCommunes);
}
