import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../entities/app_notification.dart';
import '../repositories/notification_repository.dart';

class GetNotificationsUseCase
    implements UseCase<Paged<AppNotification>, NotificationsParams> {
  const GetNotificationsUseCase(this._repository);
  final NotificationRepository _repository;

  @override
  Future<Either<Failure, Paged<AppNotification>>> call(NotificationsParams params) =>
      _repository.list(unreadOnly: params.unreadOnly, page: params.page);
}

class NotificationsParams extends Equatable {
  const NotificationsParams({this.unreadOnly = false, this.page = 1});

  final bool unreadOnly;
  final int page;

  @override
  List<Object?> get props => [unreadOnly, page];
}

class GetNotificationsUnreadCountUseCase implements UseCase<int, NoParams> {
  const GetNotificationsUnreadCountUseCase(this._repository);
  final NotificationRepository _repository;

  @override
  Future<Either<Failure, int>> call(NoParams params) => _repository.unreadCount();
}

class MarkNotificationReadUseCase implements UseCase<AppNotification, int> {
  const MarkNotificationReadUseCase(this._repository);
  final NotificationRepository _repository;

  @override
  Future<Either<Failure, AppNotification>> call(int params) =>
      _repository.markRead(params);
}

class MarkAllNotificationsReadUseCase implements UseCase<int, NoParams> {
  const MarkAllNotificationsReadUseCase(this._repository);
  final NotificationRepository _repository;

  @override
  Future<Either<Failure, int>> call(NoParams params) => _repository.markAllRead();
}
