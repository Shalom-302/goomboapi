import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/notification_mock_datasource.dart';
import '../../data/datasources/notification_remote_datasource.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/notification_usecases.dart';

final notificationRemoteDataSourceProvider =
    Provider<NotificationRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return NotificationMockDataSource();
  return NotificationRemoteDataSourceImpl(ref.watch(dioProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(ref.watch(notificationRemoteDataSourceProvider));
});

final getNotificationsUseCaseProvider = Provider<GetNotificationsUseCase>(
  (ref) => GetNotificationsUseCase(ref.watch(notificationRepositoryProvider)),
);
final getNotificationsUnreadCountUseCaseProvider =
    Provider<GetNotificationsUnreadCountUseCase>(
  (ref) =>
      GetNotificationsUnreadCountUseCase(ref.watch(notificationRepositoryProvider)),
);
final markNotificationReadUseCaseProvider = Provider<MarkNotificationReadUseCase>(
  (ref) => MarkNotificationReadUseCase(ref.watch(notificationRepositoryProvider)),
);
final markAllNotificationsReadUseCaseProvider =
    Provider<MarkAllNotificationsReadUseCase>(
  (ref) =>
      MarkAllNotificationsReadUseCase(ref.watch(notificationRepositoryProvider)),
);
