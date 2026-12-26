import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../shared/widgets/badges.dart';
import '../../domain/usecases/conversation_usecases.dart';
import '../controllers/conversation_controllers.dart';
import '../providers/conversation_providers.dart';

/// Ouvre (ou retrouve) la conversation d'un bara, puis l'affiche.
/// Le donneur précise [userId], le goomboiste non.
Future<void> openChat(
  BuildContext context,
  WidgetRef ref,
  int jobId, {
  int? userId,
}) async {
  final result = await ref
      .read(openConversationUseCaseProvider)
      .call(OpenConversationParams(jobId, userId: userId));
  if (!context.mounted) return;
  result.match(
    (failure) => showMessage(context, failure.message, error: true),
    (conversation) {
      ref.invalidate(conversationsControllerProvider);
      context.push(AppRoutes.conversationOf(conversation.id));
    },
  );
}
