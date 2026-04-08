import 'package:flutter/material.dart';

sealed class AppSettingsEvent {
  const AppSettingsEvent();
}

final class AppSettingsLoadRequested extends AppSettingsEvent {
  const AppSettingsLoadRequested();
}

final class AppThemeChanged extends AppSettingsEvent {
  const AppThemeChanged(this.themeMode);

  final ThemeMode themeMode;
}

final class AppLocaleChanged extends AppSettingsEvent {
  const AppLocaleChanged(this.locale);

  final Locale locale;
}
