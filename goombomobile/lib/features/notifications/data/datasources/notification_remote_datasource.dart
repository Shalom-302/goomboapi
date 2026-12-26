import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/app_notification.dart';
import '../models/notification_model.dart';

abstract interface class NotificationRemoteDataSource {
  Future<Paged<AppNotification>> list({bool unreadOnly = false, int page = 1});
  Future<int> unreadCount();
  Future<AppNotification> markRead(int id);
  Future<int> markAllRead();
}

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  NotificationRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Paged<AppNotification>> list({bool unreadOnly = false, int page = 1}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.notifications,
        queryParameters: {
          if (unreadOnly) 'unread_only': true,
          'page': page,
          'size': AppConstants.defaultPageSize,
        },
      );
      return Paged.fromJson(response.data, NotificationModel.fromJson);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<int> unreadCount() async {
    try {
      final response = await _dio.get(ApiEndpoints.notificationsUnreadCount);
      return ((response.data as Map)['count'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<AppNotification> markRead(int id) async {
    try {
      final response = await _dio.post(ApiEndpoints.readNotification(id));
      return NotificationModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<int> markAllRead() async {
    try {
      final response = await _dio.post(ApiEndpoints.readAllNotifications);
      return ((response.data as Map)['count'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
