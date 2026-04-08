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

  String _buildQuery(AmenitySearchBounds bounds) {
    final south = bounds.south.toStringAsFixed(5);
    final west = bounds.west.toStringAsFixed(5);
    final north = bounds.north.toStringAsFixed(5);
    final east = bounds.east.toStringAsFixed(5);

    return '''
[out:json][timeout:60];
(
  nwr["amenity"~"fuel|charging_station|parking|car_wash"]($south,$west,$north,$east);
  nwr["brand"~"Total|NOC|OLA|Yetebaberut|Gomeju|Kobil|TAF|Dalol|Global|Nile|Hambissa|Wodaj|Tulu|OiLibya|Horizon"]($south,$west,$north,$east);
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

        if (response.statusCode == 200) {
          final rawData = response.data;
          final data = rawData is String
              ? jsonDecode(rawData) as Map<String, dynamic>
              : rawData as Map<String, dynamic>;
          final elements = data['elements'] as List<dynamic>? ?? [];

          final amenities = elements
              .whereType<Map<String, dynamic>>()
              .map((element) {
                try {
                  return AmenityModel.fromJson(element);
                } catch (_) {
                  return null;
                }
              })
              .whereType<AmenityModel>()
              .toList();

          if (amenities.isNotEmpty) {
            return amenities;
          }
        }
      } catch (error) {
        lastError = error;
      }
    }

    throw Exception('Error fetching amenities: $lastError');
  }
}
