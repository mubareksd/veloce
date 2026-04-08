import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/datasources/offline_poi_datasource.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/repositories/amenity_repositoryory.dart';

class AmenityRepositoryImpl implements AmenityRepository {
  AmenityRepositoryImpl({
    required this.dataSource,
    required this.offlineDataSource,
  });
  final AmenityDataSource dataSource;
  final OfflinePoiDataSource offlineDataSource;

  @override
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds) async {
    final offline = await offlineDataSource.fetchAmenities(bounds);
    if (offline.isNotEmpty) {
      return offline.map((model) => model.toEntity()).toList();
    }

    final remote = await dataSource.fetchAmenities(bounds);
    await offlineDataSource.cacheAmenities(remote);
    return remote.map((model) => model.toEntity()).toList();
  }
}
