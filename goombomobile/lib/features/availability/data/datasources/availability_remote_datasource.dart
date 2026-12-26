import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/geo.dart';
import '../../domain/entities/availability.dart';
import '../models/availability_model.dart';

abstract interface class AvailabilityRemoteDataSource {
  Future<Availability> getMine();
  Future<Availability> activate(GeoPoint position);
  Future<Availability> deactivate();
  Future<AvailabilityZones> nearby(GeoPoint from, {int radiusKm = 5});
}

class AvailabilityRemoteDataSourceImpl implements AvailabilityRemoteDataSource {
  AvailabilityRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Availability> getMine() async {
    try {
      final response = await _dio.get(ApiEndpoints.myAvailability);
      return AvailabilityModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Availability> activate(GeoPoint position) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.activateAvailability,
        data: {'latitude': position.latitude, 'longitude': position.longitude},
      );
      return AvailabilityModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Availability> deactivate() async {
    try {
      final response = await _dio.post(ApiEndpoints.deactivateAvailability);
      return AvailabilityModel.fromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<AvailabilityZones> nearby(GeoPoint from, {int radiusKm = 5}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.availabilityNearby,
        queryParameters: {
          'lat': from.latitude,
          'lng': from.longitude,
          'radius_km': radiusKm,
        },
      );
      return AvailabilityModel.zonesFromJson(response.data);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
