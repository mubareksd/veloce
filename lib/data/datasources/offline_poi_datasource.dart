import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

abstract class OfflinePoiDataSource {
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds);
  Future<void> cacheAmenities(List<AmenityModel> amenities);
}

class SqfliteOfflinePoiDataSource implements OfflinePoiDataSource {
  SqfliteOfflinePoiDataSource();

  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'veloce_poi.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE amenity_cache(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            lat REAL NOT NULL,
            lon REAL NOT NULL,
            type TEXT NOT NULL,
            name TEXT,
            provider TEXT,
            updated_at INTEGER NOT NULL,
            UNIQUE(lat, lon, type, name, provider)
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_amenity_bbox ON amenity_cache(lat, lon)',
        );
      },
    );
    return _db!;
  }

  @override
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds) async {
    final db = await _database;
    final rows = await db.query(
      'amenity_cache',
      where: 'lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?',
      whereArgs: [bounds.south, bounds.north, bounds.west, bounds.east],
    );

    return rows.map((row) {
      return AmenityModel(
        location: LatLng(
          (row['lat']! as num).toDouble(),
          (row['lon']! as num).toDouble(),
        ),
        type: row['type']! as String,
        name: row['name'] as String?,
        provider: row['provider'] as String?,
      );
    }).toList();
  }

  @override
  Future<void> cacheAmenities(List<AmenityModel> amenities) async {
    if (amenities.isEmpty) return;

    final db = await _database;
    final now = DateTime.now().millisecondsSinceEpoch;

    final batch = db.batch();
    for (final amenity in amenities) {
      batch.insert('amenity_cache', {
        'lat': amenity.location.latitude,
        'lon': amenity.location.longitude,
        'type': amenity.type,
        'name': amenity.name,
        'provider': amenity.provider,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
  }
}
