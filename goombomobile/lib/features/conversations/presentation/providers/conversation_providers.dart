import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/conversation_mock_datasource.dart';
import '../../data/datasources/conversation_remote_datasource.dart';
import '../../data/repositories/conversation_repository_impl.dart';
import '../../domain/repositories/conversation_repository.dart';
import '../../domain/usecases/conversation_usecases.dart';

final conversationRemoteDataSourceProvider =
    Provider<ConversationRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return ConversationMockDataSource();
  return ConversationRemoteDataSourceImpl(ref.watch(dioProvider));
});

final conversationRepositoryProvider = Provider<ConversationRepository>((ref) {
  return ConversationRepositoryImpl(ref.watch(conversationRemoteDataSourceProvider));
});

final openConversationUseCaseProvider = Provider<OpenConversationUseCase>(
  (ref) => OpenConversationUseCase(ref.watch(conversationRepositoryProvider)),
);
final getConversationsUseCaseProvider = Provider<GetConversationsUseCase>(
  (ref) => GetConversationsUseCase(ref.watch(conversationRepositoryProvider)),
);
final getConversationsUnreadCountUseCaseProvider =
    Provider<GetConversationsUnreadCountUseCase>(
  (ref) =>
      GetConversationsUnreadCountUseCase(ref.watch(conversationRepositoryProvider)),
);
final getMessagesUseCaseProvider = Provider<GetMessagesUseCase>(
  (ref) => GetMessagesUseCase(ref.watch(conversationRepositoryProvider)),
);
final sendMessageUseCaseProvider = Provider<SendMessageUseCase>(
  (ref) => SendMessageUseCase(ref.watch(conversationRepositoryProvider)),
);
final markConversationReadUseCaseProvider = Provider<MarkConversationReadUseCase>(
  (ref) => MarkConversationReadUseCase(ref.watch(conversationRepositoryProvider)),
);
