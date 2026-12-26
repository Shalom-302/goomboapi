import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/paged.dart';
import '../entities/conversation.dart';

abstract interface class ConversationRepository {
  /// Ouvre ou retrouve la conversation d'un bara. Goomboiste : sans
  /// [userId] ; donneur : [userId] du goomboiste obligatoire.
  Future<Either<Failure, ConversationSummary>> open(int jobId, {int? userId});

  Future<Either<Failure, Paged<ConversationSummary>>> list({int page = 1});

  Future<Either<Failure, int>> unreadCount();

  /// Du plus récent au plus ancien ; [beforeId] pour remonter.
  Future<Either<Failure, List<Message>>> messages(
    int conversationId, {
    int? beforeId,
    int size = 30,
  });

  Future<Either<Failure, Message>> send(int conversationId, String body);

  /// Remet mon compteur à zéro et renvoie la conversation.
  Future<Either<Failure, ConversationSummary>> markRead(int conversationId);
}
