import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/profile.dart';
import '../providers/profile_providers.dart';

/// Mon profil.
class MyProfileController extends AsyncNotifier<Profile> {
  @override
  Future<Profile> build() => _fetch();

  Future<Profile> _fetch() async {
    final result =
        await ref.read(getMyProfileUseCaseProvider).call(const NoParams());
    return result.match((failure) => throw failure, (p) => p);
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_fetch);
  }

  Future<Either<Failure, Profile>> save(ProfileUpdate update) async {
    final result = await ref.read(updateMyProfileUseCaseProvider).call(update);
    result.match((_) {}, (p) => state = AsyncData(p));
    return result;
  }

  Future<Either<Failure, Profile>> uploadPhoto(String path) async {
    final result = await ref.read(uploadProfilePhotoUseCaseProvider).call(path);
    result.match((_) {}, (p) => state = AsyncData(p));
    return result;
  }
}

final myProfileControllerProvider =
    AsyncNotifierProvider<MyProfileController, Profile>(MyProfileController.new);

/// Fiche publique d'un membre.
final publicProfileProvider =
    FutureProvider.autoDispose.family<Profile, int>((ref, userId) async {
  final result = await ref.watch(getPublicProfileUseCaseProvider).call(userId);
  return result.match((failure) => throw failure, (p) => p);
});
