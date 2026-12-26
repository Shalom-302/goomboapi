import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/paged.dart';
import '../../../availability/domain/entities/availability.dart';
import '../../../catalog/domain/entities/catalog.dart';
import '../../../availability/domain/usecases/availability_usecases.dart';
import '../../../availability/presentation/providers/availability_providers.dart';
import '../../../reviews/presentation/controllers/review_controllers.dart';
import '../../domain/entities/job.dart';
import '../../domain/entities/job_draft.dart';
import '../../domain/usecases/job_usecases.dart';
import '../providers/job_providers.dart';

/// Rayon des bara proches sur l'accueil : 5, 10 ou 20 km.
final homeRadiusProvider = StateProvider<int>((ref) => 5);

/// Option « Goomboistes disponibles » (zones sur la carte de l'accueil).
final homeShowZonesProvider = StateProvider<bool>((ref) => false);

/// Ce que l'accueil sait des alentours.
class NearbyState extends Equatable {
  const NearbyState({
    this.position,
    this.locationError,
    this.jobs = const [],
    this.zones,
  });

  /// `null` : position inconnue (pas encore demandée, ou refusée).
  final GeoPoint? position;

  /// Message à afficher si la position n'a pas pu être obtenue.
  final String? locationError;
  final List<JobSummary> jobs;
  final AvailabilityZones? zones;

  @override
  List<Object?> get props => [position, locationError, jobs, zones];
}

/// Bara proches de l'accueil. La position est lue sans rien demander si
/// l'autorisation existe déjà ; sinon l'écran propose le geste ([locate]).
class NearbyController extends AsyncNotifier<NearbyState> {
  GeoPoint? _position;
  bool _silentTried = false;

  @override
  Future<NearbyState> build() async {
    final radius = ref.watch(homeRadiusProvider);
    final showZones = ref.watch(homeShowZonesProvider);
    _position ??= ref.read(lastPositionProvider);
    if (_position == null && !_silentTried) {
      _silentTried = true;
      final service = ref.read(locationServiceProvider);
      if (await service.canLocateSilently()) {
        final result = await service.current();
        result.match((_) {}, _remember);
      }
    }
    return _load(radius, showZones, null);
  }

  void _remember(GeoPoint point) {
    _position = point;
    ref.read(lastPositionProvider.notifier).state = point;
  }

  Future<NearbyState> _load(int radius, bool showZones, String? error) async {
    final position = _position;
    if (position == null) return NearbyState(locationError: error);
    final jobs = await ref.read(getNearbyJobsUseCaseProvider).call(
          NearbyJobsParams(from: position, radiusKm: radius),
        );
    AvailabilityZones? zones;
    if (showZones) {
      final result = await ref.read(getAvailabilityZonesUseCaseProvider).call(
            AvailabilityZonesParams(position, radiusKm: radius),
          );
      zones = result.toNullable();
    }
    return jobs.match(
      (failure) => throw failure,
      (list) => NearbyState(position: position, jobs: list, zones: zones),
    );
  }

  /// « Utiliser ma position » : le geste qui déclenche la demande.
  Future<void> locate() async {
    state = const AsyncLoading<NearbyState>().copyWithPrevious(state);
    final result = await ref.read(locationServiceProvider).current();
    final error = result.match((f) => f.message, (p) {
      _remember(p);
      return null;
    });
    state = await AsyncValue.guard(
      () => _load(ref.read(homeRadiusProvider), ref.read(homeShowZonesProvider), error),
    );
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => _load(ref.read(homeRadiusProvider), ref.read(homeShowZonesProvider), null),
    );
  }
}

final nearbyControllerProvider =
    AsyncNotifierProvider<NearbyController, NearbyState>(NearbyController.new);

/// Critères de l'onglet Explorer.
class ExploreFilterController extends Notifier<JobFilter> {
  @override
  JobFilter build() => const JobFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setCategory(int? id) => state = id == null
      ? state.copyWith(clearCategory: true)
      : state.copyWith(categoryId: id);

  void setCommune(Commune? commune) => state = commune == null
      ? state.copyWith(clearCommune: true)
      : state.copyWith(commune: commune);

  void setPayMin(int? value) => state = value == null
      ? state.copyWith(clearPayMin: true)
      : state.copyWith(payMin: value);

  void setSort(JobSort sort) => state = state.copyWith(sort: sort);

  void replace(JobFilter filter) => state = filter;

  void reset() => state = JobFilter(sort: state.sort);
}

final exploreFilterProvider =
    NotifierProvider<ExploreFilterController, JobFilter>(ExploreFilterController.new);

/// Résultats paginés de l'onglet Explorer ; rechargés à chaque changement
/// de critère.
class ExploreController extends AsyncNotifier<PagedState<JobSummary>> {
  Future<Either<Failure, Paged<JobSummary>>> _fetch(int page) {
    return ref.read(searchJobsUseCaseProvider).call(
          SearchJobsParams(
            filter: ref.read(exploreFilterProvider),
            from: ref.read(lastPositionProvider),
            page: page,
          ),
        );
  }

  @override
  Future<PagedState<JobSummary>> build() {
    ref.watch(exploreFilterProvider);
    return loadFirstPage(_fetch);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => loadFirstPage(_fetch));
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    state = AsyncData(await loadNextPage(current, _fetch));
  }
}

final exploreControllerProvider =
    AsyncNotifierProvider<ExploreController, PagedState<JobSummary>>(
  ExploreController.new,
);

/// Filtre de statut de « Mes bara › Publiés ».
final myJobsStatusProvider = StateProvider<JobStatus?>((ref) => null);

