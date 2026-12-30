import 'dart:async';
import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:veloce/core/constants/map_constants.dart';
import 'package:veloce/core/l10n/l10n.dart';
import 'package:veloce/core/services/location_service.dart';
import 'package:veloce/core/services/service_locator.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/entities/route_result.dart';
import 'package:veloce/domain/repositories/routing_repository.dart';
import 'package:veloce/presentation/bloc/app_settings_bloc.dart';
import 'package:veloce/presentation/bloc/app_settings_event.dart';
import 'package:veloce/presentation/bloc/app_settings_state.dart';
import 'package:veloce/presentation/bloc/map_bloc.dart';
import 'package:veloce/presentation/bloc/map_event.dart';
import 'package:veloce/presentation/bloc/map_state.dart';
import 'package:veloce/presentation/utils/amenity_utils.dart';
import 'package:veloce/presentation/utils/extensions.dart';
import 'package:veloce/presentation/widgets/amenity_marker_widget.dart';
import 'package:veloce/presentation/widgets/filter_dialog.dart';
import 'package:veloce/presentation/widgets/layers_dialog.dart';
import 'package:veloce/presentation/widgets/map_control_buttons.dart';
import 'package:veloce/presentation/widgets/settings_dialog.dart';

class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MapBloc>()..add(const MapPreferencesLoadRequested()),
      child: const _MapView(),
    );
  }
}

class _MapView extends StatefulWidget {
  const _MapView();

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  static const double _movingEnterThresholdKmh = 2;
  static const double _movingExitThresholdKmh = 1;
  static const int _samplesToConfirmMoving = 3;
  static const int _samplesToConfirmStationary = 3;

  late final LocationService _locationService;
  late final MapController _mapController;
  late final TextEditingController _searchController;
  Timer? _amenitySearchDebounce;
  StreamSubscription<Position>? _locationSubscription;
  String? _lastSearchKey;
  bool _isSpeedMoving = false;
  bool _isRouting = false;
  int _movingSampleCount = 0;
  int _stationarySampleCount = 0;
  double _currentZoom = MapConstants.defaultZoom;
  double _currentSpeedKmh = 0;
  double _currentHeadingDegrees = 0;
  RouteResult? _activeRoute;

  @override
  void initState() {
    super.initState();
    _locationService = LocationService();
    _mapController = MapController();
    _searchController = TextEditingController();
    unawaited(_startLocationTracking());
  }

  bool get _isAndroidRuntime =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  double _filteredSpeedKmh(Position position) {
    final speedMps = position.speed;
    if (!speedMps.isFinite || speedMps <= 0) {
      _movingSampleCount = 0;
      _stationarySampleCount++;
      if (_stationarySampleCount >= _samplesToConfirmStationary) {
        _isSpeedMoving = false;
      }
      return 0;
    }

    final speedKmh = speedMps * 3.6;
    final speedAccuracyMps = position.speedAccuracy;
    final speedAccuracyKmh = speedAccuracyMps.isFinite
        ? speedAccuracyMps * 3.6
        : 0.0;
    final hasReliableSpeed =
        !speedAccuracyMps.isFinite || speedKmh > (speedAccuracyKmh * 0.75);
    if (!hasReliableSpeed) {
      _movingSampleCount = 0;
      _stationarySampleCount++;
      if (_stationarySampleCount >= _samplesToConfirmStationary) {
        _isSpeedMoving = false;
      }
      return 0;
    }

    if (_isSpeedMoving) {
      _movingSampleCount = 0;
      if (speedKmh < _movingExitThresholdKmh) {
        _stationarySampleCount++;
        if (_stationarySampleCount >= _samplesToConfirmStationary) {
          _isSpeedMoving = false;
          return 0;
        }
      } else {
        _stationarySampleCount = 0;
      }
      return speedKmh;
    }

    _stationarySampleCount = 0;
    if (speedKmh >= _movingEnterThresholdKmh) {
      _movingSampleCount++;
      if (_movingSampleCount >= _samplesToConfirmMoving) {
        _isSpeedMoving = true;
        return speedKmh;
      }
    } else {
      _movingSampleCount = 0;
    }

    return 0;
  }

