import 'package:dio/dio.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';
import '../models/job_model.dart';

abstract interface class JobRemoteDataSource {
  Future<List<JobSummary>> nearby({
    required GeoPoint from,
    int radiusKm = 5,
    int? categoryId,
  });
  Future<Paged<JobSummary>> search({
    required JobFilter filter,
    GeoPoint? from,
    int page = 1,
  });
  Future<Paged<JobSummary>> mine({JobStatus? status, int page = 1});
  Future<UploadedPhoto> uploadPhoto(String filePath);
  Future<JobDetail> create(JobDraft draft);
  Future<JobDetail> get(int id, {GeoPoint? from});
  Future<JobDetail> update(int id, JobDraft changes);
  Future<JobDetail> cancel(int id, String reason);
  Future<JobDetail> start(int id);
  Future<JobDetail> complete(int id);
  Future<Candidate> apply(int id, {GeoPoint? from});
  Future<Candidate> withdraw(int id);
  Future<List<CandidateCard>> candidates(int id);
  Future<CandidateCard> release(int id, int candidateId);
  Future<Paged<MyCandidate>> myCandidates({CandidateStatus? status, int page = 1});
}

class JobRemoteDataSourceImpl implements JobRemoteDataSource {
  JobRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Map<String, dynamic> _position(GeoPoint? from) => {
        if (from != null) 'lat': from.latitude,
        if (from != null) 'lng': from.longitude,
      };

  @override
  Future<List<JobSummary>> nearby({
    required GeoPoint from,
    int radiusKm = 5,
    int? categoryId,
  }) =>
      _run(() async {
        final response = await _dio.get(
          ApiEndpoints.jobsNearby,
          queryParameters: {
            ..._position(from),
            'radius_km': radiusKm,
            if (categoryId != null) 'category_id': categoryId,
          },
        );
        return JobModel.summaries(response.data);
      });

  @override
  Future<Paged<JobSummary>> search({
    required JobFilter filter,
    GeoPoint? from,
    int page = 1,
  }) =>
      _run(() async {
        final response = await _dio.get(
          ApiEndpoints.jobs,
          queryParameters: {
            ...JobModel.filterToQuery(filter),
            ..._position(from),
            'page': page,
            'size': AppConstants.defaultPageSize,
          },
        );
        return Paged.fromJson(response.data, JobModel.summary);
      });

  @override
  Future<Paged<JobSummary>> mine({JobStatus? status, int page = 1}) =>
      _run(() async {
        final response = await _dio.get(
          ApiEndpoints.myJobs,
          queryParameters: {
            if (status != null) 'status': status.apiValue,
            'page': page,
            'size': AppConstants.defaultPageSize,
          },
        );
        return Paged.fromJson(response.data, JobModel.summary);
      });

  @override
  Future<UploadedPhoto> uploadPhoto(String filePath) => _run(() async {
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath),
        });
        final response = await _dio.post(
          ApiEndpoints.jobPhotos,
          data: form,
          options: Options(
            sendTimeout: AppEnvironment.uploadTimeout,
            receiveTimeout: AppEnvironment.uploadTimeout,
          ),
        );
        return JobModel.photo(response.data);
      });

  @override
  Future<JobDetail> create(JobDraft draft) => _run(() async {
        final response =
            await _dio.post(ApiEndpoints.jobs, data: JobModel.draftToJson(draft));
        return JobModel.detail(response.data);
      });

  @override
  Future<JobDetail> get(int id, {GeoPoint? from}) => _run(() async {
        final response = await _dio.get(
          ApiEndpoints.job(id),
          queryParameters: _position(from),
        );
        return JobModel.detail(response.data);
      });

  @override
  Future<JobDetail> update(int id, JobDraft changes) => _run(() async {
        final response = await _dio.patch(
          ApiEndpoints.job(id),
          data: JobModel.draftToJson(changes),
        );
        return JobModel.detail(response.data);
      });

  @override
  Future<JobDetail> cancel(int id, String reason) => _run(() async {
        final response =
            await _dio.post(ApiEndpoints.cancelJob(id), data: {'reason': reason});
        return JobModel.detail(response.data);
      });

  @override
  Future<JobDetail> start(int id) => _run(() async {
        final response = await _dio.post(ApiEndpoints.startJob(id));
        return JobModel.detail(response.data);
      });

  @override
  Future<JobDetail> complete(int id) => _run(() async {
        final response = await _dio.post(ApiEndpoints.completeJob(id));
        return JobModel.detail(response.data);
      });

  @override
  Future<Candidate> apply(int id, {GeoPoint? from}) => _run(() async {
        final response = await _dio.post(
          ApiEndpoints.applyJob(id),
          data: {
            if (from != null) 'latitude': from.latitude,
            if (from != null) 'longitude': from.longitude,
          },
        );
        return JobModel.candidate(response.data);
      });

  @override
  Future<Candidate> withdraw(int id) => _run(() async {
        final response = await _dio.post(ApiEndpoints.withdrawJob(id));
        return JobModel.candidate(response.data);
      });

  @override
  Future<List<CandidateCard>> candidates(int id) => _run(() async {
        final response = await _dio.get(ApiEndpoints.jobCandidates(id));
        return [
          for (final e in (response.data as List? ?? const []))
            JobModel.candidateCard(e),
        ];
      });

  @override
  Future<CandidateCard> release(int id, int candidateId) => _run(() async {
        final response = await _dio.post(
          ApiEndpoints.releaseCandidate(id),
          data: {'candidate_id': candidateId},
        );
        return JobModel.candidateCard(response.data);
      });

  @override
  Future<Paged<MyCandidate>> myCandidates({
    CandidateStatus? status,
    int page = 1,
  }) =>
      _run(() async {
        final response = await _dio.get(
          ApiEndpoints.myCandidates,
          queryParameters: {
            if (status != null) 'status': status.apiValue,
            'page': page,
            'size': AppConstants.defaultPageSize,
          },
        );
        return Paged.fromJson(response.data, JobModel.myCandidate);
      });
}
