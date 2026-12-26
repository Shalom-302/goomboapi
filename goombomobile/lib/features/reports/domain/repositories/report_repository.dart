import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/report.dart';

abstract interface class ReportRepository {
  Future<Either<Failure, Report>> create(ReportDraft draft);
}
