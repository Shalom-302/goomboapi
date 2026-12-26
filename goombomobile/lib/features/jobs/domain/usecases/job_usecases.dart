import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../entities/job.dart';
import '../entities/job_draft.dart';
import '../repositories/job_repository.dart';

class GetNearbyJobsUseCase implements UseCase<List<JobSummary>, NearbyJobsParams> {
  const GetNearbyJobsUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, List<JobSummary>>> call(NearbyJobsParams params) =>
      _repository.nearby(
        from: params.from,
        radiusKm: params.radiusKm,
        categoryId: params.categoryId,
      );
}

class NearbyJobsParams extends Equatable {
  const NearbyJobsParams({required this.from, this.radiusKm = 5, this.categoryId});

  final GeoPoint from;
  final int radiusKm;
  final int? categoryId;

  @override
  List<Object?> get props => [from, radiusKm, categoryId];
}

class SearchJobsUseCase implements UseCase<Paged<JobSummary>, SearchJobsParams> {
  const SearchJobsUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, Paged<JobSummary>>> call(SearchJobsParams params) =>
      _repository.search(filter: params.filter, from: params.from, page: params.page);
}

class SearchJobsParams extends Equatable {
  const SearchJobsParams({required this.filter, this.from, this.page = 1});

  final JobFilter filter;
  final GeoPoint? from;
  final int page;

  @override
  List<Object?> get props => [filter, from, page];
}

class GetMyJobsUseCase implements UseCase<Paged<JobSummary>, MyJobsParams> {
  const GetMyJobsUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, Paged<JobSummary>>> call(MyJobsParams params) =>
      _repository.mine(status: params.status, page: params.page);
}

class MyJobsParams extends Equatable {
  const MyJobsParams({this.status, this.page = 1});

  final JobStatus? status;
  final int page;

  @override
  List<Object?> get props => [status, page];
}

class UploadJobPhotoUseCase implements UseCase<UploadedPhoto, String> {
  const UploadJobPhotoUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, UploadedPhoto>> call(String params) =>
      _repository.uploadPhoto(params);
}

/// Publier un bara : les bornes du serveur sont vérifiées avant l'envoi.
class CreateJobUseCase implements UseCase<JobDetail, JobDraft> {
  const CreateJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(JobDraft params) async {
    final error = params.validate(creating: true);
    if (error != null) return Left(ValidationFailure(error));
    return _repository.create(params);
  }
}

class GetJobUseCase implements UseCase<JobDetail, GetJobParams> {
  const GetJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(GetJobParams params) =>
      _repository.get(params.id, from: params.from);
}

class GetJobParams extends Equatable {
  const GetJobParams(this.id, {this.from});

  final int id;
  final GeoPoint? from;

  @override
  List<Object?> get props => [id, from];
}

class UpdateJobUseCase implements UseCase<JobDetail, UpdateJobParams> {
  const UpdateJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(UpdateJobParams params) async {
    if (params.changes.isEmpty) {
      return const Left(ValidationFailure('Aucune modification à enregistrer.'));
    }
    final error = params.changes.validate(creating: false);
    if (error != null) return Left(ValidationFailure(error));
    return _repository.update(params.id, params.changes);
  }
}

class UpdateJobParams extends Equatable {
  const UpdateJobParams(this.id, this.changes);

  final int id;
  final JobDraft changes;

  @override
  List<Object?> get props => [id, changes];
}

class CancelJobUseCase implements UseCase<JobDetail, CancelJobParams> {
  const CancelJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(CancelJobParams params) async {
    final n = params.reason.trim().length;
    if (n < 5 || n > 300) {
      return const Left(
        ValidationFailure('Donnez le motif de l\'annulation (5 à 300 caractères).'),
      );
    }
    return _repository.cancel(params.id, params.reason.trim());
  }
}

class CancelJobParams extends Equatable {
  const CancelJobParams(this.id, this.reason);

  final int id;
  final String reason;

  @override
  List<Object?> get props => [id, reason];
}

class StartJobUseCase implements UseCase<JobDetail, int> {
  const StartJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(int params) => _repository.start(params);
}

class CompleteJobUseCase implements UseCase<JobDetail, int> {
  const CompleteJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, JobDetail>> call(int params) =>
      _repository.complete(params);
}

/// « J'accepte ce bara ».
class ApplyJobUseCase implements UseCase<Candidate, ApplyJobParams> {
  const ApplyJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, Candidate>> call(ApplyJobParams params) =>
      _repository.apply(params.id, from: params.from);
}

class ApplyJobParams extends Equatable {
  const ApplyJobParams(this.id, {this.from});

  final int id;
  final GeoPoint? from;

  @override
  List<Object?> get props => [id, from];
}

class WithdrawJobUseCase implements UseCase<Candidate, int> {
  const WithdrawJobUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, Candidate>> call(int params) =>
      _repository.withdraw(params);
}

class GetJobCandidatesUseCase implements UseCase<List<CandidateCard>, int> {
  const GetJobCandidatesUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, List<CandidateCard>>> call(int params) =>
      _repository.candidates(params);
}

class ReleaseCandidateUseCase implements UseCase<CandidateCard, ReleaseCandidateParams> {
  const ReleaseCandidateUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, CandidateCard>> call(ReleaseCandidateParams params) =>
      _repository.release(params.jobId, params.candidateId);
}

class ReleaseCandidateParams extends Equatable {
  const ReleaseCandidateParams(this.jobId, this.candidateId);

  final int jobId;
  final int candidateId;

  @override
  List<Object?> get props => [jobId, candidateId];
}

class GetMyCandidatesUseCase implements UseCase<Paged<MyCandidate>, MyCandidatesParams> {
  const GetMyCandidatesUseCase(this._repository);
  final JobRepository _repository;

  @override
  Future<Either<Failure, Paged<MyCandidate>>> call(MyCandidatesParams params) =>
      _repository.myCandidates(status: params.status, page: params.page);
}

class MyCandidatesParams extends Equatable {
  const MyCandidatesParams({this.status, this.page = 1});

  final CandidateStatus? status;
  final int page;

  @override
  List<Object?> get props => [status, page];
}
