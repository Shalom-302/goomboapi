import '../../../../shared/mock/mock_store.dart';
import '../../domain/entities/profile.dart';
import 'profile_remote_datasource.dart';

class ProfileMockDataSource implements ProfileRemoteDataSource {
  final MockStore _store = MockStore.instance;

  @override
  Future<Profile> getMine() async {
    await _store.wait();
    return _store.profileOf(_store.me, mine: true);
  }

  @override
  Future<Profile> updateMine(ProfileUpdate update) async {
    await _store.wait();
    return _store.updateProfile(_store.me, update);
  }

  @override
  Future<Profile> uploadPhoto(String filePath) async {
    await _store.wait();
    final me = _store.me;
    // La photo reste sur l'appareil : `file:` désigne un fichier local.
    _store.member(me).photoUrl = 'file:$filePath';
    return _store.profileOf(me, mine: true);
  }

  @override
  Future<Profile> getPublic(int userId) async {
    await _store.wait();
    _store.me;
    return _store.publicProfile(userId);
  }
}
