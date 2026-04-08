import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloce/presentation/bloc/app_settings_event.dart';
import 'package:veloce/presentation/bloc/app_settings_state.dart';

class AppSettingsBloc extends Bloc<AppSettingsEvent, AppSettingsState> {
  AppSettingsBloc() : super(const AppSettingsState()) {
    on<AppSettingsLoadRequested>(_onLoadRequested);
    on<AppThemeChanged>(_onThemeChanged);
    on<AppLocaleChanged>(_onLocaleChanged);
  }

  static const _themeModeKey = 'app_theme_mode';
  static const _localeKey = 'app_locale';

  Future<void> _onLoadRequested(
    AppSettingsLoadRequested event,
    Emitter<AppSettingsState> emit,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final themeModeName = prefs.getString(_themeModeKey);
    final languageCode = prefs.getString(_localeKey) ?? 'en';

    emit(
      state.copyWith(
        themeMode: _themeModeFromName(themeModeName),
        locale: Locale(languageCode),
      ),
    );
  }

  Future<void> _onThemeChanged(
    AppThemeChanged event,
    Emitter<AppSettingsState> emit,
  ) async {
    emit(state.copyWith(themeMode: event.themeMode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, event.themeMode.name);
  }

  Future<void> _onLocaleChanged(
    AppLocaleChanged event,
    Emitter<AppSettingsState> emit,
  ) async {
    emit(state.copyWith(locale: event.locale));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localeKey, event.locale.languageCode);
  }

  ThemeMode _themeModeFromName(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}
