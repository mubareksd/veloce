import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';

class AmenityModel extends AmenityMarker {
  const AmenityModel({
    required super.location,
    required super.type,
    super.name,
    super.provider,
  });

  factory AmenityModel.fromJson(Map<String, dynamic> json) {
    final center = json['center'] as Map<String, dynamic>?;
    final lat = json['lat'] ?? center?['lat'];
    final lon = json['lon'] ?? center?['lon'];
    final tags = json['tags'] as Map<String, dynamic>?;
    final type = _resolveAmenityType(tags);

    if (lat is! num || lon is! num || type == null) {
      throw const FormatException('Invalid amenity payload');
    }

    final name = tags?['name'] as String? ?? tags?['name:en'] as String?;
    final provider = _resolveProvider(tags);

    return AmenityModel(
      location: LatLng(lat.toDouble(), lon.toDouble()),
      type: type,
      name: name,
      provider: provider,
    );
  }

  static String? _resolveProvider(Map<String, dynamic>? tags) {
    final provider = tags?['brand'] as String?;
    if (provider != null && provider.trim().isNotEmpty) {
      return provider.trim();
    }

    final operator = tags?['operator'] as String?;
    if (operator != null && operator.trim().isNotEmpty) {
      return operator.trim();
    }

    return null;
  }

  static String? _resolveAmenityType(Map<String, dynamic>? tags) {
    final amenity = tags?['amenity'] as String?;
    if (amenity == 'fuel' ||
        amenity == 'parking' ||
        amenity == 'car_wash' ||
        amenity == 'charging_station') {
      return amenity;
    }

    // A branded place that is some other amenity, like a bank, is no station.
    if (amenity != null) return null;

    final brand = tags?['brand'] as String?;
    if (brand != null && brand.trim().isNotEmpty) {
      return 'fuel';
    }

    return null;
  }

  AmenityMarker toEntity() => AmenityMarker(
    location: location,
    type: type,
    name: name,
    provider: provider,
  );
}
