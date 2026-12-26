import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/paged.dart';
import '../entities/app_notification.dart';

abstract interface class NotificationRepository {
  Future<Either<Failure, Paged<AppNotification>>> list({
    bool unreadOnly = false,
    int page = 1,
  });
  Future<Either<Failure, int>> unreadCount();
  Future<Either<Failure, AppNotification>> markRead(int id);
  Future<Either<Failure, int>> markAllRead();
}
