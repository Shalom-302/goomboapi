import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/catalog.dart';
import 'catalog_remote_datasource.dart';

/// Référentiels du mode démonstration (catalogue complet embarqué).
class CatalogMockDataSource implements CatalogRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<JobCategory>> getCategories() async {
    await _store.wait();
    return List.of(_store.categories);
  }

  @override
  Future<List<JobType>> getJobTypes() async {
    await _store.wait();
    return List.of(_store.jobTypes);
  }

  @override
  Future<List<Skill>> getSkills() async {
    await _store.wait();
    return List.of(_store.skills);
  }

  @override
  Future<List<CommuneRef>> getCommunes() async {
    await _store.wait();
    return [
      for (final c in Commune.values)
        CommuneRef(
          value: c.apiValue,
          label: c.label,
          latitude: c.latitude,
          longitude: c.longitude,
        ),
    ];
  }
}
