import 'package:equatable/equatable.dart';

/// Ma disponibilité (CONTRAT §5 bis). « Disponible » se lit sur [isActive]
/// ET sur l'échéance : une session échue n'est plus une disponibilité.
class Availability extends Equatable {
  const Availability({
    required this.isActive,
    this.startedAt,
    this.expiresAt,
    this.remainingSeconds = 0,
    this.durationMinutes = 120,
    this.radiusKm = 5,
    this.readAt,
  });

  const Availability.off({this.durationMinutes = 120, this.radiusKm = 5})
      : isActive = false,
        startedAt = null,
        expiresAt = null,
        remainingSeconds = 0,
        readAt = null;

  final bool isActive;
  final DateTime? startedAt;
  final DateTime? expiresAt;

  /// Secondes restantes au moment de la lecture ([readAt]).
  final int remainingSeconds;

  /// Durée d'une session (réglage du serveur, 120 minutes).
  final int durationMinutes;

  /// Rayon initial de diffusion des bara.
  final int radiusKm;

  /// Heure du téléphone quand la réponse a été lue : le compte à rebours
  /// part de là, sans dépendre de l'horloge du serveur.
  final DateTime? readAt;

  /// Temps restant à l'instant [now] (zéro si indisponible ou échue).
  Duration remainingAt(DateTime now) {
    if (!isActive) return Duration.zero;
    final base = readAt;
    final left = base == null
        ? Duration(seconds: remainingSeconds)
        : Duration(seconds: remainingSeconds) - now.difference(base);
    return left.isNegative ? Duration.zero : left;
  }

  /// Disponible à l'instant [now] : session active ET non échue.
  bool isAvailableAt(DateTime now) =>
      isActive && remainingAt(now) > Duration.zero;

  /// « Prolonger de 2 h » : libellé d'après le réglage du serveur.
  String get extendLabel {
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    if (h == 0) return 'Prolonger de $m min';
    return m == 0 ? 'Prolonger de $h h' : 'Prolonger de $h h $m';
  }

  @override
  List<Object?> get props => [
        isActive, startedAt, expiresAt, remainingSeconds, durationMinutes,
        radiusKm, readAt,
      ];
}

/// Une maille de disponibilité : son centre et le nombre de goomboistes.
class AvailabilityZone extends Equatable {
  const AvailabilityZone({
    required this.latitude,
    required this.longitude,
    required this.count,
  });

  final double latitude;
  final double longitude;
  final int count;

  @override
  List<Object?> get props => [latitude, longitude, count];
}

/// Goomboistes disponibles autour d'un point, par mailles (jamais de
/// position exacte ni d'identifiant).
class AvailabilityZones extends Equatable {
  const AvailabilityZones({this.count = 0, this.zones = const []});

  final int count;
  final List<AvailabilityZone> zones;

  @override
  List<Object?> get props => [count, zones];
}
