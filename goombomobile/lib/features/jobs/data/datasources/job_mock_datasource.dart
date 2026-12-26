import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';
import 'job_remote_datasource.dart';

/// Les bara du mode démonstration : les règles du serveur sont rejouées par
/// le [MockStore] (premier arrivé premier pris, cycle complet, positions
/// floutées).
class JobMockDataSource implements JobRemoteDataSource {
  final MockStore _store = MockStore.instance;

  static const int _size = AppConstants.defaultPageSize;

  @override
  Future<List<JobSummary>> nearby({
    required GeoPoint from,
    int radiusKm = 5,
    int? categoryId,
  }) async {
    await _store.wait();
    return _store.nearbyJobs(
      _store.me,
      from,
      radiusKm: radiusKm,
      categoryId: categoryId,
    );
  }

  @override
  Future<Paged<JobSummary>> search({
    required JobFilter filter,
    GeoPoint? from,
    int page = 1,
  }) async {
    await _store.wait();
    return _store.searchJobs(_store.me, filter, from: from, page: page, size: _size);
  }

  @override
  Future<Paged<JobSummary>> mine({JobStatus? status, int page = 1}) async {
    await _store.wait();
    return _store.myJobs(_store.me, status: status, page: page, size: _size);
  }

  @override
  Future<UploadedPhoto> uploadPhoto(String filePath) async {
    await _store.wait();
    _store.me;
    // La photo reste sur l'appareil : `file:` désigne un fichier local.
    return UploadedPhoto(key: 'file:$filePath', url: 'file:$filePath');
  }

  @override
  Future<JobDetail> create(JobDraft draft) async {
    await _store.wait();
    return _store.createJob(_store.me, draft);
  }

  @override
  Future<JobDetail> get(int id, {GeoPoint? from}) async {
    await _store.wait();
    return _store.getJob(_store.me, id, from: from);
  }

  @override
  Future<JobDetail> update(int id, JobDraft changes) async {
    await _store.wait();
    return _store.updateJob(_store.me, id, changes);
  }

  @override
  Future<JobDetail> cancel(int id, String reason) async {
    await _store.wait();
    return _store.cancelJob(_store.me, id, reason);
  }

  @override
  Future<JobDetail> start(int id) async {
    await _store.wait();
    return _store.startJob(_store.me, id);
  }

  @override
  Future<JobDetail> complete(int id) async {
    await _store.wait();
    return _store.completeJob(_store.me, id);
  }

  @override
  Future<Candidate> apply(int id, {GeoPoint? from}) async {
    await _store.wait();
    return _store.applyToJob(_store.me, id, from: from);
  }

  @override
  Future<Candidate> withdraw(int id) async {
    await _store.wait();
    return _store.withdrawFromJob(_store.me, id);
  }

  @override
  Future<List<CandidateCard>> candidates(int id) async {
    await _store.wait();
    return _store.jobCandidates(_store.me, id);
  }

  @override
  Future<CandidateCard> release(int id, int candidateId) async {
    await _store.wait();
    return _store.releaseCandidate(_store.me, id, candidateId);
  }

  @override
  Future<Paged<MyCandidate>> myCandidates({
    CandidateStatus? status,
    int page = 1,
  }) async {
    await _store.wait();
    return _store.myCandidates(_store.me, status: status, page: page, size: _size);
  }
}