  /// Asks for location access if needed. Returns why it is unavailable, or null
  /// when it can be used.
  Future<String?> _requestLocationAccess() async {
    final l10n = context.l10n;
    if (!await _locationService.isLocationServiceEnabled()) {
      return l10n.locationServicesDisabled;
    }

    var permission = await _locationService.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _locationService.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return l10n.locationPermissionRequired;
    }
    return null;
  }

  Future<void> _startLocationTracking() async {
    try {
      if (await _requestLocationAccess() == null) _listenToLocation();
    } on Object catch (error) {
      log('Could not start location tracking', error: error);
    }
  }

  void _listenToLocation() {
    if (!mounted || _locationSubscription != null) return;

    _locationSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 1,
          ),
        ).listen((position) {
          if (!mounted) return;

          final heading = position.heading;
          final hasValidHeading = heading.isFinite && heading >= 0;

          context.read<MapBloc>().add(
            MapUserLocationUpdated(
              LatLng(position.latitude, position.longitude),
            ),
          );
          setState(() {
            if (hasValidHeading) {
              _currentHeadingDegrees = heading;
            }
            if (_isAndroidRuntime) {
              _currentSpeedKmh = _filteredSpeedKmh(position);
            }
          });
        }, onError: _handleLocationStreamError);
  }

  void _handleLocationStreamError(Object error) {
    log('Location tracking stopped', error: error);
    // Drop the stream so that the locate button can start it again.
    unawaited(_locationSubscription?.cancel());
    _locationSubscription = null;
  }

  AmenitySearchBounds _searchBoundsFromCamera(MapCamera camera) {
    final bounds = camera.visibleBounds;
    return AmenitySearchBounds(
      south: bounds.south,
      west: bounds.west,
      north: bounds.north,
      east: bounds.east,
    );
  }

  void _scheduleAmenitiesFetch(AmenitySearchBounds bounds) {
    _amenitySearchDebounce?.cancel();
    if (_currentZoom < MapConstants.minAmenityZoom) return;
    if (_lastSearchKey == bounds.cacheKey) return;

    _amenitySearchDebounce = Timer(const Duration(milliseconds: 450), () {
      _lastSearchKey = bounds.cacheKey;
      if (mounted) {
        context.read<MapBloc>().add(MapAmenitiesFetchRequested(bounds));
      }
    });
  }

  Future<void> _handleLocate() async {
    final l10n = context.l10n;
    try {
      final problem = await _requestLocationAccess();
      if (problem != null) {
        _showMessage(problem);
        return;
      }
      _listenToLocation();

      final location = await _locationService.getCurrentLocation();
      if (!mounted) return;
      context.read<MapBloc>().add(MapUserLocationUpdated(location));
      _mapController.move(
        location,
        math.max(_mapController.camera.zoom, MapConstants.defaultZoom),
      );
    } on Object catch (e) {
      _showMessage(l10n.failedToGetLocation('$e'));
    }
  }

  void _handleZoomIn() {
    final camera = _mapController.camera;
    _mapController.move(camera.center, camera.zoom + 1);
  }

  void _handleZoomOut() {
    final camera = _mapController.camera;
    _mapController.move(camera.center, camera.zoom - 1);
  }

  void _handleRotate() {
    final camera = _mapController.camera;
    _mapController.rotate((camera.rotation + 45) % 360);
  }

  /// Shows [builder] as a dialog on phones and a side panel on wider screens.
  void _showPanel({required String label, required WidgetBuilder builder}) {
    if (MediaQuery.sizeOf(context).width < 600) {
      unawaited(showDialog<void>(context: context, builder: builder));
      return;
    }

    final isRTL = Directionality.of(context) == TextDirection.rtl;
    unawaited(
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: label,
        pageBuilder: (context, _, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
              child: builder(context),
            ),
          ),
        ),
        transitionBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
    );
  }

  void _handleFilterDialog() {
    final bloc = context.read<MapBloc>();
    _showPanel(
      label: context.l10n.filterLabel,
      builder: (_) => BlocBuilder<MapBloc, MapState>(
        bloc: bloc,
        builder: (_, state) => FilterDialog(
          visibleAmenityTypes: state.visibleAmenityTypes,
          onAmenityTypeToggled: (type) => bloc.add(MapAmenityTypeToggled(type)),
        ),
      ),
    );
  }

  void _handleLayersDialog() {
    final bloc = context.read<MapBloc>();
    _showPanel(
      label: context.l10n.layersLabel,
      builder: (_) => LayersDialog(
        onLightTap: () => bloc
          ..add(const MapDarkModeSet(isDark: false))
          ..add(const MapSatelliteModeSet(satellite: false)),
        onDarkTap: () => bloc
          ..add(const MapDarkModeSet(isDark: true))
          ..add(const MapSatelliteModeSet(satellite: false)),
        onSatelliteTap: () =>
            bloc.add(const MapSatelliteModeSet(satellite: true)),
      ),
    );
  }

  void _showAmenityInfoDialog(AmenityMarker amenity, MapState state) {
    final l10n = context.l10n;
    final provider = amenity.provider;
    final relatedAmenities = provider == null || provider.trim().isEmpty
        ? <AmenityMarker>[amenity]
        : state.amenities.where((item) => item.provider == provider).toList();

    final providedKinds =
        relatedAmenities
            .map((item) => AmenityUtils.getDisplayName(item.type, l10n))
            .toSet()
            .toList()
          ..sort();

    final location =
        '${amenity.location.latitude.toStringAsFixed(5)}, '
        '${amenity.location.longitude.toStringAsFixed(5)}';

    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(amenity.name ?? provider ?? l10n.amenityDetails),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${l10n.providerLabel}: ${provider ?? l10n.unknownLabel}'),
              const SizedBox(height: 8),
              Text(
                '${l10n.typeLabel}: '
                '${AmenityUtils.getDisplayName(amenity.type, l10n)}',
              ),
              const SizedBox(height: 8),
              Text('${l10n.locationLabel}: $location'),
              const SizedBox(height: 12),
              Text('${l10n.providesLabel}:'),
              const SizedBox(height: 6),
              for (final kind in providedKinds) Text('- $kind'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _isRouting
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      unawaited(_navigateToAmenity(amenity));
                    },
              child: Text(_isRouting ? l10n.routingLabel : l10n.navigateLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.closeLabel),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _navigateToAmenity(AmenityMarker amenity) async {
    final l10n = context.l10n;
    final bloc = context.read<MapBloc>();
    setState(() => _isRouting = true);

    try {
      var start = bloc.state.userLocation;
      if (start == null) {
        final problem = await _requestLocationAccess();
        if (problem != null) {
          _showMessage(problem);
          return;
        }
        _listenToLocation();

        start = await _locationService.getCurrentLocation();
        if (!mounted) return;
        bloc.add(MapUserLocationUpdated(start));
      }

      final route = await getIt<RoutingRepository>().fetchRoute(
        start: start,
        end: amenity.location,
      );
      if (!mounted) return;

      setState(() => _activeRoute = route);
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: [start, amenity.location, ...route.points],
          padding: const EdgeInsets.fromLTRB(48, 160, 72, 96),
          maxZoom: 17,
        ),
      );
      _showMessage(
        l10n.routeReady((route.distanceMeters / 1000).toStringAsFixed(1)),
      );
    } on Object catch (error) {
      log('Could not build a route', error: error);
      _showMessage(l10n.routeFailed);
    } finally {
      if (mounted) setState(() => _isRouting = false);
    }
  }

  void _clearRoute() => setState(() => _activeRoute = null);

  void _handleSettingsDialog() {
    _showPanel(
      label: context.l10n.settingsLabel,
      builder: (_) => BlocBuilder<AppSettingsBloc, AppSettingsState>(
        builder: (context, state) {
          final bloc = context.read<AppSettingsBloc>();
          return SettingsDialog(
            selectedThemeMode: state.themeMode,
            selectedLocale: state.locale,
            onThemeChanged: (mode) => bloc.add(AppThemeChanged(mode)),
            onLocaleChanged: (locale) => bloc.add(AppLocaleChanged(locale)),
          );
        },
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _searchAndMoveMap(String query) async {
    final l10n = context.l10n;
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      _showMessage(l10n.enterSearchPrompt);
      return;
    }

    try {
      final results = await locationFromAddress(trimmedQuery);
      if (!mounted) return;
      if (results.isEmpty) {
        _showMessage(l10n.searchNoResults(trimmedQuery));
        return;
      }

      final first = results.first;
      final target = LatLng(first.latitude, first.longitude);
      final camera = _mapController.camera;
      final targetZoom = camera.zoom < 14 ? 14.0 : camera.zoom;

      _mapController.move(target, targetZoom);
      _scheduleAmenitiesFetch(_searchBoundsFromCamera(_mapController.camera));
    } on NoResultFoundException {
      _showMessage(l10n.searchNoResults(trimmedQuery));
    } on Object catch (error) {
      _showMessage(l10n.searchFailed('$error'));
    }
  }

  double _markerBucketSizeForZoom(double zoom) {
    if (zoom >= 16) return 0.00035;
    if (zoom >= 14) return 0.0007;
    if (zoom >= 12) return 0.0012;
    if (zoom >= 10) return 0.002;
    return 0.003;
  }

  List<_AmenityCluster> _clusterAmenities(List<AmenityMarker> amenities) {
    final bucketSize = _markerBucketSizeForZoom(_currentZoom);
    final grouped = <String, List<AmenityMarker>>{};

    for (final amenity in amenities) {
      final latBucket = (amenity.location.latitude / bucketSize).floor();
      final lonBucket = (amenity.location.longitude / bucketSize).floor();
      final key = '$latBucket:$lonBucket';
      grouped.putIfAbsent(key, () => <AmenityMarker>[]).add(amenity);
    }

    return grouped.values.map((items) {
      if (items.length == 1) {
        return _AmenityCluster(center: items.first.location, amenities: items);
      }
      final avgLat =
          items.map((e) => e.location.latitude).reduce((a, b) => a + b) /
          items.length;
      final avgLon =
          items.map((e) => e.location.longitude).reduce((a, b) => a + b) /
          items.length;
      return _AmenityCluster(
        center: LatLng(avgLat, avgLon),
        amenities: items,
      );
    }).toList();
  }

  void _handleClusterTap(_AmenityCluster cluster) {
    final camera = _mapController.camera;
    final nextZoom = (camera.zoom + 2).clamp(0.0, 18.0);
    _mapController.move(cluster.center, nextZoom);
  }

  List<Marker> _buildAmenityMarkers(BuildContext context, MapState state) {
    final clusters = _clusterAmenities(state.getFilteredAmenities());

    return clusters.map((cluster) {
      if (cluster.amenities.length == 1) {
        final amenity = cluster.amenities.first;
        return Marker(
          point: amenity.location,
          width: 32,
          height: 32,
          child: GestureDetector(
            onTap: () => _showAmenityInfoDialog(amenity, state),
            child: AmenityMarkerWidget(amenity: amenity),
          ),
        );
      }

      final count = cluster.amenities.length;
      return Marker(
        point: cluster.center,
        width: 40,
        height: 40,
        child: GestureDetector(
          onTap: () => _handleClusterTap(cluster),
          child: Container(
            decoration: BoxDecoration(
              color: context.colorScheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: context.colorScheme.surface, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '$count',
              style: TextStyle(
                color: context.colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MapBloc, MapState>(
      listenWhen: (prev, curr) =>
          curr.error != null && curr.error != prev.error,
      listener: (context, state) {
        log('Could not load places', error: state.error);
        // Forget the failed view so that it is tried again.
        _lastSearchKey = null;
        _showMessage(context.l10n.amenitiesLoadFailed);
      },
      builder: (context, state) {
        final tileUrl = state.satellite
            ? MapConstants.arcGisSatelliteUrl
            : state.isDark
            ? MapConstants.cartoDarkUrl
            : MapConstants.cartoLightUrl;

        final isWide = ResponsiveBreakpoints.of(
          context,
        ).largerOrEqualTo(TABLET);

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: MapConstants.defaultCenter,
                    initialZoom: MapConstants.defaultZoom,
                    onMapReady: () {
                      setState(() {
                        _currentZoom = _mapController.camera.zoom;
                      });
                      _scheduleAmenitiesFetch(
                        _searchBoundsFromCamera(_mapController.camera),
                      );
                    },
                    onPositionChanged: (camera, _) {
                      if ((_currentZoom - camera.zoom).abs() > 0.001) {
                        setState(() => _currentZoom = camera.zoom);
                      }
                      _scheduleAmenitiesFetch(_searchBoundsFromCamera(camera));
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: tileUrl,
                      subdomains: const ['a', 'b', 'c', 'd'],
                      userAgentPackageName: MapConstants.userAgentPackageName,
                      tileBuilder: (context, tileWidget, _) =>
                          _TileLoadingPlaceholder(
                            baseColor:
                                context.colorScheme.surfaceContainerHighest,
                            stripeColor: context.colorScheme.surface,
                            child: tileWidget,
                          ),
                    ),
                    if (_activeRoute != null && _activeRoute!.points.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _activeRoute!.points,
                            strokeWidth: 5,
                            color: context.colorScheme.primary,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        ..._buildAmenityMarkers(context, state),
                        if (state.userLocation != null)
                          Marker(
                            point: state.userLocation!,
                            width: 52,
                            height: 52,
                            child: Transform.rotate(
                              angle: _currentHeadingDegrees * (math.pi / 180),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: [
                                    BoxShadow(
                                      color: context.colorScheme.shadow
                                          .withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(26),
                                  child: Image.asset(
                                    'assets/images/car.jpeg',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    _MapCredits(satellite: state.satellite),
                  ],
                ),

                // Phones have no room beside the buttons, so search goes below.
                Positioned(
                  top: isWide ? 20 : 76,
                  left: 20,
                  right: isWide ? 400 : 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      _SearchField(
                        controller: _searchController,
                        onSubmitted: _searchAndMoveMap,
                      ),
                      if (_currentZoom < MapConstants.minAmenityZoom)
                        Chip(
                          avatar: const Icon(Icons.zoom_in),
                          label: Text(context.l10n.zoomInHint),
                        ),
                      if (_activeRoute != null)
                        ActionChip(
                          avatar: const Icon(Icons.close),
                          label: Text(context.l10n.clearRoute),
                          onPressed: _clearRoute,
                        ),
                    ],
                  ),
                ),
                MapControlButtons(
                  onZoomIn: _handleZoomIn,
                  onZoomOut: _handleZoomOut,
                  onLocate: _handleLocate,
                  onRotate: _handleRotate,
                  onFilter: _handleFilterDialog,
                  onLayers: _handleLayersDialog,
                  onSettings: _handleSettingsDialog,
                ),
                if (_isAndroidRuntime)
                  Positioned(
                    left: 20,
                    bottom: 28,
                    child: Material(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(10),
                      color: context.colorScheme.surface,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.speed,
                              color: context.colorScheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_currentSpeedKmh.toStringAsFixed(1)} km/h',
                              style: TextStyle(
                                color: context.colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (state.isLoading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _amenitySearchDebounce?.cancel();
    unawaited(_locationSubscription?.cancel());
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }
}

class _AmenityCluster {
  const _AmenityCluster({required this.center, required this.amenities});
  final LatLng center;
  final List<AmenityMarker> amenities;
}

/// Credits that OpenStreetMap and the tile providers require on the map.
class _MapCredits extends StatelessWidget {
  const _MapCredits({required this.satellite});

  final bool satellite;

  @override
  Widget build(BuildContext context) {
    final credits = [
      MapConstants.osmAttribution,
      if (satellite)
        MapConstants.esriAttribution
      else
        MapConstants.cartoAttribution,
    ].join(' | ');

    return Align(
      alignment: Alignment.bottomLeft,
      child: ColoredBox(
        color: context.colorScheme.surface.withValues(alpha: 0.8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Text(
            credits,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 11),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onSubmitted});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(10),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          hintText: context.l10n.searchHint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            onPressed: controller.clear,
            icon: const Icon(Icons.clear),
          ),
          filled: true,
          fillColor: context.colorScheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
    );
  }
}

class _TileLoadingPlaceholder extends StatelessWidget {
  const _TileLoadingPlaceholder({
    required this.baseColor,
    required this.stripeColor,
    required this.child,
  });

  final Color baseColor;
  final Color stripeColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: baseColor,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                baseColor,
                stripeColor.withValues(alpha: 0.85),
                baseColor,
                stripeColor.withValues(alpha: 0.85),
                baseColor,
              ],
              stops: const [0.0, 0.2, 0.4, 0.6, 1.0],
              tileMode: TileMode.repeated,
            ),
          ),
        ),
        child,
      ],
    );
  }
}
