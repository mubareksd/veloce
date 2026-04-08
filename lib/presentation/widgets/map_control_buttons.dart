import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:veloce/core/l10n/l10n.dart';
import 'package:veloce/presentation/utils/extensions.dart';

class MapControlButtons extends StatelessWidget {
  const MapControlButtons({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onLocate,
    required this.onRotate,
    required this.onFilter,
    required this.onLayers,
    required this.onSettings,
    super.key,
  });
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onLocate;
  final VoidCallback onRotate;
  final VoidCallback onFilter;
  final VoidCallback onLayers;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Stack(
      children: [
        // Top-right control buttons
        Positioned(
          top: 20,
          right: 20,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colorScheme.surface,
                  foregroundColor: context.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: onFilter,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedFilter),
                label: Text(l10n.filterLabel),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colorScheme.surface,
                  foregroundColor: context.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: onLayers,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedLayers01),
                label: Text(l10n.layersLabel),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colorScheme.surface,
                  foregroundColor: context.colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: onSettings,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedSettings02),
                label: Text(l10n.settingsLabel),
              ),
            ],
          ),
        ),

        // Direction button
        Positioned(
          bottom: 160,
          right: 20,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: context.colorScheme.surface,
              foregroundColor: context.colorScheme.onSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: onRotate,
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedArrowUp01),
          ),
        ),

        // Zoom buttons
        Positioned(
          bottom: 70,
          right: 20,
          child: Column(
            children: [
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: context.colorScheme.surface,
                  foregroundColor: context.colorScheme.onSurface,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(8),
                      topRight: Radius.circular(8),
                    ),
                  ),
                ),
                onPressed: onZoomIn,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedPlusSign),
              ),
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: context.colorScheme.surface,
                  foregroundColor: context.colorScheme.onSurface,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                    ),
                  ),
                ),
                onPressed: onZoomOut,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedMinusSign),
              ),
            ],
          ),
        ),

        // Locate button
        Positioned(
          bottom: 20,
          right: 20,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: context.colorScheme.surface,
              foregroundColor: context.colorScheme.onSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: onLocate,
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedGps01),
          ),
        ),
      ],
    );
  }
}
