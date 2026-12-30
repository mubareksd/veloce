import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';

const addis = AmenitySearchBounds(
  south: 8.9,
  west: 38.7,
  north: 9.1,
  east: 38.9,
);

/// Answers each request with the next reply. A null reply is a server error.
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.replies);

  final List<Object?> replies;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final reply = replies[requests.length];
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(reply),
      reply == null ? 504 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeAmenityRepository implements AmenityRepository {
  FakeAmenityRepository(this.onFetch);

  Future<List<AmenityMarker>> Function(AmenitySearchBounds bounds) onFetch;
  final requests = <AmenitySearchBounds>[];

  @override
  Future<List<AmenityMarker>> fetchAmenities(AmenitySearchBounds bounds) {
    requests.add(bounds);
    return onFetch(bounds);
  }
}
