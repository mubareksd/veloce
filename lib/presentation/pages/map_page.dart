import 'dart:async';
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
  static const double _movingEnterThresholdKmh = 2.0;
  static const double _movingExitThresholdKmh = 1.0;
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

  Future<void> _startLocationTracking() async {
    final isServiceEnabled = await _locationService.isLocationServiceEnabled();
    if (!isServiceEnabled) return;

    var permission = await _locationService.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _locationService.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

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
        });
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
    final cacheKey = bounds.cacheKey;
    if (_lastSearchKey == cacheKey) return;

    _amenitySearchDebounce?.cancel();
    _amenitySearchDebounce = Timer(const Duration(milliseconds: 450), () {
      _lastSearchKey = bounds.cacheKey;
      if (mounted) {
        context.read<MapBloc>().add(MapAmenitiesFetchRequested(bounds));
      }
    });
  }

  Future<void> _handleLocate() async {
    final l10n = context.l10n;
    final isServiceEnabled = await _locationService.isLocationServiceEnabled();
    if (!isServiceEnabled) {
      _showMessage(l10n.locationServicesDisabled);
      return;
    }

    var permission = await _locationService.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _locationService.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showMessage(l10n.locationPermissionRequired);
      return;
    }

    try {
      final location = await _locationService.getCurrentLocation();
      if (!mounted) return;
      context.read<MapBloc>().add(MapUserLocationUpdated(location));
      _mapController.move(location, MapConstants.defaultZoom);
    } catch (e) {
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

  void _handleFilterDialog() {
    final bloc = context.read<MapBloc>();
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isRTL = Directionality.of(context) == TextDirection.rtl;

    if (isMobile) {
      showDialog<void>(
        context: context,
        builder: (_) => FilterDialog(
          visibleAmenityTypes: bloc.state.visibleAmenityTypes,
          onAmenityTypeToggled: (type) => bloc.add(MapAmenityTypeToggled(type)),
        ),
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Filter Dialog',
        pageBuilder: (_, __, ___) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
              child: FilterDialog(
                visibleAmenityTypes: bloc.state.visibleAmenityTypes,
                onAmenityTypeToggled: (type) =>
                    bloc.add(MapAmenityTypeToggled(type)),
              ),
            ),
          ),
        ),
        transitionBuilder: (_, anim1, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
            end: Offset.zero,
          ).animate(anim1),
          child: child,
        ),
      );
    }
  }

  void _handleLayersDialog() {
    final bloc = context.read<MapBloc>();
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isRTL = Directionality.of(context) == TextDirection.rtl;

    void setLight() {
      bloc
        ..add(const MapDarkModeSet(isDark: false))
        ..add(const MapSatelliteModeSet(satellite: false));
    }

    void setDark() {
      bloc
        ..add(const MapDarkModeSet(isDark: true))
        ..add(const MapSatelliteModeSet(satellite: false));
    }

    void setSatellite() => bloc.add(const MapSatelliteModeSet(satellite: true));

    if (isMobile) {
      showDialog<void>(
        context: context,
        builder: (_) => LayersDialog(
          onLightTap: setLight,
          onDarkTap: setDark,
          onSatelliteTap: setSatellite,
        ),
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Layers Dialog',
        pageBuilder: (_, __, ___) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
              child: LayersDialog(
                onLightTap: setLight,
                onDarkTap: setDark,
                onSatelliteTap: setSatellite,
              ),
            ),
          ),
        ),
        transitionBuilder: (_, anim1, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
            end: Offset.zero,
          ).animate(anim1),
          child: child,
        ),
      );
    }
  }

  void _showAmenityInfoDialog(AmenityMarker amenity, MapState state) {
    final provider = amenity.provider;
    final relatedAmenities = provider == null || provider.trim().isEmpty
        ? <AmenityMarker>[amenity]
        : state.amenities.where((item) => item.provider == provider).toList();

    final providedKinds =
        relatedAmenities
            .map((item) => AmenityUtils.getDisplayName(item.type))
            .toSet()
            .toList()
          ..sort();

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(amenity.name ?? provider ?? 'Amenity details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Provider: ${provider ?? 'Unknown'}'),
            const SizedBox(height: 8),
            Text('Type: ${AmenityUtils.getDisplayName(amenity.type)}'),
            const SizedBox(height: 8),
            Text(
              'Location: ${amenity.location.latitude.toStringAsFixed(5)}, ${amenity.location.longitude.toStringAsFixed(5)}',
            ),
            const SizedBox(height: 12),
            const Text('Provides:'),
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
                    unawaited(_navigateToAmenity(amenity, state));
                  },
            child: Text(_isRouting ? 'Routing...' : 'Navigate'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(this.context.l10n.closeLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _navigateToAmenity(AmenityMarker amenity, MapState state) async {
    setState(() {
      _isRouting = true;
    });

    try {
      var start = state.userLocation;
      if (start == null) {
        final isServiceEnabled = await _locationService
            .isLocationServiceEnabled();
        if (!isServiceEnabled) {
          _showMessage('Location services are disabled.');
          return;
        }

        var permission = await _locationService.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await _locationService.requestPermission();
        }

        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          _showMessage('Location permission is required for navigation.');
          return;
        }

        start = await _locationService.getCurrentLocation();
        if (mounted) {
          context.read<MapBloc>().add(MapUserLocationUpdated(start));
        }
      }

      final route = await getIt<RoutingRepository>().fetchRoute(
        start: start,
        end: amenity.location,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _activeRoute = route;
      });

      _mapController.move(amenity.location, 14);
      _showMessage(
        'Route ready: ${(route.distanceMeters / 1000).toStringAsFixed(1)} km',
      );
    } catch (error) {
      _showMessage('Failed to build route: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isRouting = false;
        });
      }
    }
  }

  void _handleSettingsDialog() {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isRTL = Directionality.of(context) == TextDirection.rtl;
    final builder = (BuildContext dialogContext) {
      return BlocBuilder<AppSettingsBloc, AppSettingsState>(
        builder: (context, state) {
          return SettingsDialog(
            selectedThemeMode: state.themeMode,
            selectedLocale: state.locale,
            onThemeChanged: (themeMode) {
              context.read<AppSettingsBloc>().add(AppThemeChanged(themeMode));
            },
            onLocaleChanged: (locale) {
              context.read<AppSettingsBloc>().add(AppLocaleChanged(locale));
            },
          );
        },
      );
    };

    if (isMobile) {
      showDialog<void>(context: context, builder: builder);
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: context.l10n.settingsLabel,
        pageBuilder: (_, __, ___) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
              child: builder(context),
            ),
          ),
        ),
        transitionBuilder: (_, anim1, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
            end: Offset.zero,
          ).animate(anim1),
          child: child,
        ),
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _searchAndMoveMap(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      _showMessage(context.l10n.enterSearchPrompt);
      return;
    }

    try {
      final results = await locationFromAddress(trimmedQuery);
      if (results.isEmpty) {
        _showMessage(context.l10n.searchNoResults(trimmedQuery));
        return;
      }

      final first = results.first;
      final target = LatLng(first.latitude, first.longitude);
      final camera = _mapController.camera;
      final targetZoom = camera.zoom < 14 ? 14.0 : camera.zoom;

      _mapController.move(target, targetZoom);
      _scheduleAmenitiesFetch(_searchBoundsFromCamera(_mapController.camera));
    } catch (error) {
      _showMessage(context.l10n.searchFailed('$error'));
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
      listener: (_, state) => _showMessage(state.error!),
      builder: (context, state) {
        final tileUrl = state.satellite
            ? MapConstants.arcGisSatelliteUrl
            : state.isDark
            ? MapConstants.cartoDarkUrl
            : MapConstants.cartoLightUrl;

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
                      userAgentPackageName: 'com.example.app',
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
                                          .withOpacity(0.35),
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
                  ],
                ),

                if (ResponsiveBreakpoints.of(context).largerOrEqualTo(TABLET))
                  Positioned(
                    top: 20,
                    left: 20,
                    right: 400,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(10),
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _searchAndMoveMap,
                        decoration: InputDecoration(
                          hintText: context.l10n.searchHint,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            onPressed: _searchController.clear,
                            icon: const Icon(Icons.clear),
                          ),
                          filled: true,
                          fillColor: context.colorScheme.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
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
                    bottom: 20,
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
                    top: 24,
                    left: 24,
                    child: CircularProgressIndicator(),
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
    _locationSubscription?.cancel();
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
                stripeColor.withOpacity(0.85),
                baseColor,
                stripeColor.withOpacity(0.85),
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
