import 'package:latlong2/latlong.dart';
import 'package:veloce/data/datasources/graphhopper_routing_datasource.dart';
import 'package:veloce/domain/entities/route_result.dart';
import 'package:veloce/domain/repositories/routing_repository.dart';

class RoutingRepositoryImpl implements RoutingRepository {
  RoutingRepositoryImpl({required this.dataSource});

  final RoutingDataSource dataSource;

  @override
  Future<RouteResult> fetchRoute({
    required LatLng start,
    required LatLng end,
    String profile = 'car',
  }) {
    return dataSource.fetchRoute(start: start, end: end, profile: profile);
  }
}
