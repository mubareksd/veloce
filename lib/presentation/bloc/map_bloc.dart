import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloce/domain/entities/amenity_search_bounds.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/presentation/bloc/map_event.dart';
import 'package:veloce/presentation/bloc/map_state.dart';

class MapBloc extends Bloc<MapEvent, MapState> {
  MapBloc({required AmenityRepository amenityRepository})
    : _amenityRepository = amenityRepository,
      super(const MapState()) {
    on<MapPreferencesLoadRequested>(_onPreferencesLoadRequested);
    on<MapAmenitiesFetchRequested>(_onAmenitiesFetchRequested);
    on<MapUserLocationUpdated>(_onUserLocationUpdated);
    on<MapDarkModeSet>(_onDarkModeSet);
    on<MapSatelliteModeSet>(_onSatelliteModeSet);
    on<MapAmenityTypeToggled>(_onAmenityTypeToggled);
  }

  static const String _isDarkKey = 'map_layer_is_dark';
  static const String _isSatelliteKey = 'map_layer_is_satellite';
  static const String _visibleAmenityTypesKey = 'visible_amenity_types';
  static const Set<String> _defaultAmenityTypes = {
    'fuel',
    'parking',
    'car_wash',
    'charging_station',
  };

  final AmenityRepository _amenityRepository;
  bool _isFetching = false;
  AmenitySearchBounds? _pendingBounds;

  Future<void> _onPreferencesLoadRequested(
    MapPreferencesLoadRequested event,
    Emitter<MapState> emit,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final savedIsDark = prefs.getBool(_isDarkKey) ?? false;
    final savedIsSatellite = prefs.getBool(_isSatelliteKey) ?? false;
    final savedTypes = prefs.getStringList(_visibleAmenityTypesKey);

    final visibleTypes = savedTypes == null
        ? _defaultAmenityTypes
        : savedTypes.toSet();

    emit(
      state.copyWith(
        isDark: savedIsDark,
        satellite: savedIsSatellite,
        visibleAmenityTypes: visibleTypes,
      ),
    );
  }

  Future<void> _onAmenitiesFetchRequested(
    MapAmenitiesFetchRequested event,
    Emitter<MapState> emit,
  ) async {
    // One request at a time. If the map moves meanwhile, only the latest view
    // is loaded next.
    _pendingBounds = event.bounds;
    if (_isFetching) return;
    _isFetching = true;
    emit(state.copyWith(isLoading: true, error: () => null));

    String? error;
    while (_pendingBounds != null && !isClosed) {
      final bounds = _pendingBounds!;
      _pendingBounds = null;
      try {
        final amenities = await _amenityRepository.fetchAmenities(bounds);
        error = null;
        emit(state.copyWith(amenities: amenities));
      } on Object catch (e) {
        error = '$e';
      }
    }

    _isFetching = false;
    emit(state.copyWith(isLoading: false, error: () => error));
  }

  void _onUserLocationUpdated(
    MapUserLocationUpdated event,
    Emitter<MapState> emit,
  ) {
    emit(state.copyWith(userLocation: event.location));
  }

  Future<void> _onDarkModeSet(
    MapDarkModeSet event,
    Emitter<MapState> emit,
  ) async {
    emit(state.copyWith(isDark: event.isDark));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isDarkKey, event.isDark);
    await prefs.setBool(_isSatelliteKey, state.satellite);
  }

  Future<void> _onSatelliteModeSet(
    MapSatelliteModeSet event,
    Emitter<MapState> emit,
  ) async {
    emit(state.copyWith(satellite: event.satellite));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isDarkKey, state.isDark);
    await prefs.setBool(_isSatelliteKey, event.satellite);
  }

  Future<void> _onAmenityTypeToggled(
    MapAmenityTypeToggled event,
    Emitter<MapState> emit,
  ) async {
    final updated = Set<String>.from(state.visibleAmenityTypes);
    if (updated.contains(event.type)) {
      updated.remove(event.type);
    } else {
      updated.add(event.type);
    }
    emit(state.copyWith(visibleAmenityTypes: updated));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_visibleAmenityTypesKey, updated.toList());
  }
}
