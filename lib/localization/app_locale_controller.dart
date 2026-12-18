import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/audio/ai_pace_audio_coach_service.dart';

class AppLocaleController extends ValueNotifier<Locale> {
  AppLocaleController._() : super(_initialLocale()) {
    Intl.defaultLocale = value.languageCode;
  }

  static const Locale _defaultLocale = Locale('en');
  static const String _preferenceKey = 'app_locale_code';

  static final AppLocaleController instance = AppLocaleController._();

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('cs'),
    Locale('de'),
    Locale('es'),
  ];

  static const List<LanguageOption> supportedLanguages = <LanguageOption>[
    LanguageOption(
      code: 'en',
      locale: Locale('en'),
      nativeName: 'English',
      englishName: 'English',
    ),
    LanguageOption(
      code: 'cs',
      locale: Locale('cs'),
      nativeName: 'Čeština',
      englishName: 'Czech',
    ),
    LanguageOption(
      code: 'de',
      locale: Locale('de'),
      nativeName: 'Deutsch',
      englishName: 'German',
    ),
    LanguageOption(
      code: 'es',
      locale: Locale('es'),
      nativeName: 'Español',
      englishName: 'Spanish',
    ),
  ];

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final storedCode = prefs.getString(_preferenceKey);
    value = _localeFromCode(storedCode) ?? _defaultLocale;
    Intl.defaultLocale = value.languageCode;
    await AiPaceAudioCoachService.instance.loadPreferences(
      appLocaleCode: value.languageCode,
    );
  }

  Future<void> setLocaleCode(String code) async {
    final locale = _localeFromCode(code) ?? _defaultLocale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferenceKey, locale.languageCode);
    await AiPaceAudioCoachService.instance.syncWithAppLocale(
      locale.languageCode,
    );
    if (value == locale) return;
    value = locale;
    Intl.defaultLocale = locale.languageCode;
  }

  String get currentCode => value.languageCode;

  static Locale resolveSystemLocale(Locale? locale) {
    return _defaultLocale;
  }

  static Locale _initialLocale() {
    return _defaultLocale;
  }

  static Locale? _localeFromCode(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final locale in supportedLocales) {
      if (locale.languageCode == code.toLowerCase()) {
        return locale;
      }
    }
    return null;
  }
}

class LanguageOption {
  const LanguageOption({
    required this.code,
    required this.locale,
    required this.nativeName,
    required this.englishName,
  });

  final String code;
  final Locale locale;
  final String nativeName;
  final String englishName;
}
