import '../../../../core/utils/geo.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/availability.dart';
import 'availability_remote_datasource.dart';

class AvailabilityMockDataSource implements AvailabilityRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<Availability> getMine() async {
    await _store.wait();
    return _store.availabilityOf(_store.me);
  }

  @override
  Future<Availability> activate(GeoPoint position) async {
    await _store.wait();
    return _store.activateAvailability(_store.me, position);
  }

  @override
  Future<Availability> deactivate() async {
    await _store.wait();
    return _store.deactivateAvailability(_store.me);
  }

  @override
  Future<AvailabilityZones> nearby(GeoPoint from, {int radiusKm = 5}) async {
    await _store.wait();
    return _store.availabilityZones(_store.me, from, radiusKm);
  }
}
