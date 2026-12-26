import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/profile.dart';

abstract interface class ProfileRepository {
  Future<Either<Failure, Profile>> getMine();
  Future<Either<Failure, Profile>> updateMine(ProfileUpdate update);
  Future<Either<Failure, Profile>> uploadPhoto(String filePath);
  Future<Either<Failure, Profile>> getPublic(int userId);
}
