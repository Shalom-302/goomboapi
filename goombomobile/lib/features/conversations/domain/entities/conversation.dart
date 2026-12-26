import 'package:equatable/equatable.dart';

import '../../../jobs/domain/entities/job.dart';

/// Un message (texte seul, jamais modifié ni supprimé).
class Message extends Equatable {
  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdTime,
    required this.isMine,
  });

  static const int maxLength = 1000;

  final int id;
  final int conversationId;
  final int senderId;
  final String body;
  final DateTime createdTime;
  final bool isMine;

  @override
  List<Object?> get props =>
      [id, conversationId, senderId, body, createdTime, isMine];
}

/// Une conversation entre le donneur d'un bara et un goomboiste pris.
class ConversationSummary extends Equatable {
  const ConversationSummary({
    required this.id,
    required this.jobId,
    required this.jobTitle,
    required this.jobStatus,
    required this.otherId,
    required this.otherName,
    this.otherPhotoUrl,
    required this.iAmOwner,
    this.lastMessage,
    this.unreadCount = 0,
    this.canWrite = false,
  });

  final int id;
  final int jobId;
  final String jobTitle;
  final JobStatus jobStatus;
  final int otherId;
  final String otherName;
  final String? otherPhotoUrl;
  final bool iAmOwner;
  final Message? lastMessage;
  final int unreadCount;

  /// Calculé par le serveur : faux = « Conversation terminée ».
  final bool canWrite;

  ConversationSummary copyWith({Message? lastMessage, int? unreadCount}) {
    return ConversationSummary(
      id: id,
      jobId: jobId,
      jobTitle: jobTitle,
      jobStatus: jobStatus,
      otherId: otherId,
      otherName: otherName,
      otherPhotoUrl: otherPhotoUrl,
      iAmOwner: iAmOwner,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      canWrite: canWrite,
    );
  }

  @override
  List<Object?> get props => [
        id, jobId, jobTitle, jobStatus, otherId, otherName, otherPhotoUrl,
        iAmOwner, lastMessage, unreadCount, canWrite,
      ];
}
