import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/review.dart';
import '../models/review_model.dart';

abstract interface class ReviewRemoteDataSource {
  Future<Review> create(ReviewDraft draft);
  Future<List<PendingReview>> pending();
  Future<Paged<Review>> ofProfile(int userId, {int page = 1});
}

class ReviewRemoteDataSourceImpl implements ReviewRemoteDataSource {
  ReviewRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Review> create(ReviewDraft draft) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.jobReviews(draft.jobId),
        data: ReviewModel.draftToJson(draft),
      );
      return ReviewModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<List<PendingReview>> pending() async {
    try {
      final response = await _dio.get(ApiEndpoints.pendingReviews);
      return ReviewModel.pendingList(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Paged<Review>> ofProfile(int userId, {int page = 1}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.profileReviews(userId),
        queryParameters: {'page': page, 'size': AppConstants.defaultPageSize},
      );
      return Paged.fromJson(response.data, ReviewModel.fromJson);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
