import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

abstract class AmenityRepository {
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds);
}
