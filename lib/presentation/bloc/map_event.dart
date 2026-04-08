import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

sealed class MapEvent {
  const MapEvent();
}

final class MapPreferencesLoadRequested extends MapEvent {
  const MapPreferencesLoadRequested();
}

final class MapAmenitiesFetchRequested extends MapEvent {
  const MapAmenitiesFetchRequested(this.bounds);
  final AmenitySearchBounds bounds;
}

final class MapUserLocationUpdated extends MapEvent {
  const MapUserLocationUpdated(this.location);
  final LatLng location;
}

final class MapDarkModeSet extends MapEvent {
  const MapDarkModeSet({required this.isDark});
  final bool isDark;
}

final class MapSatelliteModeSet extends MapEvent {
  const MapSatelliteModeSet({required this.satellite});
  final bool satellite;
}

final class MapAmenityTypeToggled extends MapEvent {
  const MapAmenityTypeToggled(this.type);
  final String type;
}
