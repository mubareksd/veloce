import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';

class MapState {
  const MapState({
    this.amenities = const [],
    this.visibleAmenityTypes = const {
      'fuel',
      'parking',
      'car_wash',
      'charging_station',
    },
    this.userLocation,
    this.isDark = false,
    this.satellite = false,
    this.isLoading = false,
    this.error,
  });

  final List<AmenityMarker> amenities;
  final Set<String> visibleAmenityTypes;
  final LatLng? userLocation;
  final bool isDark;
  final bool satellite;
  final bool isLoading;
  final String? error;

  /// Pass `error: () => null` to clear the error.
  MapState copyWith({
    List<AmenityMarker>? amenities,
    Set<String>? visibleAmenityTypes,
    LatLng? userLocation,
    bool? isDark,
    bool? satellite,
    bool? isLoading,
    String? Function()? error,
  }) {
    return MapState(
      amenities: amenities ?? this.amenities,
      visibleAmenityTypes: visibleAmenityTypes ?? this.visibleAmenityTypes,
      userLocation: userLocation ?? this.userLocation,
      isDark: isDark ?? this.isDark,
      satellite: satellite ?? this.satellite,
      isLoading: isLoading ?? this.isLoading,
      error: error != null ? error() : this.error,
    );
  }

  List<AmenityMarker> getFilteredAmenities() {
    return amenities
        .where((amenity) => visibleAmenityTypes.contains(amenity.type))
        .toList();
  }
}
