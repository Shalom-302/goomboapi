import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/app_theme.dart';
import '../../core/utils/geo.dart';

/// Carte OpenStreetMap de l'application (CONTRAT §7).
///
/// Tuiles publiques sans clé, attribution « © OpenStreetMap » toujours
/// visible. Sans réseau (mode démonstration), les tuiles ne s'affichent pas
/// mais les marqueurs et les zones restent dessinés sur un fond neutre.
class AppMap extends StatelessWidget {
  const AppMap({
    super.key,
    required this.center,
    this.zoom = 14,
    this.markers = const [],
    this.circles = const [],
    this.onTap,
    this.interactive = true,
    this.controller,
  });

  static const String tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgent = 'ci.goombo.goombo';

  final GeoPoint center;
  final double zoom;
  final List<Marker> markers;
  final List<CircleMarker> circles;
  final ValueChanged<GeoPoint>? onTap;
  final bool interactive;
  final MapController? controller;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: LatLng(center.latitude, center.longitude),
        initialZoom: zoom,
        minZoom: 9,
        maxZoom: 18,
        backgroundColor: AppColors.infoBg,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onTap: onTap == null
            ? null
            : (_, point) => onTap!(GeoPoint(point.latitude, point.longitude)),
      ),
      children: [
        TileLayer(
          urlTemplate: tileUrl,
          userAgentPackageName: userAgent,
          maxNativeZoom: 19,
        ),
        if (circles.isNotEmpty) CircleLayer(circles: circles),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
        const Align(
          alignment: Alignment.bottomRight,
          child: _Attribution(),
        ),
      ],
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        '© OpenStreetMap',
        style: TextStyle(fontSize: 10.5, color: AppColors.ink),
      ),
    );
  }
}

/// Point d'un bara sur la carte : pastille au montant, touchable.
Marker jobMarker({
  required GeoPoint point,
  required String label,
  VoidCallback? onTap,
  bool highlighted = false,
}) {
  return Marker(
    point: LatLng(point.latitude, point.longitude),
    width: 92,
    height: 34,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: highlighted ? AppColors.primaryDark : AppColors.primary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

/// Ma position (ou le point choisi) : un simple repère.
Marker pinMarker(GeoPoint point, {IconData icon = Icons.my_location_rounded}) {
  return Marker(
    point: LatLng(point.latitude, point.longitude),
    width: 36,
    height: 36,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
      child: Icon(icon, color: AppColors.primary, size: 20),
    ),
  );
}

/// Zone approximative (position floutée d'un bara, maille de disponibilité).
CircleMarker zoneCircle(
  GeoPoint center, {
  double radiusM = 300,
  Color color = AppColors.primary,
}) {
  return CircleMarker(
    point: LatLng(center.latitude, center.longitude),
    radius: radiusM,
    useRadiusInMeter: true,
    color: color.withValues(alpha: 0.18),
    borderColor: color.withValues(alpha: 0.6),
    borderStrokeWidth: 1.5,
  );
}
