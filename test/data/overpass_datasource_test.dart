import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _node(Map<String, String> tags) => {
  'type': 'node',
  'lat': 9.0,
  'lon': 38.8,
  'tags': tags,
};

void main() {
  late FakeHttpAdapter adapter;

  OverpassAmenityDataSource build(List<Object?> replies) {
    adapter = FakeHttpAdapter(replies);
    return OverpassAmenityDataSource(dio: Dio()..httpClientAdapter = adapter);
  }

  test('parses nodes, and ways through their center', () async {
    final source = build([
      {
        'elements': [
          _node({'amenity': 'fuel', 'name': 'Bole', 'brand': 'Total'}),
          {
            'type': 'way',
            'center': {'lat': 9.01, 'lon': 38.81},
            'tags': {'amenity': 'parking', 'operator': 'City'},
          },
        ],
      },
    ]);

    final result = await source.fetchAmenities(addis);

    expect(result.map((e) => e.type), ['fuel', 'parking']);
    expect(result.first.name, 'Bole');
    expect(result.map((e) => e.provider), ['Total', 'City']);
    expect(result.last.location.latitude, 9.01);
  });

  test('an area without places is an empty result, not an error', () async {
    final source = build([
      {'elements': <Object>[]},
    ]);

    expect(await source.fetchAmenities(addis), isEmpty);
    expect(adapter.requests, hasLength(1));
  });

  test('tries the next server after a failure or a timeout remark', () async {
    final source = build([
      null,
      {
        'elements': <Object>[],
        'remark': 'runtime error: Query timed out',
      },
      {
        'elements': [
          _node({'amenity': 'car_wash'}),
        ],
      },
    ]);

    expect(await source.fetchAmenities(addis), hasLength(1));
    expect(adapter.requests.map((r) => r.uri.host).toSet(), hasLength(3));
  });

  test('throws when every server fails', () {
    final source = build([null, null, null]);
    expect(source.fetchAmenities(addis), throwsException);
  });

  test('a branded bank is not a fuel station', () async {
    final source = build([
      {
        'elements': [
          _node({'amenity': 'bank', 'brand': 'Global Bank'}),
          _node({'brand': 'NOC'}),
        ],
      },
    ]);

    final result = await source.fetchAmenities(addis);

    expect(result.single.provider, 'NOC');
    expect(result.single.type, 'fuel');
  });
}
