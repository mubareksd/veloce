import 'dart:developer';

import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/datasources/offline_poi_datasource.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';

/// Serves amenities from the cache while it is fresh, and from the network
/// otherwise. An out-of-date cache is still used when the network fails.
class AmenityRepositoryImpl implements AmenityRepository {
  AmenityRepositoryImpl({
    required this.dataSource,
    required this.offlineDataSource,
  });

  static const cacheMaxAge = Duration(days: 7);

  /// Extra area downloaded around the view so small pans need no new request.
  static const _padding = 0.25;

  final AmenityDataSource dataSource;
  final OfflinePoiDataSource offlineDataSource;

  @override
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds) async {
    final area = bounds.padded(_padding);

    if (await _isFresh(bounds)) {
      final cached = await _readCache(area);
      if (cached != null) return _toEntities(cached);
    }

    final List<AmenityModel> remote;
    try {
      remote = await dataSource.fetchAmenities(area);
    } on Object {
      final stale = await _readCache(area);
      if (stale != null && stale.isNotEmpty) return _toEntities(stale);
      rethrow;
    }

    await _writeCache(area, remote);
    return _toEntities(remote);
  }

  // The cache is optional: sqflite has no web, Windows or Linux support, and a
  // broken database must not stop places from loading.

  Future<bool> _isFresh(AmenitySearchBounds bounds) async {
    try {
      return await offlineDataSource.hasFreshCoverage(
        bounds,
        maxAge: cacheMaxAge,
      );
    } on Object catch (error) {
      log('Amenity cache unavailable', error: error);
      return false;
    }
  }

  Future<List<AmenityModel>?> _readCache(AmenitySearchBounds bounds) async {
    try {
      return await offlineDataSource.fetchAmenities(bounds);
    } on Object catch (error) {
      log('Could not read the amenity cache', error: error);
      return null;
    }
  }

  Future<void> _writeCache(
    AmenitySearchBounds bounds,
    List<AmenityModel> amenities,
  ) async {
    try {
      await offlineDataSource.cacheAmenities(bounds, amenities);
    } on Object catch (error) {
      log('Could not write the amenity cache', error: error);
    }
  }

  List<AmenityMarker> _toEntities(List<AmenityModel> models) =>
      models.map((model) => model.toEntity()).toList();
}