class MyJobsController extends AsyncNotifier<PagedState<JobSummary>> {
  Future<Either<Failure, Paged<JobSummary>>> _fetch(int page) {
    return ref.read(getMyJobsUseCaseProvider).call(
          MyJobsParams(status: ref.read(myJobsStatusProvider), page: page),
        );
  }

  @override
  Future<PagedState<JobSummary>> build() {
    ref.watch(myJobsStatusProvider);
    return loadFirstPage(_fetch);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => loadFirstPage(_fetch));
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    state = AsyncData(await loadNextPage(current, _fetch));
  }
}

final myJobsControllerProvider =
    AsyncNotifierProvider<MyJobsController, PagedState<JobSummary>>(
  MyJobsController.new,
);

/// Filtre de statut de « Mes bara › Acceptés ».
final myCandidatesStatusProvider = StateProvider<CandidateStatus?>((ref) => null);

class MyCandidatesController extends AsyncNotifier<PagedState<MyCandidate>> {
  Future<Either<Failure, Paged<MyCandidate>>> _fetch(int page) {
    return ref.read(getMyCandidatesUseCaseProvider).call(
          MyCandidatesParams(
            status: ref.read(myCandidatesStatusProvider),
            page: page,
          ),
        );
  }

  @override
  Future<PagedState<MyCandidate>> build() {
    ref.watch(myCandidatesStatusProvider);
    return loadFirstPage(_fetch);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => loadFirstPage(_fetch));
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    state = AsyncData(await loadNextPage(current, _fetch));
  }
}

final myCandidatesControllerProvider =
    AsyncNotifierProvider<MyCandidatesController, PagedState<MyCandidate>>(
  MyCandidatesController.new,
);

/// Après toute écriture sur un bara, les listes qui le montrent sont relues.
void invalidateJobLists(void Function(ProviderOrFamily provider) invalidate) {
  invalidate(nearbyControllerProvider);
  invalidate(exploreControllerProvider);
  invalidate(myJobsControllerProvider);
  invalidate(myCandidatesControllerProvider);
  invalidate(pendingReviewsProvider);
}

/// La fiche d'un bara et ses gestes (accepter, se désister, démarrer,
/// terminer, annuler).
class JobDetailController extends AutoDisposeFamilyAsyncNotifier<JobDetail, int> {
  @override
  Future<JobDetail> build(int arg) => _fetch();

  Future<JobDetail> _fetch() async {
    final result = await ref.read(getJobUseCaseProvider).call(
          GetJobParams(arg, from: ref.read(lastPositionProvider)),
        );
    return result.match((failure) => throw failure, (job) => job);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetch);
  }

  Future<Either<Failure, T>> _after<T>(Either<Failure, T> result) async {
    if (result.isRight()) {
      invalidateJobLists(ref.invalidate);
      ref.invalidate(jobTeamControllerProvider(arg));
    }
    // Succès ou refus (« Trop tard… ») : la fiche a pu changer, on la relit.
    await refresh();
    return result;
  }

  /// « J'accepte ce bara ». La position sert seulement à calculer la
  /// distance ; elle n'est pas demandée si elle est inconnue.
  Future<Either<Failure, Candidate>> apply() async {
    final result = await ref.read(applyJobUseCaseProvider).call(
          ApplyJobParams(arg, from: ref.read(lastPositionProvider)),
        );
    return _after(result);
  }

  Future<Either<Failure, Candidate>> withdraw() async =>
      _after(await ref.read(withdrawJobUseCaseProvider).call(arg));

  Future<Either<Failure, JobDetail>> cancel(String reason) async =>
      _after(await ref.read(cancelJobUseCaseProvider).call(CancelJobParams(arg, reason)));

  Future<Either<Failure, JobDetail>> start() async =>
      _after(await ref.read(startJobUseCaseProvider).call(arg));

  Future<Either<Failure, JobDetail>> complete() async =>
      _after(await ref.read(completeJobUseCaseProvider).call(arg));

  Future<Either<Failure, JobDetail>> save(JobDraft changes) async =>
      _after(await ref.read(updateJobUseCaseProvider).call(UpdateJobParams(arg, changes)));
}

final jobDetailControllerProvider = AsyncNotifierProvider.autoDispose
    .family<JobDetailController, JobDetail, int>(JobDetailController.new);

/// L'équipe d'un bara, vue par le donneur.
class JobTeamController
    extends AutoDisposeFamilyAsyncNotifier<List<CandidateCard>, int> {
  @override
  Future<List<CandidateCard>> build(int arg) => _fetch();

  Future<List<CandidateCard>> _fetch() async {
    final result = await ref.read(getJobCandidatesUseCaseProvider).call(arg);
    return result.match((failure) => throw failure, (team) => team);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetch);
  }

  /// « Écarter » : la place est rouverte.
  Future<Either<Failure, CandidateCard>> release(int candidateId) async {
    final result = await ref
        .read(releaseCandidateUseCaseProvider)
        .call(ReleaseCandidateParams(arg, candidateId));
    if (result.isRight()) {
      invalidateJobLists(ref.invalidate);
      ref.invalidate(jobDetailControllerProvider(arg));
    }
    await refresh();
    return result;
  }
}

final jobTeamControllerProvider = AsyncNotifierProvider.autoDispose
    .family<JobTeamController, List<CandidateCard>, int>(JobTeamController.new);

/// Publier un bara (hors de tout écran de liste).
final publishJobProvider = Provider<Future<Either<Failure, JobDetail>> Function(JobDraft)>((ref) {
  return (draft) async {
    final result = await ref.read(createJobUseCaseProvider).call(draft);
    if (result.isRight()) invalidateJobLists(ref.invalidate);
    return result;
  };
});
