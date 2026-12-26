import '../../../../core/utils/api_date.dart';
import '../../domain/entities/app_notification.dart';

class NotificationModel {
  const NotificationModel._();

  static AppNotification fromJson(dynamic json) {
    final m = (json as Map).cast<String, dynamic>();
    return AppNotification(
      id: (m['id'] as num).toInt(),
      kind: NotificationKind.fromApi(m['kind'] as String?),
      title: m['title'] as String? ?? '',
      body: m['body'] as String? ?? '',
      jobId: (m['job_id'] as num?)?.toInt(),
      conversationId: (m['conversation_id'] as num?)?.toInt(),
      isRead: m['is_read'] as bool? ?? false,
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
    );
  }

  static Map<String, dynamic> toJson(AppNotification n) => {
        'id': n.id,
        'kind': n.kind.apiValue,
        'title': n.title,
        'body': n.body,
        'job_id': n.jobId,
        'conversation_id': n.conversationId,
        'is_read': n.isRead,
        'created_time': n.createdTime.toUtc().toIso8601String(),
      };
}
