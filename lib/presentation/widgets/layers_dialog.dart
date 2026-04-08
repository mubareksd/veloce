import 'package:flutter/material.dart';

class LayersDialog extends StatelessWidget {
  const LayersDialog({
    required this.onLightTap,
    required this.onDarkTap,
    required this.onSatelliteTap,
    super.key,
  });
  final VoidCallback onLightTap;
  final VoidCallback onDarkTap;
  final VoidCallback onSatelliteTap;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.layers),
          title: const Text('Light'),
          onTap: () {
            onLightTap();
            Navigator.of(context).pop();
          },
        ),
        ListTile(
          leading: const Icon(Icons.layers),
          title: const Text('Dark'),
          onTap: () {
            onDarkTap();
            Navigator.of(context).pop();
          },
        ),
        ListTile(
          leading: const Icon(Icons.layers),
          title: const Text('Satellite'),
          onTap: () {
            onSatelliteTap();
            Navigator.of(context).pop();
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
