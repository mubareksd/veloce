import 'package:dio/dio.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/repositories/amenity_repository_impl.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';

class ServiceLocator {
  factory ServiceLocator() {
    return _instance;
  }

  ServiceLocator._internal();
  static final ServiceLocator _instance = ServiceLocator._internal();

  late Dio _dio;
  late OverpassAmenityDataSource _amenityDataSource;
  late AmenityRepository _amenityRepository;

  void setup() {
    _dio = Dio();
    _amenityDataSource = OverpassAmenityDataSource(dio: _dio);
    _amenityRepository = AmenityRepositoryImpl(dataSource: _amenityDataSource);
  }

  Dio get dio => _dio;
  OverpassAmenityDataSource get amenityDataSource => _amenityDataSource;
  AmenityRepository get amenityRepository => _amenityRepository;
}

final serviceLocator = ServiceLocator();
