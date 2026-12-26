import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../entities/conversation.dart';
import '../repositories/conversation_repository.dart';

class OpenConversationUseCase
    implements UseCase<ConversationSummary, OpenConversationParams> {
  const OpenConversationUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, ConversationSummary>> call(OpenConversationParams params) =>
      _repository.open(params.jobId, userId: params.userId);
}

class OpenConversationParams extends Equatable {
  const OpenConversationParams(this.jobId, {this.userId});

  final int jobId;
  final int? userId;

  @override
  List<Object?> get props => [jobId, userId];
}

class GetConversationsUseCase implements UseCase<Paged<ConversationSummary>, int> {
  const GetConversationsUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, Paged<ConversationSummary>>> call(int params) =>
      _repository.list(page: params);
}

class GetConversationsUnreadCountUseCase implements UseCase<int, NoParams> {
  const GetConversationsUnreadCountUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, int>> call(NoParams params) => _repository.unreadCount();
}

class GetMessagesUseCase implements UseCase<List<Message>, GetMessagesParams> {
  const GetMessagesUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, List<Message>>> call(GetMessagesParams params) =>
      _repository.messages(
        params.conversationId,
        beforeId: params.beforeId,
        size: params.size,
      );
}

class GetMessagesParams extends Equatable {
  const GetMessagesParams(this.conversationId, {this.beforeId, this.size = 30});

  final int conversationId;
  final int? beforeId;
  final int size;

  @override
  List<Object?> get props => [conversationId, beforeId, size];
}

class SendMessageUseCase implements UseCase<Message, SendMessageParams> {
  const SendMessageUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, Message>> call(SendMessageParams params) async {
    final body = params.body.trim();
    if (body.isEmpty) {
      return const Left(ValidationFailure('Écrivez votre message.'));
    }
    if (body.length > Message.maxLength) {
      return const Left(
        ValidationFailure('Un message ne dépasse pas 1 000 caractères.'),
      );
    }
    return _repository.send(params.conversationId, body);
  }
}

class SendMessageParams extends Equatable {
  const SendMessageParams(this.conversationId, this.body);

  final int conversationId;
  final String body;

  @override
  List<Object?> get props => [conversationId, body];
}

class MarkConversationReadUseCase implements UseCase<ConversationSummary, int> {
  const MarkConversationReadUseCase(this._repository);
  final ConversationRepository _repository;

  @override
  Future<Either<Failure, ConversationSummary>> call(int params) =>
      _repository.markRead(params);
}
