import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/review.dart';
import '../../domain/usecases/review_usecases.dart';
import '../providers/review_providers.dart';

/// Les avis que je dois encore donner (rappel de l'accueil).
final pendingReviewsProvider = FutureProvider<List<PendingReview>>((ref) async {
  final result =
      await ref.watch(getPendingReviewsUseCaseProvider).call(const NoParams());
  return result.match((failure) => throw failure, (list) => list);
});

/// Avis reçus par un membre, paginés (profil public).
class ProfileReviewsController
    extends AutoDisposeFamilyAsyncNotifier<PagedState<Review>, int> {
  Future<Either<Failure, Paged<Review>>> _fetch(int page) {
    return ref
        .read(getProfileReviewsUseCaseProvider)
        .call(ProfileReviewsParams(arg, page: page));
  }

  @override
  Future<PagedState<Review>> build(int arg) => loadFirstPage(_fetch);

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    state = AsyncData(await loadNextPage(current, _fetch));
  }
}

final profileReviewsControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ProfileReviewsController, PagedState<Review>, int>(
  ProfileReviewsController.new,
);
