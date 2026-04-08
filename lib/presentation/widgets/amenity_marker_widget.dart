import 'package:flutter/material.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/presentation/utils/amenity_utils.dart';
import 'package:veloce/presentation/utils/extensions.dart';

class AmenityMarkerWidget extends StatelessWidget {
  const AmenityMarkerWidget({required this.amenity, super.key});
  final AmenityMarker amenity;

  @override
  Widget build(BuildContext context) {
    final provider = amenity.provider ?? 'Unknown provider';
    return Tooltip(
      message: '${amenity.type}: ${amenity.name ?? "N/A"}\n$provider',
      child: Container(
        decoration: BoxDecoration(
          color: AmenityUtils.getColorByType(amenity.type, context.colorScheme),
          shape: BoxShape.circle,
          border: Border.all(color: context.colorScheme.surface, width: 1.5),
        ),
        child: Icon(
          AmenityUtils.getIconByType(amenity.type),
          color: context.colorScheme.surface,
          size: 16,
        ),
      ),
    );
  }
}
