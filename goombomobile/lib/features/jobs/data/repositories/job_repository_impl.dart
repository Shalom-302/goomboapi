import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';
import '../../domain/repositories/job_repository.dart';
import '../datasources/job_remote_datasource.dart';

class JobRepositoryImpl implements JobRepository {
  JobRepositoryImpl(this._remote);

  final JobRemoteDataSource _remote;

  @override
  Future<Either<Failure, List<JobSummary>>> nearby({
    required GeoPoint from,
    int radiusKm = 5,
    int? categoryId,
  }) =>
      guardRepository(
        () => _remote.nearby(from: from, radiusKm: radiusKm, categoryId: categoryId),
      );

  @override
  Future<Either<Failure, Paged<JobSummary>>> search({
    required JobFilter filter,
    GeoPoint? from,
    int page = 1,
  }) =>
      guardRepository(() => _remote.search(filter: filter, from: from, page: page));

  @override
  Future<Either<Failure, Paged<JobSummary>>> mine({JobStatus? status, int page = 1}) =>
      guardRepository(() => _remote.mine(status: status, page: page));

  @override
  Future<Either<Failure, UploadedPhoto>> uploadPhoto(String filePath) =>
      guardRepository(() => _remote.uploadPhoto(filePath));

  @override
  Future<Either<Failure, JobDetail>> create(JobDraft draft) =>
      guardRepository(() => _remote.create(draft));

  @override
  Future<Either<Failure, JobDetail>> get(int id, {GeoPoint? from}) =>
      guardRepository(() => _remote.get(id, from: from));

  @override
  Future<Either<Failure, JobDetail>> update(int id, JobDraft changes) =>
      guardRepository(() => _remote.update(id, changes));

  @override
  Future<Either<Failure, JobDetail>> cancel(int id, String reason) =>
      guardRepository(() => _remote.cancel(id, reason));

  @override
  Future<Either<Failure, JobDetail>> start(int id) =>
      guardRepository(() => _remote.start(id));

  @override
  Future<Either<Failure, JobDetail>> complete(int id) =>
      guardRepository(() => _remote.complete(id));

  @override
  Future<Either<Failure, Candidate>> apply(int id, {GeoPoint? from}) =>
      guardRepository(() => _remote.apply(id, from: from));

  @override
  Future<Either<Failure, Candidate>> withdraw(int id) =>
      guardRepository(() => _remote.withdraw(id));

  @override
  Future<Either<Failure, List<CandidateCard>>> candidates(int id) =>
      guardRepository(() => _remote.candidates(id));

  @override
  Future<Either<Failure, CandidateCard>> release(int id, int candidateId) =>
      guardRepository(() => _remote.release(id, candidateId));

  @override
  Future<Either<Failure, Paged<MyCandidate>>> myCandidates({
    CandidateStatus? status,
    int page = 1,
  }) =>
      guardRepository(() => _remote.myCandidates(status: status, page: page));
}
