import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:latlong2/latlong.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloce/core/services/service_locator.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/main.dart';
import 'package:veloce/presentation/bloc/app_settings_bloc.dart';
import 'package:veloce/presentation/bloc/map_bloc.dart';

import '../helpers/fakes.dart';

class _NoLocation extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

void main() {
  late FakeAmenityRepository repository;

  setUp(() async {
    GeolocatorPlatform.instance = _NoLocation();
    repository = FakeAmenityRepository(
      (_) async => const [
        AmenityMarker(
          location: LatLng(8.9806, 38.7578),
          type: 'fuel',
          name: 'Test station',
        ),
      ],
    );
    await getIt.reset();
    getIt
      ..registerSingleton<AmenityRepository>(repository)
      ..registerFactory(() => MapBloc(amenityRepository: getIt()))
      ..registerFactory(AppSettingsBloc.new);
  });

  Future<void> openMap(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    String locale = 'en',
  }) async {
    SharedPreferences.setMockInitialValues({'app_locale': locale});
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 3)); // Splash
    await tester.pump(const Duration(seconds: 1)); // Page change
    await tester.pump(const Duration(seconds: 1)); // Fetch delay
    await tester.pump();
  }

  testWidgets('a phone shows search, map credits and places', (tester) async {
    await openMap(tester);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    expect(find.byIcon(Icons.local_gas_station), findsOneWidget);
  });

  testWidgets('filter checkboxes follow what was tapped', (tester) async {
    await openMap(tester, size: const Size(1000, 800));
    await tester.tap(find.text('Filter'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    CheckboxListTile fuel() => tester.widget(
      find.widgetWithText(CheckboxListTile, 'Fuel stations'),
    );
    expect(fuel().value, isTrue);

    await tester.tap(find.text('Fuel stations'));
    await tester.pump();
    await tester.pump();

    expect(fuel().value, isFalse);
    expect(find.byIcon(Icons.local_gas_station), findsNothing);
  });

  testWidgets('does not load places when zoomed out too far', (tester) async {
    await openMap(tester);
    final before = repository.requests.length;

    // Zoom out from 12 to 9.
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(tester.getCenter(find.byType(IconButton).at(3)));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Zoom in to see places'), findsOneWidget);
    expect(repository.requests, hasLength(before));
  });

  testWidgets('says so when places cannot be loaded', (tester) async {
    repository.onFetch = (_) => throw Exception('secret detail');
    await openMap(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('Could not load places'), findsOneWidget);
    expect(find.textContaining('secret detail'), findsNothing);
  });

  for (final locale in ['en', 'am', 'ar', 'aa', 'om', 'so', 'ti']) {
    for (final width in [320.0, 390.0, 700.0, 1400.0]) {
      testWidgets('fits a $width wide screen in $locale', (tester) async {
        await openMap(tester, size: Size(width, 800), locale: locale);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
