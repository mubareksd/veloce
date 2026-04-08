import 'package:flutter/material.dart';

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

  static String getDisplayName(String type) {
    switch (type) {
      case 'fuel':
        return 'Fuel Stations';
      case 'parking':
        return 'Parking';
      case 'car_wash':
        return 'Car Wash';
      case 'charging_station':
        return 'Charging Stations';
      default:
        return type;
    }
  }
}
