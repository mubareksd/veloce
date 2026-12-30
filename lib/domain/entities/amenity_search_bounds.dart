import 'dart:math' as math;

class AmenitySearchBounds {
  const AmenitySearchBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  final double south;
  final double west;
  final double north;
  final double east;

  String get cacheKey => [
    south,
    west,
    north,
    east,
  ].map((value) => value.toStringAsFixed(4)).join(',');

  /// Returns bounds grown on every side by [fraction] of their own size.
  AmenitySearchBounds padded(double fraction) {
    final latPadding = (north - south) * fraction;
    final lonPadding = (east - west) * fraction;
    return AmenitySearchBounds(
      south: math.max(-90, south - latPadding),
      west: math.max(-180, west - lonPadding),
      north: math.min(90, north + latPadding),
      east: math.min(180, east + lonPadding),
    );
  }
}
