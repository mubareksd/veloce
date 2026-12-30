import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:veloce/data/models/amenity_model.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';

abstract class AmenityDataSource {
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds);
}

class OverpassAmenityDataSource implements AmenityDataSource {
  OverpassAmenityDataSource({required this.dio});
  final Dio dio;

  static const List<String> _baseUrls = [
    'https://lz4.overpass-api.de/api/interpreter',
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  /// Fuel brands in Ethiopia, used to find stations mapped without an amenity.
  static const _fuelBrands =
      'Total|NOC|OLA|Yetebaberut|Gomeju|Kobil|TAF|Dalol|Global|Nile|Hambissa|'
      'Wodaj|Tulu|OiLibya|Horizon';

  String _buildQuery(AmenitySearchBounds bounds) {
    final south = bounds.south.toStringAsFixed(5);
    final west = bounds.west.toStringAsFixed(5);
    final north = bounds.north.toStringAsFixed(5);
    final east = bounds.east.toStringAsFixed(5);
    final box = '$south,$west,$north,$east';

    return '''
[out:json][timeout:60];
(
  nwr["amenity"~"^(fuel|charging_station|parking|car_wash)\$"]($box);
  nwr["brand"~"$_fuelBrands"][!"amenity"][!"shop"][!"tourism"][!"office"]($box);
);
out center;
''';
  }

  @override
  Future<List<AmenityModel>> fetchAmenities(AmenitySearchBounds bounds) async {
    Object? lastError;
    final query = _buildQuery(bounds);

    for (final baseUrl in _baseUrls) {
      try {
        final response = await dio.post<dynamic>(
          baseUrl,
          data: query,
          options: Options(
            contentType: Headers.textPlainContentType,
            responseType: ResponseType.json,
            sendTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 20),
          ),
        );

        final rawData = response.data;
        final data =
            (rawData is String ? jsonDecode(rawData) : rawData)
                as Map<String, dynamic>;

        // Overpass reports a query that timed out or ran out of memory as a
        // 200 with a remark and incomplete elements.
        final remark = data['remark'];
        if (remark is String && remark.contains('error')) {
          throw FormatException('Overpass: $remark');
        }

        return (data['elements'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_tryParse)
            .whereType<AmenityModel>()
            .toList();
      } on Object catch (error) {
        lastError = error;
      }
    }

    throw Exception('Error fetching amenities: $lastError');
  }

  AmenityModel? _tryParse(Map<String, dynamic> element) {
    try {
      return AmenityModel.fromJson(element);
    } on Object {
      return null;
    }
  }
}
