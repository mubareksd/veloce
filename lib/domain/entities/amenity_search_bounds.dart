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

  String get cacheKey =>
      '${south.toStringAsFixed(4)},${west.toStringAsFixed(4)},${north.toStringAsFixed(4)},${east.toStringAsFixed(4)}';
}
