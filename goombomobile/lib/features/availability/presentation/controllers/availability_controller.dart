import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/availability.dart';
import '../providers/availability_providers.dart';

/// Ma disponibilité : « Je suis disponible », « Prolonger », « Me rendre
/// indisponible ».
class AvailabilityController extends AsyncNotifier<Availability> {
  @override
  Future<Availability> build() => _fetch();

  Future<Availability> _fetch() async {
    final result =
        await ref.read(getMyAvailabilityUseCaseProvider).call(const NoParams());
    return result.match((failure) => throw failure, (a) => a);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetch);
  }

  /// Active ou prolonge : la position est demandée à ce moment-là. Sans
  /// position, pas de disponibilité (le message dit pourquoi).
  Future<Either<Failure, Availability>> activate() async {
    final located = await ref.read(locationServiceProvider).current();
    final point = located.toNullable();
    if (point == null) {
      return Left(
        located.getLeft().toNullable() ??
            const ValidationFailure('Position introuvable.'),
      );
    }
    ref.read(lastPositionProvider.notifier).state = point;
    final result = await ref.read(activateAvailabilityUseCaseProvider).call(point);
    result.match((_) {}, (a) => state = AsyncData(a));
    return result;
  }

  Future<Either<Failure, Availability>> deactivate() async {
    final result = await ref
        .read(deactivateAvailabilityUseCaseProvider)
        .call(const NoParams());
    result.match((_) {}, (a) => state = AsyncData(a));
    return result;
  }
}

final availabilityControllerProvider =
    AsyncNotifierProvider<AvailabilityController, Availability>(
  AvailabilityController.new,
);
