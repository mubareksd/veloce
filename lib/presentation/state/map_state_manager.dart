import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:latlong2/latlong.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';

class MapState {
  const MapState({
    this.amenities = const [],
    this.visibleAmenityTypes = const {
      'fuel',
      'parking',
      'car_wash',
      'charging_station',
    },
    this.userLocation,
    this.isDark = false,
    this.satellite = false,
    this.isLoading = false,
    this.error,
  });
  final List<AmenityMarker> amenities;
  final Set<String> visibleAmenityTypes;
  final LatLng? userLocation;
  final bool isDark;
  final bool satellite;
  final bool isLoading;
  final String? error;

  MapState copyWith({
    List<AmenityMarker>? amenities,
    Set<String>? visibleAmenityTypes,
    LatLng? userLocation,
    bool? isDark,
    bool? satellite,
    bool? isLoading,
    String? error,
  }) {
    return MapState(
      amenities: amenities ?? this.amenities,
      visibleAmenityTypes: visibleAmenityTypes ?? this.visibleAmenityTypes,
      userLocation: userLocation ?? this.userLocation,
      isDark: isDark ?? this.isDark,
      satellite: satellite ?? this.satellite,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }

  List<AmenityMarker> getFilteredAmenities() {
    return amenities
        .where((amenity) => visibleAmenityTypes.contains(amenity.type))
        .toList();
  }
}

class MapStateManager {
  MapStateManager({required this.amenityRepository});

  static const String _isDarkKey = 'map_layer_is_dark';
  static const String _isSatelliteKey = 'map_layer_is_satellite';
  static const String _visibleAmenityTypesKey = 'visible_amenity_types';
  static const Set<String> _defaultAmenityTypes = {
    'fuel',
    'parking',
    'car_wash',
    'charging_station',
  };

  final AmenityRepository amenityRepository;

  MapState _state = const MapState();

  MapState get state => _state;

  Future<void> loadPersistedPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedIsDark = prefs.getBool(_isDarkKey) ?? false;
    final savedIsSatellite = prefs.getBool(_isSatelliteKey) ?? false;
    final savedTypes = prefs.getStringList(_visibleAmenityTypesKey);

    final visibleTypes = savedTypes == null || savedTypes.isEmpty
        ? _defaultAmenityTypes
        : savedTypes.toSet();

    _state = _state.copyWith(
      isDark: savedIsDark,
      satellite: savedIsSatellite,
      visibleAmenityTypes: visibleTypes,
    );
  }

  Future<void> _persistLayerSelection() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isDarkKey, _state.isDark);
    await prefs.setBool(_isSatelliteKey, _state.satellite);
  }

  Future<void> _persistAmenityFilters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _visibleAmenityTypesKey,
      _state.visibleAmenityTypes.toList(),
    );
  }

  Future<void> fetchAmenities(AmenitySearchBounds bounds) async {
    _state = _state.copyWith(isLoading: true, error: null);
    try {
      final amenities = await amenityRepository.fetchAmenities(bounds);
      _state = _state.copyWith(amenities: amenities, isLoading: false);
    } catch (e) {
      _state = _state.copyWith(
        isLoading: false,
        error: 'Failed to fetch amenities: $e',
      );
    }
  }

  void setUserLocation(LatLng location) {
    _state = _state.copyWith(userLocation: location);
  }

  void setDarkMode(bool isDark) {
    _state = _state.copyWith(isDark: isDark);
    unawaited(_persistLayerSelection());
  }

  void setSatelliteMode(bool satellite) {
    _state = _state.copyWith(satellite: satellite);
    unawaited(_persistLayerSelection());
  }

  void toggleAmenityType(String type) {
    final updated = Set<String>.from(_state.visibleAmenityTypes);
    if (updated.contains(type)) {
      updated.remove(type);
    } else {
      updated.add(type);
    }
    _state = _state.copyWith(visibleAmenityTypes: updated);
    unawaited(_persistAmenityFilters());
  }

  void setVisibleAmenityTypes(Set<String> types) {
    _state = _state.copyWith(visibleAmenityTypes: types);
    unawaited(_persistAmenityFilters());
  }
}
