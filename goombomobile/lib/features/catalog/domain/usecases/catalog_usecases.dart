import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/catalog.dart';
import '../repositories/catalog_repository.dart';

class GetCategoriesUseCase implements UseCase<List<JobCategory>, NoParams> {
  const GetCategoriesUseCase(this._repository);
  final CatalogRepository _repository;

  @override
  Future<Either<Failure, List<JobCategory>>> call(NoParams params) =>
      _repository.getCategories();
}

class GetJobTypesUseCase implements UseCase<List<JobType>, NoParams> {
  const GetJobTypesUseCase(this._repository);
  final CatalogRepository _repository;

  @override
  Future<Either<Failure, List<JobType>>> call(NoParams params) =>
      _repository.getJobTypes();
}

class GetSkillsUseCase implements UseCase<List<Skill>, NoParams> {
  const GetSkillsUseCase(this._repository);
  final CatalogRepository _repository;

  @override
  Future<Either<Failure, List<Skill>>> call(NoParams params) =>
      _repository.getSkills();
}

class GetCommunesUseCase implements UseCase<List<CommuneRef>, NoParams> {
  const GetCommunesUseCase(this._repository);
  final CatalogRepository _repository;

  @override
  Future<Either<Failure, List<CommuneRef>>> call(NoParams params) =>
      _repository.getCommunes();
}
