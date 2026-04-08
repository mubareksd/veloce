import 'package:latlong2/latlong.dart';

class MapConstants {
  // Addis Ababa center coordinates
  static const LatLng defaultCenter = LatLng(8.9806, 38.7578);
  static const double defaultZoom = 12;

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
