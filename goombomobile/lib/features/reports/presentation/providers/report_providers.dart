import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/report_mock_datasource.dart';
import '../../data/datasources/report_remote_datasource.dart';
import '../../data/repositories/report_repository_impl.dart';
import '../../domain/repositories/report_repository.dart';
import '../../domain/usecases/report_usecases.dart';

final reportRemoteDataSourceProvider = Provider<ReportRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return ReportMockDataSource();
  return ReportRemoteDataSourceImpl(ref.watch(dioProvider));
});

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepositoryImpl(ref.watch(reportRemoteDataSourceProvider));
});

final createReportUseCaseProvider = Provider<CreateReportUseCase>(
  (ref) => CreateReportUseCase(ref.watch(reportRepositoryProvider)),
);
