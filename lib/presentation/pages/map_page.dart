import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:veloce/core/constants/map_constants.dart';
import 'package:veloce/core/services/location_service.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/presentation/state/map_state_manager.dart';
import 'package:veloce/presentation/utils/extensions.dart';
import 'package:veloce/presentation/widgets/amenity_marker_widget.dart';
import 'package:veloce/presentation/widgets/filter_dialog.dart';
import 'package:veloce/presentation/widgets/layers_dialog.dart';
import 'package:veloce/presentation/widgets/map_control_buttons.dart';

class MapPage extends StatefulWidget {
  const MapPage({required this.amenityRepository, super.key});
  final AmenityRepository amenityRepository;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const double _movingEnterThresholdKmh = 2.0;
  static const double _movingExitThresholdKmh = 1.0;
  static const int _samplesToConfirmMoving = 3;
  static const int _samplesToConfirmStationary = 3;
  late final MapStateManager _stateManager;
  late final LocationService _locationService;
  late final MapController _mapController;
  late final TextEditingController _searchController;
  Timer? _amenitySearchDebounce;
  StreamSubscription<Position>? _locationSubscription;
  String? _lastSearchKey;
  bool _isFetching = false;
  bool _isSpeedMoving = false;
  int _movingSampleCount = 0;
  int _stationarySampleCount = 0;
  double _currentZoom = MapConstants.defaultZoom;
  double _currentSpeedKmh = 0;

