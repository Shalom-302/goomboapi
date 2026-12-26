import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/profile.dart';
import '../repositories/profile_repository.dart';

class GetMyProfileUseCase implements UseCase<Profile, NoParams> {
  const GetMyProfileUseCase(this._repository);
  final ProfileRepository _repository;

  @override
  Future<Either<Failure, Profile>> call(NoParams params) =>
      _repository.getMine();
}

class UpdateMyProfileUseCase implements UseCase<Profile, ProfileUpdate> {
  const UpdateMyProfileUseCase(this._repository);
  final ProfileRepository _repository;

  @override
  Future<Either<Failure, Profile>> call(ProfileUpdate params) async {
    final error = params.validate();
    if (error != null) return Left(ValidationFailure(error));
    return _repository.updateMine(params);
  }
}

class UploadProfilePhotoUseCase implements UseCase<Profile, String> {
  const UploadProfilePhotoUseCase(this._repository);
  final ProfileRepository _repository;

  @override
  Future<Either<Failure, Profile>> call(String params) =>
      _repository.uploadPhoto(params);
}

class GetPublicProfileUseCase implements UseCase<Profile, int> {
  const GetPublicProfileUseCase(this._repository);
  final ProfileRepository _repository;

  @override
  Future<Either<Failure, Profile>> call(int params) =>
      _repository.getPublic(params);
}
