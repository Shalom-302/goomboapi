import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/conversation.dart';
import '../models/conversation_model.dart';

abstract interface class ConversationRemoteDataSource {
  Future<ConversationSummary> open(int jobId, {int? userId});
  Future<Paged<ConversationSummary>> list({int page = 1});
  Future<int> unreadCount();
  Future<List<Message>> messages(int conversationId, {int? beforeId, int size = 30});
  Future<Message> send(int conversationId, String body);
  Future<ConversationSummary> markRead(int conversationId);
}

class ConversationRemoteDataSourceImpl implements ConversationRemoteDataSource {
  ConversationRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<ConversationSummary> open(int jobId, {int? userId}) => _run(() async {
        final response = await _dio.post(
          ApiEndpoints.jobConversations(jobId),
          data: {if (userId != null) 'user_id': userId},
        );
        return ConversationModel.summary(response.data);
      });

  @override
  Future<Paged<ConversationSummary>> list({int page = 1}) => _run(() async {
        final response = await _dio.get(
          ApiEndpoints.conversations,
          queryParameters: {'page': page, 'size': AppConstants.defaultPageSize},
        );
        return Paged.fromJson(response.data, ConversationModel.summary);
      });

  @override
  Future<int> unreadCount() => _run(() async {
        final response = await _dio.get(ApiEndpoints.conversationsUnreadCount);
        return ((response.data as Map)['count'] as num?)?.toInt() ?? 0;
      });

  @override
  Future<List<Message>> messages(
    int conversationId, {
    int? beforeId,
    int size = 30,
  }) =>
      _run(() async {
        final response = await _dio.get(
          ApiEndpoints.conversationMessages(conversationId),
          queryParameters: {
            if (beforeId != null) 'before_id': beforeId,
            'size': size,
          },
        );
        return ConversationModel.messages(response.data);
      });

  @override
  Future<Message> send(int conversationId, String body) => _run(() async {
        final response = await _dio.post(
          ApiEndpoints.conversationMessages(conversationId),
          data: {'body': body},
        );
        return ConversationModel.message(response.data);
      });

  @override
  Future<ConversationSummary> markRead(int conversationId) => _run(() async {
        final response =
            await _dio.post(ApiEndpoints.readConversation(conversationId));
        return ConversationModel.summary(response.data);
      });
}
