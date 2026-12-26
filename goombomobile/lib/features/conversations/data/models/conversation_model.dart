import '../../../../core/utils/api_date.dart';
import '../../../jobs/domain/entities/job.dart';
import '../../domain/entities/conversation.dart';

class ConversationModel {
  const ConversationModel._();

  static Map<String, dynamic> _map(dynamic json) =>
      (json as Map).cast<String, dynamic>();

  static Message message(dynamic json) {
    final m = _map(json);
    return Message(
      id: (m['id'] as num).toInt(),
      conversationId: (m['conversation_id'] as num?)?.toInt() ?? 0,
      senderId: (m['sender_id'] as num?)?.toInt() ?? 0,
      body: m['body'] as String? ?? '',
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
      isMine: m['is_mine'] as bool? ?? false,
    );
  }

  static List<Message> messages(dynamic json) =>
      [for (final e in (json as List? ?? const [])) message(e)];

  static ConversationSummary summary(dynamic json) {
    final m = _map(json);
    final job = _map(m['job']);
    final other = _map(m['other']);
    return ConversationSummary(
      id: (m['id'] as num).toInt(),
      jobId: (job['id'] as num).toInt(),
      jobTitle: job['title'] as String? ?? '',
      jobStatus: JobStatus.fromApi(job['status'] as String?),
      otherId: (other['id'] as num).toInt(),
      otherName: other['full_name'] as String? ?? '',
      otherPhotoUrl: other['photo_url'] as String?,
      iAmOwner: m['i_am_owner'] as bool? ?? false,
      lastMessage: m['last_message'] == null ? null : message(m['last_message']),
      unreadCount: (m['unread_count'] as num?)?.toInt() ?? 0,
      canWrite: m['can_write'] as bool? ?? false,
    );
  }
}
