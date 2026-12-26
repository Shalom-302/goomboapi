import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/geo.dart';
import '../entities/availability.dart';

abstract interface class AvailabilityRepository {
  Future<Either<Failure, Availability>> getMine();
  Future<Either<Failure, Availability>> activate(GeoPoint position);
  Future<Either<Failure, Availability>> deactivate();
  Future<Either<Failure, AvailabilityZones>> nearby(GeoPoint from, {int radiusKm = 5});
}
