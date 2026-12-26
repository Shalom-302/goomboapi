import 'package:dio/dio.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/profile.dart';
import '../models/profile_model.dart';

abstract interface class ProfileRemoteDataSource {
  Future<Profile> getMine();
  Future<Profile> updateMine(ProfileUpdate update);
  Future<Profile> uploadPhoto(String filePath);
  Future<Profile> getPublic(int userId);
}

class ProfileRemoteDataSourceImpl implements ProfileRemoteDataSource {
  ProfileRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Profile> getMine() async {
    try {
      final response = await _dio.get(ApiEndpoints.myProfile);
      return ProfileModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Profile> updateMine(ProfileUpdate update) async {
    try {
      final response = await _dio.put(
        ApiEndpoints.myProfile,
        data: ProfileModel.updateToJson(update),
      );
      return ProfileModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Profile> uploadPhoto(String filePath) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath),
      });
      final response = await _dio.post(
        ApiEndpoints.myProfilePhoto,
        data: form,
        options: Options(
          sendTimeout: AppEnvironment.uploadTimeout,
          receiveTimeout: AppEnvironment.uploadTimeout,
        ),
      );
      return ProfileModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Profile> getPublic(int userId) async {
    try {
      final response = await _dio.get(ApiEndpoints.profile(userId));
      return ProfileModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
