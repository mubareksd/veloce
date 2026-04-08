import 'package:flutter/material.dart';
import 'package:veloce/core/l10n/l10n.dart';

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({
    required this.selectedThemeMode,
    required this.selectedLocale,
    required this.onThemeChanged,
    required this.onLocaleChanged,
    super.key,
  });

  final ThemeMode selectedThemeMode;
  final Locale selectedLocale;
  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<Locale> onLocaleChanged;

  static const _languageOptions = <({Locale locale, String label})>[
    (locale: Locale('en'), label: 'English'),
    (locale: Locale('am'), label: 'አማርኛ'),
    (locale: Locale('ar'), label: 'العربية'),
    (locale: Locale('aa'), label: 'Qafar Af'),
    (locale: Locale('om'), label: 'Afaan Oromoo'),
    (locale: Locale('so'), label: 'Soomaali'),
    (locale: Locale('ti'), label: 'ትግርኛ'),
  ];

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final l10n = context.l10n;

    final child = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.settingsLabel,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.themeLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.system,
          groupValue: selectedThemeMode,
          title: Text(l10n.themeSystem),
          onChanged: (value) {
            if (value != null) {
              onThemeChanged(value);
            }
          },
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.light,
          groupValue: selectedThemeMode,
          title: Text(l10n.themeLight),
          onChanged: (value) {
            if (value != null) {
              onThemeChanged(value);
            }
          },
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.dark,
          groupValue: selectedThemeMode,
          title: Text(l10n.themeDark),
          onChanged: (value) {
            if (value != null) {
              onThemeChanged(value);
            }
          },
        ),
        const SizedBox(height: 16),
        Text(
          l10n.languageLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<Locale>(
          value: selectedLocale,
          items: _languageOptions
              .map(
                (option) => DropdownMenuItem<Locale>(
                  value: option.locale,
                  child: Text(option.label),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              onLocaleChanged(value);
            }
          },
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.closeLabel),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.all(16),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );
    }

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
