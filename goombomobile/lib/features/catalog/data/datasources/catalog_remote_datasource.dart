import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/catalog.dart';
import '../models/catalog_models.dart';

abstract interface class CatalogRemoteDataSource {
  Future<List<JobCategory>> getCategories();
  Future<List<JobType>> getJobTypes();
  Future<List<Skill>> getSkills();
  Future<List<CommuneRef>> getCommunes();
}

class CatalogRemoteDataSourceImpl implements CatalogRemoteDataSource {
  CatalogRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<List<T>> _list<T>(String path, T Function(dynamic) item) async {
    try {
      final response = await _dio.get(path);
      return CatalogModels.list(response.data, item);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<List<JobCategory>> getCategories() =>
      _list(ApiEndpoints.categories, CatalogModels.category);

  @override
  Future<List<JobType>> getJobTypes() =>
      _list(ApiEndpoints.jobTypes, CatalogModels.jobType);

  @override
  Future<List<Skill>> getSkills() =>
      _list(ApiEndpoints.skills, CatalogModels.skill);

  @override
  Future<List<CommuneRef>> getCommunes() =>
      _list(ApiEndpoints.communes, CatalogModels.commune);
}
