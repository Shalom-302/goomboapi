import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/realtime/realtime_event.dart';
import '../../../../core/realtime/realtime_service.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/paged.dart';
import '../../data/models/conversation_model.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/usecases/conversation_usecases.dart';
import '../providers/conversation_providers.dart';

/// Total de mes messages non lus (pastille de la bulle de l'accueil).
class ConversationsUnreadController extends Notifier<int> {
  @override
  int build() {
    Future.microtask(refresh);
    return 0;
  }

  Future<void> refresh() async {
    final result = await ref
        .read(getConversationsUnreadCountUseCaseProvider)
        .call(const NoParams());
    result.match((_) {}, (count) => state = count);
  }
}

final conversationsUnreadProvider =
    NotifierProvider<ConversationsUnreadController, int>(
  ConversationsUnreadController.new,
);

/// Mes conversations, dernier message d'abord.
class ConversationsController extends AsyncNotifier<PagedState<ConversationSummary>> {
  Future<Either<Failure, Paged<ConversationSummary>>> _fetch(int page) =>
      ref.read(getConversationsUseCaseProvider).call(page);

  @override
  Future<PagedState<ConversationSummary>> build() => loadFirstPage(_fetch);

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => loadFirstPage(_fetch));
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    state = AsyncData(await loadNextPage(current, _fetch));
  }
}

final conversationsControllerProvider =
    AsyncNotifierProvider<ConversationsController, PagedState<ConversationSummary>>(
  ConversationsController.new,
);

/// Un message que je viens d'écrire et qui n'est pas encore confirmé.
class PendingMessage extends Equatable {
  const PendingMessage({
    required this.localId,
    required this.body,
    required this.createdTime,
    this.failed = false,
    this.error,
  });

  final int localId;
  final String body;
  final DateTime createdTime;

  /// L'envoi a échoué : l'écran propose « Réessayer ».
  final bool failed;
  final String? error;

  @override
  List<Object?> get props => [localId, body, createdTime, failed, error];
}

/// État d'une conversation ouverte.
class ChatState extends Equatable {
  const ChatState({
    required this.conversation,
    this.messages = const [],
    this.pending = const [],
    this.hasMore = false,
    this.loadingOlder = false,
    this.seenByOther = false,
  });

  final ConversationSummary conversation;

  /// Du plus récent au plus ancien, comme l'API.
  final List<Message> messages;
  final List<PendingMessage> pending;
  final bool hasMore;
  final bool loadingOlder;

  /// L'autre partie a lu mes derniers messages (`conversation_read`).
  final bool seenByOther;

  ChatState copyWith({
    ConversationSummary? conversation,
    List<Message>? messages,
    List<PendingMessage>? pending,
    bool? hasMore,
    bool? loadingOlder,
    bool? seenByOther,
  }) {
    return ChatState(
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      pending: pending ?? this.pending,
      hasMore: hasMore ?? this.hasMore,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      seenByOther: seenByOther ?? this.seenByOther,
    );
  }

  @override
  List<Object?> get props =>
      [conversation, messages, pending, hasMore, loadingOlder, seenByOther];
}

/// Fusionne [incoming] dans [current] (plus récent d'abord), sans doublon.
List<Message> mergeMessages(List<Message> current, List<Message> incoming) {
  final byId = {for (final m in current) m.id: m};
  for (final m in incoming) {
    byId[m.id] = m;
  }
  return byId.values.toList()..sort((a, b) => b.id.compareTo(a.id));
}

/// Une conversation : lecture, envoi immédiat, réception en direct.
class ChatController extends AutoDisposeFamilyAsyncNotifier<ChatState, int> {
  static const int pageSize = 30;
  int _localSequence = 0;

  @override
  Future<ChatState> build(int arg) async {
    // Réception en direct.
    final subscription =
        ref.read(realtimeServiceProvider).events.listen(_onEvent);
    ref.onDispose(subscription.cancel);
    // Reconnexion ou retour au premier plan : on relit (le temps réel
    // accélère, il ne remplace pas la lecture).
    ref.listen<int>(realtimeResyncProvider, (_, __) => resync());
    return _load();
  }

