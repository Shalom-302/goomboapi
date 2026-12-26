import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/usecases/notification_usecases.dart';
import '../providers/notification_providers.dart';

/// Nombre de notifications non lues (pastille de l'onglet). Mis à jour par
/// l'événement `notification_new`, relu toutes les 60 s par sécurité.
class NotificationsUnreadController extends Notifier<int> {
  @override
  int build() {
    Future.microtask(refresh);
    return 0;
  }

  void set(int count) => state = count < 0 ? 0 : count;

  Future<void> refresh() async {
    final result = await ref
        .read(getNotificationsUnreadCountUseCaseProvider)
        .call(const NoParams());
    result.match((_) {}, (count) => state = count);
  }
}

final notificationsUnreadProvider =
    NotifierProvider<NotificationsUnreadController, int>(
  NotificationsUnreadController.new,
);

/// Filtre « Non lues seulement ».
final notificationsUnreadOnlyProvider = StateProvider<bool>((ref) => false);

class NotificationsController extends AsyncNotifier<PagedState<AppNotification>> {
  Future<Either<Failure, Paged<AppNotification>>> _fetch(int page) {
    return ref.read(getNotificationsUseCaseProvider).call(
          NotificationsParams(
            unreadOnly: ref.read(notificationsUnreadOnlyProvider),
            page: page,
          ),
        );
  }

  @override
  Future<PagedState<AppNotification>> build() {
    ref.watch(notificationsUnreadOnlyProvider);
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

  /// Marque une notification comme lue (sans attendre pour l'affichage).
  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(
        current.copyWith(
          items: [
            for (final n in current.items)
              n.id == notification.id ? n.asRead() : n,
          ],
        ),
      );
    }
    final result =
        await ref.read(markNotificationReadUseCaseProvider).call(notification.id);
    if (result.isRight()) {
      await ref.read(notificationsUnreadProvider.notifier).refresh();
    }
  }

  /// « Tout marquer comme lu ».
  Future<Either<Failure, int>> markAllRead() async {
    final result = await ref
        .read(markAllNotificationsReadUseCaseProvider)
        .call(const NoParams());
    if (result.isRight()) {
      ref.read(notificationsUnreadProvider.notifier).set(0);
      await refresh();
    }
    return result;
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, PagedState<AppNotification>>(
  NotificationsController.new,
);
