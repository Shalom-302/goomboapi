import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Un point géographique (degrés décimaux).
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  List<Object?> get props => [latitude, longitude];
}

/// Calculs géographiques, miroir de `geo_service` du backend (CONTRAT §4,
/// « Confidentialité des positions »). Le serveur fait foi : ces fonctions
/// servent au mode démonstration et à l'affichage.
class Geo {
  const Geo._();

  /// Point de référence de la démonstration : Angré (Cocody).
  static const GeoPoint angre = GeoPoint(5.3960, -3.9905);

  /// Maille de la position floutée d'un bara (≈ 550 m).
  static const double jobCell = 0.005;

  /// Maille des zones de disponibilité (≈ 1,1 km).
  static const double zoneCell = 0.01;

  static const double _earthRadiusM = 6371000;

  /// Distance haversine en mètres.
  static double haversineM(GeoPoint a, GeoPoint b) {
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(b.latitude - a.latitude);
    final dLng = rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitude)) *
            math.cos(rad(b.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Distance servie : arrondie à la centaine de mètres, 100 au minimum.
  static int roundDistance(num meters) {
    final rounded = (meters / 100).round() * 100;
    return rounded < 100 ? 100 : rounded;
  }

  /// Centre de la maille de [cell] degrés qui contient [point] : c'est la
  /// position « floutée » (0,005° pour un bara, 0,01° pour une zone).
  static GeoPoint gridCenter(GeoPoint point, double cell) {
    double snap(double v) =>
        double.parse((((v / cell).floor() + 0.5) * cell).toStringAsFixed(6));
    return GeoPoint(snap(point.latitude), snap(point.longitude));
  }

  /// Point situé à [meters] de [origin] dans la direction [bearingDeg]
  /// (0 = nord), comme `_offset` du jeu de démonstration du backend.
  static GeoPoint offset(GeoPoint origin, double meters, double bearingDeg) {
    final bearing = bearingDeg * math.pi / 180;
    final dLat = meters * math.cos(bearing) / 111320;
    final dLng = meters *
        math.sin(bearing) /
        (111320 * math.cos(origin.latitude * math.pi / 180));
    return GeoPoint(
      double.parse((origin.latitude + dLat).toStringAsFixed(6)),
      double.parse((origin.longitude + dLng).toStringAsFixed(6)),
    );
  }
}