  Future<ChatState> _load() async {
    // Lire la conversation remet mon compteur à zéro et renvoie son résumé.
    final summary = await ref.read(markConversationReadUseCaseProvider).call(arg);
    final conversation = summary.match((f) => throw f, (c) => c);
    final result = await ref
        .read(getMessagesUseCaseProvider)
        .call(GetMessagesParams(arg, size: pageSize));
    final messages = result.match((f) => throw f, (m) => m);
    _afterRead();
    return ChatState(
      conversation: conversation,
      messages: messages,
      hasMore: messages.length >= pageSize,
    );
  }

  void _afterRead() {
    ref.read(conversationsUnreadProvider.notifier).refresh();
    ref.invalidate(conversationsControllerProvider);
  }

  /// Relit les derniers messages sans perdre ceux déjà chargés.
  Future<void> resync() async {
    final current = state.valueOrNull;
    if (current == null) {
      state = await AsyncValue.guard(_load);
      return;
    }
    final summary = await ref.read(markConversationReadUseCaseProvider).call(arg);
    final result = await ref
        .read(getMessagesUseCaseProvider)
        .call(GetMessagesParams(arg, size: pageSize));
    final latest = state.valueOrNull ?? current;
    state = AsyncData(
      latest.copyWith(
        conversation: summary.toNullable(),
        messages: mergeMessages(latest.messages, result.toNullable() ?? const []),
      ),
    );
    _afterRead();
  }

  void _onEvent(RealtimeEvent event) {
    final current = state.valueOrNull;
    if (current == null || event.data['conversation_id'] != arg) return;
    if (event.name == RealtimeEvent.conversationRead) {
      state = AsyncData(current.copyWith(seenByOther: true));
      return;
    }
    if (event.name != RealtimeEvent.messageNew || event.data['message'] is! Map) {
      return;
    }
    final message = ConversationModel.message(event.data['message']);
    state = AsyncData(
      current.copyWith(messages: mergeMessages(current.messages, [message])),
    );
    // Le message est affiché : il est lu.
    if (!message.isMine) {
      ref.read(markConversationReadUseCaseProvider).call(arg).then((_) => _afterRead());
    }
  }

  /// Remonte dans l'historique.
  Future<void> loadOlder() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingOlder) return;
    if (current.messages.isEmpty) return;
    state = AsyncData(current.copyWith(loadingOlder: true));
    final result = await ref.read(getMessagesUseCaseProvider).call(
          GetMessagesParams(arg, beforeId: current.messages.last.id, size: pageSize),
        );
    final latest = state.valueOrNull ?? current;
    state = AsyncData(
      result.match(
        (_) => latest.copyWith(loadingOlder: false),
        (older) => latest.copyWith(
          messages: mergeMessages(latest.messages, older),
          hasMore: older.length >= pageSize,
          loadingOlder: false,
        ),
      ),
    );
  }

  /// Envoi immédiat : le message s'affiche tout de suite, puis il est
  /// confirmé ou marqué « non envoyé ».
  Future<void> send(String body) async {
    final text = body.trim();
    final current = state.valueOrNull;
    if (text.isEmpty || current == null) return;
    final pending = PendingMessage(
      localId: ++_localSequence,
      body: text,
      createdTime: DateTime.now(),
    );
    state = AsyncData(
      current.copyWith(pending: [...current.pending, pending], seenByOther: false),
    );
    await _deliver(pending);
  }

  /// « Réessayer » un message non envoyé.
  Future<void> retry(PendingMessage message) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final again = PendingMessage(
      localId: message.localId,
      body: message.body,
      createdTime: message.createdTime,
    );
    state = AsyncData(
      current.copyWith(
        pending: [
          for (final p in current.pending) p.localId == message.localId ? again : p,
        ],
      ),
    );
    await _deliver(again);
  }

  Future<void> _deliver(PendingMessage pending) async {
    final result = await ref
        .read(sendMessageUseCaseProvider)
        .call(SendMessageParams(arg, pending.body));
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      result.match(
        (failure) => current.copyWith(
          pending: [
            for (final p in current.pending)
              p.localId == pending.localId
                  ? PendingMessage(
                      localId: p.localId,
                      body: p.body,
                      createdTime: p.createdTime,
                      failed: true,
                      error: failure.message,
                    )
                  : p,
          ],
        ),
        (sent) => current.copyWith(
          pending: [
            for (final p in current.pending)
              if (p.localId != pending.localId) p,
          ],
          messages: mergeMessages(current.messages, [sent]),
        ),
      ),
    );
    if (result.isRight()) ref.invalidate(conversationsControllerProvider);
  }
}

final chatControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ChatController, ChatState, int>(ChatController.new);
