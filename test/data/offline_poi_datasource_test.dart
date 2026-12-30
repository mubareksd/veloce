import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:veloce/data/datasources/offline_poi_datasource.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

import '../helpers/fakes.dart';

const _week = Duration(days: 7);

void main() {
  late SqfliteOfflinePoiDataSource source;
  late DateTime now;

  setUp(() {
    now = DateTime(2026);
    source = SqfliteOfflinePoiDataSource(
      factory: createDatabaseFactoryFfi(noIsolate: true),
      path: inMemoryDatabasePath,
      now: () => now,
    );
  });

  const unnamed = AmenityModel(location: LatLng(9, 38.8), type: 'parking');

  test('does not duplicate places that have no name', () async {
    await source.cacheAmenities(addis, [unnamed, unnamed]);
    await source.cacheAmenities(addis, [unnamed]);

    final cached = await source.fetchAmenities(addis);
    expect(cached.single.name, isNull);
    expect(cached.single.provider, isNull);
  });

  test('forgets places that are gone from a new download', () async {
    await source.cacheAmenities(addis, [unnamed]);
    await source.cacheAmenities(addis, []);

    expect(await source.fetchAmenities(addis), isEmpty);
  });

  test('covers a view only when it is fully inside a download', () async {
    await source.cacheAmenities(addis, []);

    Future<bool> covered(AmenitySearchBounds bounds) =>
        source.hasFreshCoverage(bounds, maxAge: _week);

    expect(await covered(addis), isTrue);
    expect(await covered(addis.padded(-0.1)), isTrue);
    expect(await covered(addis.padded(0.1)), isFalse);
  });

  test('coverage expires', () async {
    await source.cacheAmenities(addis, [unnamed]);
    now = now.add(const Duration(days: 8));

    expect(await source.hasFreshCoverage(addis, maxAge: _week), isFalse);
    expect(await source.fetchAmenities(addis), hasLength(1));
  });

  test('replaces the first version of the cache', () async {
    final factory = createDatabaseFactoryFfi(noIsolate: true);
    final path = '${await factory.getDatabasesPath()}/upgrade_test.db';
    await factory.deleteDatabase(path);
    addTearDown(() => factory.deleteDatabase(path));
    final old = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE amenity_cache(id INTEGER, updated_at INTEGER NOT NULL)',
        ),
      ),
    );
    await old.close();

    final upgraded = SqfliteOfflinePoiDataSource(factory: factory, path: path);
    await upgraded.cacheAmenities(addis, [unnamed]);

    expect(await upgraded.fetchAmenities(addis), hasLength(1));
  });
}
