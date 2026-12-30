import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

@immutable
class AmenityMarker {
  const AmenityMarker({
    required this.location,
    required this.type,
    this.name,
    this.provider,
  });
  final LatLng location;
  final String type; // fuel, parking, car_wash, charging_station
  final String? name;
  final String? provider;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AmenityMarker &&
          runtimeType == other.runtimeType &&
          location == other.location &&
          type == other.type &&
          name == other.name &&
          provider == other.provider;

  @override
  int get hashCode =>
      location.hashCode ^ type.hashCode ^ name.hashCode ^ provider.hashCode;
}
