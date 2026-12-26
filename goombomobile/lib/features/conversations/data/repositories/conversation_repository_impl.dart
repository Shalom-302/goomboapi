import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/paged.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/conversation_repository.dart';
import '../datasources/conversation_remote_datasource.dart';

class ConversationRepositoryImpl implements ConversationRepository {
  ConversationRepositoryImpl(this._remote);

  final ConversationRemoteDataSource _remote;

  @override
  Future<Either<Failure, ConversationSummary>> open(int jobId, {int? userId}) =>
      guardRepository(() => _remote.open(jobId, userId: userId));

  @override
  Future<Either<Failure, Paged<ConversationSummary>>> list({int page = 1}) =>
      guardRepository(() => _remote.list(page: page));

  @override
  Future<Either<Failure, int>> unreadCount() => guardRepository(_remote.unreadCount);

  @override
  Future<Either<Failure, List<Message>>> messages(
    int conversationId, {
    int? beforeId,
    int size = 30,
  }) =>
      guardRepository(
        () => _remote.messages(conversationId, beforeId: beforeId, size: size),
      );

  @override
  Future<Either<Failure, Message>> send(int conversationId, String body) =>
      guardRepository(() => _remote.send(conversationId, body));

  @override
  Future<Either<Failure, ConversationSummary>> markRead(int conversationId) =>
      guardRepository(() => _remote.markRead(conversationId));
}
