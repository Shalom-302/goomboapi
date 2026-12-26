import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_datasource.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote);

  final ProfileRemoteDataSource _remote;

  @override
  Future<Either<Failure, Profile>> getMine() => guardRepository(_remote.getMine);

  @override
  Future<Either<Failure, Profile>> updateMine(ProfileUpdate update) =>
      guardRepository(() => _remote.updateMine(update));

  @override
  Future<Either<Failure, Profile>> uploadPhoto(String filePath) =>
      guardRepository(() => _remote.uploadPhoto(filePath));

  @override
  Future<Either<Failure, Profile>> getPublic(int userId) =>
      guardRepository(() => _remote.getPublic(userId));
}
