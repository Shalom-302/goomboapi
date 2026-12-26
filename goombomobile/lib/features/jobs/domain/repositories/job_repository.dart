import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../entities/job.dart';
import '../entities/job_draft.dart';

/// Les bara : recherche, publication, cycle de vie, équipe.
abstract interface class JobRepository {
  Future<Either<Failure, List<JobSummary>>> nearby({
    required GeoPoint from,
    int radiusKm = 5,
    int? categoryId,
  });

  Future<Either<Failure, Paged<JobSummary>>> search({
    required JobFilter filter,
    GeoPoint? from,
    int page = 1,
  });

  Future<Either<Failure, Paged<JobSummary>>> mine({JobStatus? status, int page = 1});

  Future<Either<Failure, UploadedPhoto>> uploadPhoto(String filePath);

  Future<Either<Failure, JobDetail>> create(JobDraft draft);

  Future<Either<Failure, JobDetail>> get(int id, {GeoPoint? from});

  Future<Either<Failure, JobDetail>> update(int id, JobDraft changes);

  Future<Either<Failure, JobDetail>> cancel(int id, String reason);

  Future<Either<Failure, JobDetail>> start(int id);

  Future<Either<Failure, JobDetail>> complete(int id);

  Future<Either<Failure, Candidate>> apply(int id, {GeoPoint? from});

  Future<Either<Failure, Candidate>> withdraw(int id);

  Future<Either<Failure, List<CandidateCard>>> candidates(int id);

  Future<Either<Failure, CandidateCard>> release(int id, int candidateId);

  Future<Either<Failure, Paged<MyCandidate>>> myCandidates({
    CandidateStatus? status,
    int page = 1,
  });
}
