import '../../../../core/utils/api_date.dart';
import '../../domain/entities/report.dart';

class ReportModel {
  const ReportModel._();

  static Report fromJson(dynamic json) {
    final m = (json as Map).cast<String, dynamic>();
    return Report(
      id: (m['id'] as num).toInt(),
      reason: ReportReason.fromApi(m['reason'] as String?),
      details: m['details'] as String? ?? '',
      status: ReportStatus.fromApi(m['status'] as String?),
      jobId: (m['job_id'] as num?)?.toInt(),
      targetUserId: (m['target_user_id'] as num?)?.toInt(),
      createdTime: parseApiDate(m['created_time']) ?? DateTime.now(),
    );
  }

  static Map<String, dynamic> draftToJson(ReportDraft d) => {
        if (d.targetUserId != null) 'target_user_id': d.targetUserId,
        if (d.jobId != null) 'job_id': d.jobId,
        'reason': d.reason!.apiValue,
        'details': d.details.trim(),
      };
}
