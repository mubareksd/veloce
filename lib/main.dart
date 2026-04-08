import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:veloce/core/services/service_locator.dart';
import 'package:veloce/presentation/config/responsive_config.dart';
import 'package:veloce/presentation/pages/splash_page.dart';
import 'package:veloce/presentation/theme/app_theme.dart';

void main() {
  serviceLocator.setup();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Veloce',
      themeMode: ThemeMode.system,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => ResponsiveBreakpoints.builder(
        child: Builder(
          builder: (context) => ResponsiveScaledBox(
            width: ResponsiveValue<double>(
              context,
              defaultValue: 600,
              conditionalValues: ResponsiveConfig.getResponsiveWidth(context),
            ).value,
            child: child!,
          ),
        ),
        breakpoints: ResponsiveConfig.breakpoints,
      ),
      home: SplashPage(amenityRepository: serviceLocator.amenityRepository),
    );
  }
}
