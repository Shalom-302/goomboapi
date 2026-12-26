import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/report.dart';
import '../repositories/report_repository.dart';

class CreateReportUseCase implements UseCase<Report, ReportDraft> {
  const CreateReportUseCase(this._repository);
  final ReportRepository _repository;

  @override
  Future<Either<Failure, Report>> call(ReportDraft params) async {
    final error = params.validate();
    if (error != null) return Left(ValidationFailure(error));
    return _repository.create(params);
  }
}
