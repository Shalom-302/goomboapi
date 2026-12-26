import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/paged.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/conversation.dart';
import 'conversation_remote_datasource.dart';

/// Messagerie du mode démonstration : l'autre partie répond toute seule
/// quelques secondes après chaque message envoyé.
class ConversationMockDataSource implements ConversationRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<ConversationSummary> open(int jobId, {int? userId}) async {
    await _store.wait();
    return _store.openConversation(_store.me, jobId, userId: userId);
  }

  @override
  Future<Paged<ConversationSummary>> list({int page = 1}) async {
    await _store.wait();
    return _store.myConversations(
      _store.me,
      page: page,
      size: AppConstants.defaultPageSize,
    );
  }

  @override
  Future<int> unreadCount() async {
    await _store.wait();
    return _store.unreadMessages(_store.me);
  }

  @override
  Future<List<Message>> messages(
    int conversationId, {
    int? beforeId,
    int size = 30,
  }) async {
    await _store.wait();
    return _store.messagesOf(_store.me, conversationId, beforeId: beforeId, size: size);
  }

  @override
  Future<Message> send(int conversationId, String body) async {
    await _store.wait();
    return _store.sendMessage(_store.me, conversationId, body);
  }

  @override
  Future<ConversationSummary> markRead(int conversationId) async {
    await _store.wait();
    return _store.markConversationRead(_store.me, conversationId);
  }
}
