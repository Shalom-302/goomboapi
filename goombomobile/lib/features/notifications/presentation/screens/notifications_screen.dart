import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/badges.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/app_notification.dart';
import '../controllers/notification_controllers.dart';

/// M9 Notifications : liste paginée, « Tout marquer comme lu », toucher une
/// notification la marque lue et ouvre le bara ou la conversation.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static IconData iconOf(NotificationKind kind) => switch (kind) {
        NotificationKind.jobNearby => Icons.near_me_rounded,
        NotificationKind.candidateReceived => Icons.handshake_rounded,
        NotificationKind.candidateAccepted => Icons.check_circle_outline_rounded,
        NotificationKind.candidateRejected => Icons.person_remove_outlined,
        NotificationKind.candidateWithdrawn => Icons.logout_rounded,
        NotificationKind.jobFull => Icons.groups_rounded,
        NotificationKind.jobStarted => Icons.play_circle_outline_rounded,
        NotificationKind.jobCompleted => Icons.flag_outlined,
        NotificationKind.reviewReceived => Icons.star_outline_rounded,
        NotificationKind.jobUpdated => Icons.edit_outlined,
        NotificationKind.jobCancelled => Icons.cancel_outlined,
        NotificationKind.jobExpired => Icons.timer_off_outlined,
        NotificationKind.jobHidden => Icons.visibility_off_outlined,
        NotificationKind.accountSuspended => Icons.block_rounded,
        NotificationKind.availabilityExpiring => Icons.hourglass_bottom_rounded,
        NotificationKind.availabilityExpired => Icons.hourglass_disabled_rounded,
        NotificationKind.messageNew => Icons.chat_bubble_outline_rounded,
        NotificationKind.other => Icons.notifications_none_rounded,
      };

  void _open(BuildContext context, WidgetRef ref, AppNotification n) {
    ref.read(notificationsControllerProvider.notifier).markRead(n);
    if (n.conversationId != null) {
      context.push(AppRoutes.conversationOf(n.conversationId!));
    } else if (n.jobId != null) {
      context.push(AppRoutes.jobDetailOf(n.jobId!));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsControllerProvider);
    final unreadOnly = ref.watch(notificationsUnreadOnlyProvider);
    final unread = ref.watch(notificationsUnreadProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Toutes'),
                    selected: !unreadOnly,
                    onSelected: (_) => ref
                        .read(notificationsUnreadOnlyProvider.notifier)
                        .state = false,
                  ),
                  ChoiceChip(
                    label: Text(unread > 0 ? 'Non lues ($unread)' : 'Non lues'),
                    selected: unreadOnly,
                    onSelected: (_) => ref
                        .read(notificationsUnreadOnlyProvider.notifier)
                        .state = true,
                  ),
                  TextButton(
                    onPressed: unread == 0
                        ? null
                        : () async {
                            final result = await controller.markAllRead();
                            if (!context.mounted) return;
                            result.match(
                              (f) => showMessage(context, f.message, error: true),
                              (_) => showMessage(
                                context,
                                'Tout est marqué comme lu.',
                              ),
                            );
                          },
                    child: const Text('Tout marquer comme lu'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: state.when(
              skipLoadingOnRefresh: true,
              loading: () => const LoadingSpinner(),
              error: (error, _) =>
                  ErrorView(error: error, onRetry: controller.refresh),
              data: (page) {
                if (page.items.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: unreadOnly
                            ? 'Tout est lu'
                            : 'Aucune notification',
                        message: unreadOnly
                            ? 'Vous n\'avez aucune notification non lue.'
                            : 'Les bara proches, les acceptations et les '
                                'messages arriveront ici.',
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    await controller.refresh();
                    await ref
                        .read(notificationsUnreadProvider.notifier)
                        .refresh();
                  },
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
                      final n = page.items[index];
                      return ListTile(
                        tileColor: n.isRead ? null : AppColors.successBg,
                        leading: CircleAvatar(
                          backgroundColor:
                              n.isRead ? AppColors.border : AppColors.primary,
                          child: Icon(
                            iconOf(n.kind),
                            size: 20,
                            color: n.isRead
                                ? AppColors.textSecondary
                                : Colors.white,
                          ),
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(
                            fontWeight:
                                n.isRead ? FontWeight.w500 : FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(n.body),
                        trailing: Text(
                          Formatters.relativeDay(n.createdTime),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onTap: () => _open(context, ref, n),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