  @override
  void initState() {
    super.initState();
    _stateManager = MapStateManager(
      amenityRepository: widget.amenityRepository,
    );
    _locationService = LocationService();
    _mapController = MapController();
    _searchController = TextEditingController();
    unawaited(_initializePersistedState());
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
    if (!isServiceEnabled) {
      return;
    }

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
          if (!mounted) {
            return;
          }

          setState(() {
            _stateManager.setUserLocation(
              LatLng(position.latitude, position.longitude),
            );
            if (_isAndroidRuntime) {
              _currentSpeedKmh = _filteredSpeedKmh(position);
            }
          });
        });
  }

  Future<void> _initializePersistedState() async {
    await _stateManager.loadPersistedPreferences();
    if (!mounted) {
      return;
    }

    setState(() {});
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
    if (_lastSearchKey == cacheKey) {
      return;
    }

    _amenitySearchDebounce?.cancel();
    _amenitySearchDebounce = Timer(const Duration(milliseconds: 450), () {
      _loadAmenities(bounds);
    });
  }

  Future<void> _loadAmenities(AmenitySearchBounds bounds) async {
    if (_isFetching) return;
    _isFetching = true;
    _lastSearchKey = bounds.cacheKey;

    final pendingFetch = _stateManager.fetchAmenities(bounds);
    if (mounted) {
      setState(() {});
    }

    await pendingFetch;
    _isFetching = false;
    if (!mounted) {
      return;
    }

    setState(() {});

    final error = _stateManager.state.error;
    if (error != null && error.isNotEmpty) {
      _showMessage(error);
    }
  }

  String get _tileUrl {
    if (_stateManager.state.satellite) {
      return MapConstants.arcGisSatelliteUrl;
    }
    return _stateManager.state.isDark
        ? MapConstants.cartoDarkUrl
        : MapConstants.cartoLightUrl;
  }

  Future<void> _handleLocate() async {
    final isServiceEnabled = await _locationService.isLocationServiceEnabled();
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
      _showMessage('Location permission is required.');
      return;
    }

    try {
      final location = await _locationService.getCurrentLocation();
      setState(() {
        _stateManager.setUserLocation(location);
      });
      _mapController.move(location, MapConstants.defaultZoom);
    } catch (e) {
      _showMessage('Failed to get location: $e');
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
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isRTL = Directionality.of(context) == TextDirection.rtl;

    if (isMobile) {
      showDialog<void>(
        context: context,
        builder: (context) => FilterDialog(
          visibleAmenityTypes: _stateManager.state.visibleAmenityTypes,
          onAmenityTypeToggled: (type) {
            setState(() {
              _stateManager.toggleAmenityType(type);
            });
          },
        ),
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Filter Dialog',
        pageBuilder: (context, anim1, anim2) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
                child: FilterDialog(
                  visibleAmenityTypes: _stateManager.state.visibleAmenityTypes,
                  onAmenityTypeToggled: (type) {
                    setState(() {
                      _stateManager.toggleAmenityType(type);
                    });
                  },
                ),
              ),
            ),
          );
        },
        transitionBuilder: (context, anim1, anim2, widget) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
              end: Offset.zero,
            ).animate(anim1),
            child: widget,
          );
        },
      );
    }
  }

  void _handleLayersDialog() {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isRTL = Directionality.of(context) == TextDirection.rtl;

    if (isMobile) {
      showDialog<void>(
        context: context,
        builder: (context) => LayersDialog(
          onLightTap: () {
            setState(() {
              _stateManager.setDarkMode(false);
              _stateManager.setSatelliteMode(false);
            });
          },
          onDarkTap: () {
            setState(() {
              _stateManager.setDarkMode(true);
              _stateManager.setSatelliteMode(false);
            });
          },
          onSatelliteTap: () {
            setState(() {
              _stateManager.setSatelliteMode(true);
            });
          },
        ),
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Layers Dialog',
        pageBuilder: (context, anim1, anim2) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: isRTL ? Alignment.centerLeft : Alignment.centerRight,
                child: LayersDialog(
                  onLightTap: () {
                    setState(() {
                      _stateManager.setDarkMode(false);
                      _stateManager.setSatelliteMode(false);
                    });
                  },
                  onDarkTap: () {
                    setState(() {
                      _stateManager.setDarkMode(true);
                      _stateManager.setSatelliteMode(false);
                    });
                  },
                  onSatelliteTap: () {
                    setState(() {
                      _stateManager.setSatelliteMode(true);
                    });
                  },
                ),
              ),
            ),
          );
        },
        transitionBuilder: (context, anim1, anim2, widget) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: isRTL ? const Offset(-1, 0) : const Offset(1, 0),
              end: Offset.zero,
            ).animate(anim1),
            child: widget,
          );
        },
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
      _showMessage('Enter a place or address to search.');
      return;
    }

    try {
      final results = await locationFromAddress(trimmedQuery);
      if (results.isEmpty) {
        _showMessage('No locations found for "$trimmedQuery".');
        return;
      }

      final first = results.first;
      final target = LatLng(first.latitude, first.longitude);
      final camera = _mapController.camera;
      final targetZoom = camera.zoom < 14 ? 14.0 : camera.zoom;

      _mapController.move(target, targetZoom);
      _scheduleAmenitiesFetch(_searchBoundsFromCamera(_mapController.camera));
    } catch (error) {
      _showMessage('Search failed: $error');
    }
  }

  double _markerBucketSizeForZoom(double zoom) {
    if (zoom >= 16) {
      return 0.00035;
    }
    if (zoom >= 14) {
      return 0.0007;
    }
    if (zoom >= 12) {
      return 0.0012;
    }
    if (zoom >= 10) {
      return 0.002;
    }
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

  List<Marker> _buildAmenityMarkers() {
    final amenities = _stateManager.state.getFilteredAmenities();
    final clusters = _clusterAmenities(amenities);

    return clusters.map((cluster) {
      if (cluster.amenities.length == 1) {
        final amenity = cluster.amenities.first;
        return Marker(
          point: amenity.location,
          width: 32,
          height: 32,
          child: AmenityMarkerWidget(amenity: amenity),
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
              border: Border.all(
                color: context.colorScheme.surface,
                width: 2,
              ),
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
                onPositionChanged: (camera, hasGesture) {
                  if ((_currentZoom - camera.zoom).abs() > 0.001) {
                    setState(() {
                      _currentZoom = camera.zoom;
                    });
                  }
                  _scheduleAmenitiesFetch(_searchBoundsFromCamera(camera));
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: _tileUrl,
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'com.example.app',
                  tileBuilder: (context, tileWidget, tile) {
                    return _TileLoadingPlaceholder(
                      baseColor: context.colorScheme.surfaceContainerHighest,
                      stripeColor: context.colorScheme.surface,
                      child: tileWidget,
                    );
                  },
                ),
                MarkerLayer(
                  markers: [
                    ..._buildAmenityMarkers(),
                    if (_stateManager.state.userLocation != null)
                      Marker(
                        point: _stateManager.state.userLocation!,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.colorScheme.surface,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: context.colorScheme.primary.withOpacity(
                                  0.3,
                                ),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            Positioned(
              top: 20,
              left: 20,
              right: 340,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(10),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _searchAndMoveMap,
                  decoration: InputDecoration(
                    hintText: 'Search place or address',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: () {
                        _searchController.clear();
                      },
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
            if (_stateManager.state.isLoading)
              const Positioned(
                top: 24,
                left: 24,
                child: CircularProgressIndicator(),
              ),
          ],
        ),
      ),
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
