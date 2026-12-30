import 'package:flutter/material.dart';
import 'package:veloce/core/l10n/l10n.dart';

class AmenityUtils {
  static Color getColorByType(String type, ColorScheme colorScheme) {
    switch (type) {
      case 'fuel':
        return colorScheme.primary;
      case 'parking':
        return colorScheme.secondary;
      case 'car_wash':
        return colorScheme.tertiary;
      case 'charging_station':
        return Colors.green;
      default:
        return colorScheme.primary;
    }
  }

  static IconData getIconByType(String type) {
    switch (type) {
      case 'fuel':
        return Icons.local_gas_station;
      case 'parking':
        return Icons.local_parking;
      case 'car_wash':
        return Icons.local_car_wash;
      case 'charging_station':
        return Icons.ev_station;
      default:
        return Icons.location_on;
    }
  }

  static String getDisplayName(String type, AppLocalizations l10n) {
    switch (type) {
      case 'fuel':
        return l10n.amenityFuel;
      case 'parking':
        return l10n.amenityParking;
      case 'car_wash':
        return l10n.amenityCarWash;
      case 'charging_station':
        return l10n.amenityCharging;
      default:
        return type;
    }
  }
}
