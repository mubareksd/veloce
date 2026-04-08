import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';

class ResponsiveConfig {
  static const List<Breakpoint> breakpoints = <Breakpoint>[
    Breakpoint(start: 0, end: 400, name: PHONE),
    Breakpoint(start: 401, end: 600, name: MOBILE),
    Breakpoint(start: 601, end: 1200, name: TABLET),
    Breakpoint(start: 1201, end: double.infinity, name: DESKTOP),
  ];

  static List<Condition<double>> getResponsiveWidth(BuildContext context) =>
      <Condition<double>>[
        const Condition<double>.equals(name: PHONE, value: 450),
        const Condition<double>.equals(name: MOBILE, value: 600),
        const Condition<double>.equals(name: TABLET, value: 1200),
        Condition<double>.equals(
          name: DESKTOP,
          value: MediaQuery.sizeOf(context).width,
        ),
      ];
}
