import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

abstract class OfflinePoiDataSource {
  /// Returns every cached amenity inside [bounds], however old it is.
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds);

  /// Whether one download newer than [maxAge] covers all of [bounds].
  Future<bool> hasFreshCoverage(
    AmenitySearchBounds bounds, {
    required Duration maxAge,
  });

  /// Replaces what is cached inside [bounds] with [amenities].
  Future<void> cacheAmenities(
    AmenitySearchBounds bounds,
    List<AmenityModel> amenities,
  );
}

class SqfliteOfflinePoiDataSource implements OfflinePoiDataSource {
  SqfliteOfflinePoiDataSource({
    DatabaseFactory? factory,
    String? path,
    DateTime Function() now = DateTime.now,
  }) : _factory = factory,
       _path = path,
       _now = now;

  static const _inBounds = 'lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?';

  final DatabaseFactory? _factory;
  final String? _path;
  final DateTime Function() _now;

  Future<Database>? _db;

  Future<Database> get _database async {
    try {
      return await (_db ??= _open());
    } on Object {
      // Let the next call try again instead of keeping the failed future.
      _db = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final path =
        _path ?? p.join(await factory.getDatabasesPath(), 'veloce_poi.db');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) => _createTables(db),
        onUpgrade: (db, _, _) async {
          // It is only a cache, so rebuild it instead of migrating rows.
          await db.execute('DROP TABLE IF EXISTS amenity_cache');
          await db.execute('DROP TABLE IF EXISTS cached_area');
          await _createTables(db);
        },
      ),
    );
  }

  Future<void> _createTables(Database db) async {
    // SQLite treats NULLs as distinct in UNIQUE constraints, so a missing name
    // or provider is stored as an empty string to keep duplicates out.
    await db.execute('''
      CREATE TABLE amenity_cache(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        lat REAL NOT NULL,
        lon REAL NOT NULL,
        type TEXT NOT NULL,
        name TEXT NOT NULL DEFAULT '',
        provider TEXT NOT NULL DEFAULT '',
        UNIQUE(lat, lon, type, name, provider)
      )
    ''');
    await db.execute('''
      CREATE TABLE cached_area(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        south REAL NOT NULL,
        west REAL NOT NULL,
        north REAL NOT NULL,
        east REAL NOT NULL,
        fetched_at INTEGER NOT NULL
      )
    ''');
  }

  @override
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds) async {
    final db = await _database;
    final rows = await db.query(
      'amenity_cache',
      where: _inBounds,
      whereArgs: _args(bounds),
    );

    return rows.map((row) {
      return AmenityModel(
        location: LatLng(
          (row['lat']! as num).toDouble(),
          (row['lon']! as num).toDouble(),
        ),
        type: row['type']! as String,
        name: _emptyToNull(row['name']! as String),
        provider: _emptyToNull(row['provider']! as String),
      );
    }).toList();
  }

  @override
  Future<bool> hasFreshCoverage(
    AmenitySearchBounds bounds, {
    required Duration maxAge,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'cached_area',
      columns: ['id'],
      where:
          'south <= ? AND north >= ? AND west <= ? AND east >= ? '
          'AND fetched_at >= ?',
      whereArgs: [
        bounds.south,
        bounds.north,
        bounds.west,
        bounds.east,
        _now().subtract(maxAge).millisecondsSinceEpoch,
      ],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  @override
  Future<void> cacheAmenities(
    AmenitySearchBounds bounds,
    List<AmenityModel> amenities,
  ) async {
    final db = await _database;
    await db.transaction((txn) async {
      final batch = txn.batch()
        ..delete('amenity_cache', where: _inBounds, whereArgs: _args(bounds))
        // The new download supersedes any older one it fully contains.
        ..delete(
          'cached_area',
          where: 'south >= ? AND north <= ? AND west >= ? AND east <= ?',
          whereArgs: _args(bounds),
        )
        ..insert('cached_area', {
          'south': bounds.south,
          'west': bounds.west,
          'north': bounds.north,
          'east': bounds.east,
          'fetched_at': _now().millisecondsSinceEpoch,
        });
      for (final amenity in amenities) {
        batch.insert('amenity_cache', {
          'lat': amenity.location.latitude,
          'lon': amenity.location.longitude,
          'type': amenity.type,
          'name': amenity.name ?? '',
          'provider': amenity.provider ?? '',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  static List<Object> _args(AmenitySearchBounds bounds) => [
    bounds.south,
    bounds.north,
    bounds.west,
    bounds.east,
  ];

  static String? _emptyToNull(String value) => value.isEmpty ? null : value;
}
