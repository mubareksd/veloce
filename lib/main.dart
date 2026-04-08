import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloctter_bloc.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:veloce/core/l10n/l10n.dart';
import 'package:veloce/core/localizations/localizations.dart';
import 'package:veloce/core/services/service_locator.dart';
import 'package:veloce/presentation/bloc/app_settings_bloc.dart';
import 'package:veloce/presentation/bloc/app_settings_event.dart';
import 'package:veloce/presentation/bloc/app_settings_state.dart';
import 'package:veloce/presentation/config/responsive_config.dart';
import 'package:veloce/presentation/pages/splash_page.dart';
import 'package:veloce/presentation/theme/app_theme.dart';

void main() {
  setupServiceLocator();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<AppSettingsBloc>()..add(const AppSettingsLoadRequested()),
      child: BlocBuilder<AppSettingsBloc, AppSettingsState>(
        builder: (context, state) => MaterialApp(
          onGenerateTitle: (context) => context.l10n.appTitle,
          themeMode: state.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => ResponsiveBreakpoints.builder(
            child: Builder(
              builder: (context) => ResponsiveScaledBox(
                width: ResponsiveValue<double>(
                  context,
                  defaultValue: 600,
                  conditionalValues: ResponsiveConfig.getResponsiveWidth(
                    context,
                  ),
                ).value,
                child: child!,
              ),
            ),
            breakpoints: ResponsiveConfig.breakpoints,
          ),
          locale: state.locale,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            TiMaterialLocalizations.delegate,
            TiWidgetsLocalization.delegate,
            TiCupertinoLocalization.delegate,
            AaMaterialLocalizations.delegate,
            AaWidgetsLocalization.delegate,
            AaCupertinoLocalization.delegate,
            SoMaterialLocalizations.delegate,
            SoWidgetsLocalization.delegate,
            SoCupertinoLocalization.delegate,
            OmMaterialLocalizations.delegate,
            OmWidgetsLocalization.delegate,
            OmCupertinoLocalization.delegate,
          ],
          supportedLocales: const [
            ...AppLocalizations.supportedLocales,
          ],
          home: const SplashPage(),
        ),
      ),
    );
  }
}
