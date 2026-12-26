import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/geo.dart';
import '../entities/availability.dart';
import '../repositories/availability_repository.dart';

class GetMyAvailabilityUseCase implements UseCase<Availability, NoParams> {
  const GetMyAvailabilityUseCase(this._repository);
  final AvailabilityRepository _repository;

  @override
  Future<Either<Failure, Availability>> call(NoParams params) =>
      _repository.getMine();
}

/// « Je suis disponible » et « Prolonger » : même appel, la session est
/// créée ou renouvelée avec la position du moment.
class ActivateAvailabilityUseCase implements UseCase<Availability, GeoPoint> {
  const ActivateAvailabilityUseCase(this._repository);
  final AvailabilityRepository _repository;

  @override
  Future<Either<Failure, Availability>> call(GeoPoint params) =>
      _repository.activate(params);
}

class DeactivateAvailabilityUseCase implements UseCase<Availability, NoParams> {
  const DeactivateAvailabilityUseCase(this._repository);
  final AvailabilityRepository _repository;

  @override
  Future<Either<Failure, Availability>> call(NoParams params) =>
      _repository.deactivate();
}

class GetAvailabilityZonesUseCase
    implements UseCase<AvailabilityZones, AvailabilityZonesParams> {
  const GetAvailabilityZonesUseCase(this._repository);
  final AvailabilityRepository _repository;

  @override
  Future<Either<Failure, AvailabilityZones>> call(AvailabilityZonesParams params) =>
      _repository.nearby(params.from, radiusKm: params.radiusKm);
}

class AvailabilityZonesParams extends Equatable {
  const AvailabilityZonesParams(this.from, {this.radiusKm = 5});

  final GeoPoint from;
  final int radiusKm;

  @override
  List<Object?> get props => [from, radiusKm];
}
