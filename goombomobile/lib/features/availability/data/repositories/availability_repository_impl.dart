import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/geo.dart';
import '../../domain/entities/availability.dart';
import '../../domain/repositories/availability_repository.dart';
import '../datasources/availability_remote_datasource.dart';

class AvailabilityRepositoryImpl implements AvailabilityRepository {
  AvailabilityRepositoryImpl(this._remote);

  final AvailabilityRemoteDataSource _remote;

  @override
  Future<Either<Failure, Availability>> getMine() =>
      guardRepository(_remote.getMine);

  @override
  Future<Either<Failure, Availability>> activate(GeoPoint position) =>
      guardRepository(() => _remote.activate(position));

  @override
  Future<Either<Failure, Availability>> deactivate() =>
      guardRepository(_remote.deactivate);

  @override
  Future<Either<Failure, AvailabilityZones>> nearby(GeoPoint from, {int radiusKm = 5}) =>
      guardRepository(() => _remote.nearby(from, radiusKm: radiusKm));
}
