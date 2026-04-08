import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';

class AmenityModel extends AmenityMarker {
  const AmenityModel({
    required super.location,
    required super.type,
    super.name,
  });

  factory AmenityModel.fromJson(Map<String, dynamic> json) {
    final lat = json['lat'] ?? json['center']?['lat'];
    final lon = json['lon'] ?? json['center']?['lon'];
    final tags = json['tags'] as Map<String, dynamic>?;
    final type = _resolveAmenityType(tags);

    if (lat is! num || lon is! num || type == null) {
      throw const FormatException('Invalid amenity payload');
    }

    final name = tags?['name'] as String? ?? tags?['name:en'] as String?;

    return AmenityModel(
      location: LatLng(lat.toDouble(), lon.toDouble()),
      type: type,
      name: name,
    );
  }

  static String? _resolveAmenityType(Map<String, dynamic>? tags) {
    final amenity = tags?['amenity'] as String?;
    if (amenity == 'fuel' ||
        amenity == 'parking' ||
        amenity == 'car_wash' ||
        amenity == 'charging_station') {
      return amenity;
    }

    final brand = tags?['brand'] as String?;
    if (brand != null && brand.trim().isNotEmpty) {
      return 'fuel';
    }

    return null;
  }

  AmenityMarker toEntity() =>
      AmenityMarker(location: location, type: type, name: name);
}
