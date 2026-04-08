import 'package:flutter/material.dart';
import 'package:veloce/presentation/utils/amenity_utils.dart';

class FilterDialog extends StatelessWidget {
  const FilterDialog({
    required this.visibleAmenityTypes,
    required this.onAmenityTypeToggled,
    super.key,
  });
  final Set<String> visibleAmenityTypes;
  final Function(String) onAmenityTypeToggled;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final type in ['fuel', 'parking', 'car_wash', 'charging_station'])
          CheckboxListTile(
            title: Text(AmenityUtils.getDisplayName(type)),
            value: visibleAmenityTypes.contains(type),
            onChanged: (value) {
              onAmenityTypeToggled(type);
              if (isMobile) {
                Navigator.of(context).pop();
              }
            },
          ),
      ],
    );

    if (isMobile) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.all(16),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );
    } else {
      return Material(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        child: SizedBox(
          width: 400,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );
    }
  }
}
