import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/datasources/offline_poi_datasource.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/data/repositories/amenity_repository_impl.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

import '../helpers/fakes.dart';

const _old = AmenityModel(location: LatLng(9, 38.8), type: 'fuel', name: 'old');
const _new = AmenityModel(location: LatLng(9, 38.8), type: 'fuel', name: 'new');

class _Remote implements AmenityDataSource {
  bool fails = false;
  int calls = 0;

  @override
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds) async {
    calls++;
    if (fails) throw Exception('offline');
    return [_new];
  }
}

class _Cache implements OfflinePoiDataSource {
  bool fresh = false;
  bool broken = false;
  List<AmenityModel> rows = [];

  void _check() {
    if (broken) throw UnsupportedError('no sqflite here');
  }

  @override
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds _) async {
    _check();
    return rows;
  }

  @override
  Future<bool> hasFreshCoverage(
    AmenitySearchBounds _, {
    required Duration maxAge,
  }) async {
    _check();
    return fresh;
  }

  @override
  Future<void> cacheAmenities(
    AmenitySearchBounds _,
    List<AmenityModel> amenities,
  ) async {
    _check();
    rows = amenities;
  }
}

void main() {
  late _Remote remote;
  late _Cache cache;
  late AmenityRepositoryImpl repository;

  setUp(() {
    remote = _Remote();
    cache = _Cache();
    repository = AmenityRepositoryImpl(
      dataSource: remote,
      offlineDataSource: cache,
    );
  });

  Future<List<String?>> names() async =>
      (await repository.fetchAmenities(addis)).map((e) => e.name).toList();

  test('uses a fresh cache without the network', () async {
    cache
      ..fresh = true
      ..rows = [_old];

    expect(await names(), ['old']);
    expect(remote.calls, 0);
  });

  test('downloads when the cache only covers part of the view', () async {
    cache.rows = [_old];

    expect(await names(), ['new']);
    expect(cache.rows, [_new]);
  });

  test('falls back to old places when offline', () async {
    remote.fails = true;
    cache.rows = [_old];

    expect(await names(), ['old']);
  });

  test('reports the failure when offline with nothing cached', () {
    remote.fails = true;
    expect(names(), throwsException);
  });

  test('works without a usable cache', () async {
    cache.broken = true;
    expect(await names(), ['new']);
  });
}
