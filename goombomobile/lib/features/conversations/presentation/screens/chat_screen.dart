import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/conversation.dart';
import '../controllers/conversation_controllers.dart';

/// M14 Conversation : bulles, envoi immédiat, réception en direct,
/// chargement des plus anciens en remontant.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  ChatController get _controller =>
      ref.read(chatControllerProvider(widget.conversationId).notifier);

  @override
  void initState() {
    super.initState();
    // La liste est inversée : le haut de l'historique est en fin de défilement.
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 120) {
        _controller.loadOlder();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    setState(() {});
    _controller.send(text);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider(widget.conversationId));
    final conversation = state.valueOrNull?.conversation;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: conversation == null
            ? const Text('Conversation')
            : InkWell(
                onTap: () => context.push(
                  AppRoutes.publicProfileOf(
                    conversation.otherId,
                    jobId: conversation.jobId,
                  ),
                ),
                child: Row(
                  children: [
                    UserAvatar(
                      name: conversation.otherName,
                      photoUrl: conversation.otherPhotoUrl,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conversation.otherName,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            conversation.iAmOwner ? 'Goomboiste' : 'Donneur du bara',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
      body: state.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () =>
              ref.invalidate(chatControllerProvider(widget.conversationId)),
        ),
        data: (chat) => Column(
          children: [
            _JobBanner(conversation: chat.conversation),
            Expanded(child: _messages(chat)),
            if (chat.conversation.canWrite)
              _composer()
            else
              const _Closed(),
          ],
        ),
      ),
    );
  }

  Widget _messages(ChatState chat) {
    // Du plus récent au plus ancien : les messages en attente d'abord.
    final pending = chat.pending.reversed.toList();
    final count = pending.length + chat.messages.length;
    if (count == 0) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.waving_hand_outlined,
            title: 'Dites bonjour',
            message: 'Convenez de l\'heure, du lieu exact et de ce qu\'il '
                'faut apporter.',
          ),
        ),
      );
    }
    final lastMineId =
        chat.messages.where((m) => m.isMine).firstOrNull?.id;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      itemCount: count + 1,
      itemBuilder: (context, index) {
        if (index == count) {
          return chat.loadingOlder
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: LoadingSpinner(),
                )
              : const SizedBox(height: 4);
        }
        if (index < pending.length) {
          final p = pending[index];
          return _Bubble(
            body: p.body,
            mine: true,
            footer: p.failed ? 'Non envoyé' : 'Envoi…',
            failed: p.failed,
            onRetry: p.failed ? () => _controller.retry(p) : null,
          );
        }
        final message = chat.messages[index - pending.length];
        final seen = chat.seenByOther &&
            pending.isEmpty &&
            message.id == lastMineId;
        return _Bubble(
          body: message.body,
          mine: message.isMine,
          footer: seen
              ? '${Formatters.relativeDay(message.createdTime)} · Lu'
              : _stamp(message),
        );
      },
    );
  }

  String _stamp(Message message) {
    final now = DateTime.now();
    final t = message.createdTime;
    final sameDay = now.year == t.year && now.month == t.month && now.day == t.day;
    return sameDay
        ? Formatters.time(t)
        : '${Formatters.relativeDay(t)} ${Formatters.time(t)}';
  }

  Widget _composer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: Message.maxLength,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Votre message',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: 'Envoyer',
              onPressed: _input.text.trim().isEmpty ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau du bara : rappelle de quoi on parle, ouvre sa fiche.
class _JobBanner extends StatelessWidget {
  const _JobBanner({required this.conversation});

  final ConversationSummary conversation;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.successBg,
      child: InkWell(
        onTap: () => context.push(AppRoutes.jobDetailOf(conversation.jobId)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.work_outline_rounded,
                  size: 18, color: AppColors.successFg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${conversation.jobTitle} · ${conversation.jobStatus.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.successFg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.successFg),
            ],
          ),
        ),
      ),
    );
  }
}

class _Closed extends StatelessWidget {
  const _Closed();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        color: AppColors.border,
        child: const Text(
          'Conversation terminée',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.body,
    required this.mine,
    required this.footer,
    this.failed = false,
    this.onRetry,
  });

  final String body;
  final bool mine;
  final String footer;
  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final background = mine ? AppColors.primary : AppColors.surface;
    final foreground = mine ? Colors.white : AppColors.ink;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: failed ? AppColors.error : background,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: mine ? null : Border.all(color: AppColors.border),
              ),
              child: Text(body, style: TextStyle(color: foreground, fontSize: 15)),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    footer,
                    style: TextStyle(
                      fontSize: 11,
                      color: failed ? AppColors.error : AppColors.textSecondary,
                    ),
                  ),
                  if (onRetry != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: onRetry,
                      child: const Text('Réessayer'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
