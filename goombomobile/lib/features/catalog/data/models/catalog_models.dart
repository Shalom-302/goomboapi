import '../../domain/entities/catalog.dart';

/// Lecture JSON des référentiels (CONTRAT §5 bis).
class CatalogModels {
  const CatalogModels._();

  static Map<String, dynamic> _map(dynamic json) =>
      (json as Map).cast<String, dynamic>();

  static JobCategory category(dynamic json) {
    final m = _map(json);
    return JobCategory(
      id: (m['id'] as num).toInt(),
      name: m['name'] as String? ?? '',
      slug: m['slug'] as String? ?? '',
    );
  }

  static Skill skill(dynamic json) {
    final m = _map(json);
    return Skill(id: (m['id'] as num).toInt(), name: m['name'] as String? ?? '');
  }

  static JobType jobType(dynamic json) {
    final m = _map(json);
    return JobType(
      id: (m['id'] as num).toInt(),
      name: m['name'] as String? ?? '',
      categoryId: (m['category_id'] as num?)?.toInt() ?? 0,
    );
  }

  static CommuneRef commune(dynamic json) {
    final m = _map(json);
    return CommuneRef(
      value: m['value'] as String? ?? '',
      label: m['label'] as String? ?? '',
      latitude: (m['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (m['longitude'] as num?)?.toDouble() ?? 0,
    );
  }

  static List<T> list<T>(dynamic json, T Function(dynamic) item) =>
      [for (final e in (json as List? ?? const [])) item(e)];
}
