import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:geolocator/geolocator.dart';

import '../config/app_environment.dart';
import '../error/failures.dart';
import '../utils/geo.dart';

/// Position de l'appareil (CONTRAT §7).
///
/// Demandée au moment du geste, jamais bloquante : un refus ou un GPS
/// éteint revient sous forme de [Failure] au message clair, et l'écran
/// propose une autre voie (« Voir les bara par commune »).
abstract interface class LocationService {
  /// Position actuelle ; demande l'autorisation si elle n'a pas été donnée.
  Future<Either<Failure, GeoPoint>> current();

  /// Vrai si la position peut être lue SANS rien demander à l'utilisateur
  /// (autorisation déjà accordée et localisation allumée).
  Future<bool> canLocateSilently();
}

/// Implémentation réelle : `geolocator`, premier plan seulement.
class GeolocatorLocationService implements LocationService {
  @override
  Future<bool> canLocateSilently() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Either<Failure, GeoPoint>> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const Left(
          ValidationFailure(
            'La localisation du téléphone est désactivée. Activez-la, puis réessayez.',
          ),
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const Left(
          ValidationFailure(
            'GOOMBO n\'a pas accès à votre position. Autorisez la localisation '
            'dans les réglages du téléphone.',
          ),
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return Right(GeoPoint(position.latitude, position.longitude));
    } catch (_) {
      // Délai dépassé : la dernière position connue vaut mieux que rien.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return Right(GeoPoint(last.latitude, last.longitude));
      } catch (_) {}
      return const Left(
        ValidationFailure(
          'Position introuvable pour le moment. Réessayez à l\'extérieur.',
        ),
      );
    }
  }
}

/// Jumeau fictif du mode démonstration : toujours à Angré (Cocody).
class MockLocationService implements LocationService {
  const MockLocationService();

  @override
  Future<bool> canLocateSilently() async => true;

  @override
  Future<Either<Failure, GeoPoint>> current() async => const Right(Geo.angre);
}

final locationServiceProvider = Provider<LocationService>((ref) {
  if (AppEnvironment.useMockData) return const MockLocationService();
  return GeolocatorLocationService();
});

/// Dernière position obtenue pendant cette session de l'application
/// (`null` tant qu'aucun geste ne l'a demandée, ou après un refus).
final lastPositionProvider = StateProvider<GeoPoint?>((ref) => null);
