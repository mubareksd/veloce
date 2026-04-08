import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/route_result.dart';

abstract class RoutingRepository {
  Future<RouteResult> fetchRoute({
    required LatLng start,
    required LatLng end,
    String profile = 'car',
  });
}
