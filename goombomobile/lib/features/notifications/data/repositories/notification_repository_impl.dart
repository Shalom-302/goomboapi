import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl(this._remote);

  final NotificationRemoteDataSource _remote;

  @override
  Future<Either<Failure, Paged<AppNotification>>> list({
    bool unreadOnly = false,
    int page = 1,
  }) =>
      guardRepository(() => _remote.list(unreadOnly: unreadOnly, page: page));

  @override
  Future<Either<Failure, int>> unreadCount() => guardRepository(_remote.unreadCount);

  @override
  Future<Either<Failure, AppNotification>> markRead(int id) =>
      guardRepository(() => _remote.markRead(id));

  @override
  Future<Either<Failure, int>> markAllRead() => guardRepository(_remote.markAllRead);
}
