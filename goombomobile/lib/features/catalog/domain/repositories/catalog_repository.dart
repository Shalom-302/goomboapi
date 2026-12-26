import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/catalog.dart';

/// Référentiels : catégories, catalogue des bara, compétences, communes.
abstract interface class CatalogRepository {
  Future<Either<Failure, List<JobCategory>>> getCategories();
  Future<Either<Failure, List<JobType>>> getJobTypes();
  Future<Either<Failure, List<Skill>>> getSkills();
  Future<Either<Failure, List<CommuneRef>>> getCommunes();
}
