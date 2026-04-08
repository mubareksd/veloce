import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';

abstract class AmenityRepository {
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds);
}
