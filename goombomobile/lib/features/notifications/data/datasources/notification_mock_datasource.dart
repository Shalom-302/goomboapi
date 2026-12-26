import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/utils/paged.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/app_notification.dart';
import 'notification_remote_datasource.dart';

class NotificationMockDataSource implements NotificationRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<Paged<AppNotification>> list({bool unreadOnly = false, int page = 1}) async {
    await _store.wait();
    final me = _store.me;
    _store.tick();
    final mine = [
      for (final n in _store.notifications)
        if (n.userId == me && (!unreadOnly || !n.isRead)) n,
    ]..sort((a, b) {
        final byTime = b.createdTime.compareTo(a.createdTime);
        return byTime != 0 ? byTime : b.id.compareTo(a.id);
      });
    final paged = Paged.slice(mine, page, AppConstants.defaultPageSize);
    return Paged<AppNotification>(
      items: [for (final n in paged.items) _store.notificationView(n)],
      total: paged.total,
      page: page,
      size: paged.size,
    );
  }

  @override
  Future<int> unreadCount() async {
    await _store.wait();
    return _store.unreadNotifications(_store.me);
  }

  @override
  Future<AppNotification> markRead(int id) async {
    await _store.wait();
    final me = _store.me;
    final n = _store.notifications.firstWhere(
      (n) => n.id == id && n.userId == me,
      orElse: () => throw const ServerException(
        message: 'Cette notification est introuvable.',
        statusCode: 404,
      ),
    );
    n.isRead = true;
    return _store.notificationView(n);
  }

  @override
  Future<int> markAllRead() async {
    await _store.wait();
    final me = _store.me;
    var count = 0;
    for (final n in _store.notifications) {
      if (n.userId == me && !n.isRead) {
        n.isRead = true;
        count++;
      }
    }
    return count;
  }
}
