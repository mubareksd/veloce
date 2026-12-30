import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/route_result.dart';

abstract class RoutingDataSource {
  Future<RouteResult> fetchRoute({
    required LatLng start,
    required LatLng end,
    String profile,
  });
}

class GraphHopperRoutingDataSource implements RoutingDataSource {
  GraphHopperRoutingDataSource({required this.dio, required this.apiKey});

  final Dio dio;
  final String apiKey;

  @override
  Future<RouteResult> fetchRoute({
    required LatLng start,
    required LatLng end,
    String profile = 'car',
  }) async {
    if (apiKey.isEmpty) {
      throw Exception(
        'GraphHopper API key is missing. '
        'Pass --dart-define=GRAPHHOPPER_API_KEY=...',
      );
    }

    final response = await dio.get<dynamic>(
      'https://graphhopper.com/api/1/route',
      queryParameters: {
        'point': [
          '${start.latitude},${start.longitude}',
          '${end.latitude},${end.longitude}',
        ],
        'profile': profile,
        'locale': 'en',
        'points_encoded': false,
        'key': apiKey,
      },
      options: Options(
        responseType: ResponseType.json,
        sendTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
      ),
    );

    final data = response.data as Map<String, dynamic>;
    final paths = data['paths'] as List<dynamic>? ?? [];
    if (paths.isEmpty) {
      throw Exception('No route returned from GraphHopper.');
    }

    final path = paths.first as Map<String, dynamic>;
    final distance = (path['distance'] as num?)?.toDouble() ?? 0;
    final timeMs = (path['time'] as num?)?.toInt() ?? 0;

    final pointsData =
        (path['points'] as Map<String, dynamic>?)?['coordinates']
            as List<dynamic>? ??
        [];

    final points = pointsData
        .whereType<List<dynamic>>()
        .where((coord) => coord.length >= 2)
        .map(
          (coord) => LatLng(
            (coord[1] as num).toDouble(),
            (coord[0] as num).toDouble(),
          ),
        )
        .toList();

    return RouteResult(
      points: points,
      distanceMeters: distance,
      durationSeconds: timeMs ~/ 1000,
    );
  }
}
