import 'package:flutter/material.dart';
import 'package:veloce/core/l10n/l10n.dart';
import 'package:veloce/domain/entities/amenity_marker.dart';
import 'package:veloce/presentation/utils/amenity_utils.dart';
import 'package:veloce/presentation/utils/extensions.dart';

class AmenityMarkerWidget extends StatelessWidget {
  const AmenityMarkerWidget({required this.amenity, super.key});
  final AmenityMarker amenity;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = AmenityUtils.getDisplayName(amenity.type, l10n);
    final name = amenity.name ?? l10n.unknownLabel;
    final provider = amenity.provider ?? l10n.unknownLabel;
    return Tooltip(
      message: '$type: $name\n$provider',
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
