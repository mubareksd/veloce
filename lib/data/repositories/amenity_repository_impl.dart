import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';

class AmenityRepositoryImpl implements AmenityRepository {
  AmenityRepositoryImpl({required this.dataSource});
  final AmenityDataSource dataSource;

  @override
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds) async {
    try {
      final models = await dataSource.fetchAmenities(bounds);
      return models.map((model) => model.toEntity()).toList();
    } catch (e) {
      rethrow;
    }
  }
}
