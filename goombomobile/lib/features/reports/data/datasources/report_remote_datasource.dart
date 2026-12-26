import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/report.dart';
import '../models/report_model.dart';

abstract interface class ReportRemoteDataSource {
  Future<Report> create(ReportDraft draft);
}

class ReportRemoteDataSourceImpl implements ReportRemoteDataSource {
  ReportRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Report> create(ReportDraft draft) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.reports,
        data: ReportModel.draftToJson(draft),
      );
      return ReportModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
