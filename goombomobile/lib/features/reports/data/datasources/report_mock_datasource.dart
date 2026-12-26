import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/report.dart';
import 'report_remote_datasource.dart';

class ReportMockDataSource implements ReportRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<Report> create(ReportDraft draft) async {
    await _store.wait();
    return _store.createReport(_store.me, draft);
  }
}
