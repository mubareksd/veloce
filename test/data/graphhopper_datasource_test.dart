import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:veloce/data/datasources/graphhopper_routing_datasource.dart';

import '../helpers/fakes.dart';

void main() {
  const start = LatLng(9, 38.7);
  const end = LatLng(9.1, 38.8);

  test('sends both points and reads the route', () async {
    final adapter = FakeHttpAdapter([
      {
        'paths': [
          {
            'distance': 1500.5,
            'time': 90000,
            'points': {
              'coordinates': [
                [38.7, 9.0],
                [38.8, 9.1],
              ],
            },
          },
        ],
      },
    ]);
    final source = GraphHopperRoutingDataSource(
      dio: Dio()..httpClientAdapter = adapter,
      apiKey: 'key',
    );

    final route = await source.fetchRoute(start: start, end: end);

    expect(route.points, [start, end]);
    expect(route.distanceMeters, 1500.5);
    expect(route.durationSeconds, 90);
    expect(adapter.requests.single.uri.queryParametersAll['point'], [
      '9.0,38.7',
      '9.1,38.8',
    ]);
  });

  test('fails without a key', () {
    final source = GraphHopperRoutingDataSource(dio: Dio(), apiKey: '');
    expect(source.fetchRoute(start: start, end: end), throwsException);
  });
}
