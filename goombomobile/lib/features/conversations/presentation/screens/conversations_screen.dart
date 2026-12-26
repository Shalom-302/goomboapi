import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/realtime/realtime_event.dart';
import '../../../../core/realtime/realtime_service.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/conversation.dart';
import '../controllers/conversation_controllers.dart';

/// M13 Messages : mes conversations, mises à jour en direct.
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  StreamSubscription<RealtimeEvent>? _events;

  @override
  void initState() {
    super.initState();
    // Un message arrive : la liste et les compteurs sont relus.
    _events = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.name == RealtimeEvent.messageNew) {
        ref.read(conversationsControllerProvider.notifier).refresh();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(conversationsControllerProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(conversationsControllerProvider);
    final controller = ref.read(conversationsControllerProvider.notifier);
    ref.listen<int>(realtimeResyncProvider, (_, __) => controller.refresh());

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: state.when(
        skipLoadingOnRefresh: true,
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(error: error, onRetry: controller.refresh),
        data: (page) {
          if (page.items.isEmpty) {
            return const Center(
              child: SingleChildScrollView(
                child: EmptyState(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Aucune conversation',
                  message: 'Dès qu\'un bara est pris, le donneur et le '
                      'goomboiste peuvent s\'écrire ici.',
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: page.items.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == page.items.length) {
                  return LoadMoreFooter(
                    hasMore: page.hasMore,
                    loading: page.loadingMore,
                    onLoadMore: controller.loadMore,
                  );
                }
                return _ConversationTile(conversation: page.items[index]);
              },
            ),
          );
        },
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation});

  final ConversationSummary conversation;

  @override
  Widget build(BuildContext context) {
    final last = conversation.lastMessage;
    final unread = conversation.unreadCount;
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      leading: UserAvatar(
        name: conversation.otherName,
        photoUrl: conversation.otherPhotoUrl,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              conversation.otherName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
          if (last != null)
            Text(
              Formatters.relativeDay(last.createdTime),
              style: textTheme.bodySmall,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            conversation.jobTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: AppColors.primaryDark),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  last == null
                      ? 'Aucun message pour le moment'
                      : '${last.isMine ? 'Vous : ' : ''}${last.body}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: unread > 0 ? AppColors.ink : AppColors.textSecondary,
                    fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (unread > 0) ...[
                const SizedBox(width: 8),
                Badge(label: Text('$unread')),
              ],
            ],
          ),
        ],
      ),
      isThreeLine: true,
      onTap: () => context.push(AppRoutes.conversationOf(conversation.id)),
    );
  }
}
