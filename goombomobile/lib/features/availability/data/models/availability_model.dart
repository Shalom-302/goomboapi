import '../../../../core/utils/api_date.dart';
import '../../domain/entities/availability.dart';

class AvailabilityModel {
  const AvailabilityModel._();

  static Availability fromJson(dynamic json, {DateTime? now}) {
    final m = (json as Map).cast<String, dynamic>();
    return Availability(
      isActive: m['status'] == 'active',
      startedAt: parseApiDate(m['started_at']),
      expiresAt: parseApiDate(m['expires_at']),
      remainingSeconds: (m['remaining_seconds'] as num?)?.toInt() ?? 0,
      durationMinutes: (m['duration_minutes'] as num?)?.toInt() ?? 120,
      radiusKm: (m['radius_km'] as num?)?.toInt() ?? 5,
      readAt: now ?? DateTime.now(),
    );
  }

  static AvailabilityZones zonesFromJson(dynamic json) {
    final m = (json as Map).cast<String, dynamic>();
    return AvailabilityZones(
      count: (m['count'] as num?)?.toInt() ?? 0,
      zones: [
        for (final z in (m['zones'] as List? ?? const []))
          AvailabilityZone(
            latitude: ((z as Map)['latitude'] as num).toDouble(),
            longitude: (z['longitude'] as num).toDouble(),
            count: (z['count'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }
}
