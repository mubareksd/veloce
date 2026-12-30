import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/presentation/bloc/map_bloc.dart';
import 'package:veloce/presentation/bloc/map_event.dart';

import '../helpers/fakes.dart';

const _place = AmenityMarker(location: LatLng(9, 38.8), type: 'fuel');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('loads the latest view after the map moved during a request', () async {
    final first = Completer<List<AmenityMarker>>();
    final repository = FakeAmenityRepository((_) => first.future);
    final bloc = MapBloc(amenityRepository: repository);
    addTearDown(bloc.close);
    final skipped = addis.padded(1);
    final latest = addis.padded(2);

    bloc.add(const MapAmenitiesFetchRequested(addis));
    await pumpEventQueue();
    bloc
      ..add(MapAmenitiesFetchRequested(skipped))
      ..add(MapAmenitiesFetchRequested(latest));
    await pumpEventQueue();
    expect(repository.requests, [addis]);

    repository.onFetch = (_) async => [_place];
    first.complete([]);
    await pumpEventQueue();

    expect(repository.requests, [addis, latest]);
    expect(bloc.state.amenities, [_place]);
    expect(bloc.state.isLoading, isFalse);
  });

  test('clears the error once loading works again', () async {
    final repository = FakeAmenityRepository((_) => throw Exception('down'));
    final bloc = MapBloc(amenityRepository: repository);
    addTearDown(bloc.close);

    bloc.add(const MapAmenitiesFetchRequested(addis));
    await pumpEventQueue();
    expect(bloc.state.error, contains('down'));
    expect(bloc.state.isLoading, isFalse);

    repository.onFetch = (_) async => [_place];
    bloc.add(const MapAmenitiesFetchRequested(addis));
    await pumpEventQueue();
    expect(bloc.state.error, isNull);
    expect(bloc.state.amenities, [_place]);
  });

  test('remembers that every type was turned off', () async {
    final repository = FakeAmenityRepository((_) async => []);
    final bloc = MapBloc(amenityRepository: repository);
    addTearDown(bloc.close);
    for (final type in {...bloc.state.visibleAmenityTypes}) {
      bloc.add(MapAmenityTypeToggled(type));
      await pumpEventQueue();
    }

    final restarted = MapBloc(amenityRepository: repository)
      ..add(const MapPreferencesLoadRequested());
    addTearDown(restarted.close);
    await pumpEventQueue();

    expect(restarted.state.visibleAmenityTypes, isEmpty);
  });
}
