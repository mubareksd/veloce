import 'package:latlong2/latlong.dart';

class MapConstants {
  // Addis Ababa center coordinates
  static const LatLng defaultCenter = LatLng(8.9806, 38.7578);
  static const double defaultZoom = 12;

  /// Below this zoom the view is too large to load places for.
  static const double minAmenityZoom = 11;

  /// Sent to tile servers, whose usage policies require a real app id.
  static const String userAgentPackageName = 'et.kinet.veloce';

  static const String osmAttribution = '© OpenStreetMap contributors';
  static const String cartoAttribution = '© CARTO';
  static const String esriAttribution = 'Imagery © Esri';

  // Basemap URLs
  static const String cartoDarkUrl =
      'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png';
  static const String cartoLightUrl =
      'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png';
  static const String arcGisSatelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

  // Amenity types
  static const List<String> amenityTypes = [
    'fuel',
    'parking',
    'car_wash',
    'charging_station',
  ];
}
