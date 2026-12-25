import 'package:flutter/material.dart';

class AppLanguageOption {
  final String code;
  final String nativeName;
  final String englishName;
  final String shortCode;
  final bool isRtl;

  const AppLanguageOption({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.shortCode,
    required this.isRtl,
  });
}

const List<AppLanguageOption> appSupportedLanguages = [
  AppLanguageOption(
    code: 'ar',
    nativeName: 'العربية',
    englishName: 'Arabic',
    shortCode: 'AR',
    isRtl: true,
  ),
  AppLanguageOption(
    code: 'en',
    nativeName: 'English',
    englishName: 'English',
    shortCode: 'EN',
    isRtl: false,
  ),
  AppLanguageOption(
    code: 'ur',
    nativeName: 'اردو',
    englishName: 'Urdu',
    shortCode: 'UR',
    isRtl: true,
  ),
  AppLanguageOption(
    code: 'hi',
    nativeName: 'हिन्दी',
    englishName: 'Hindi',
    shortCode: 'HI',
    isRtl: false,
  ),
];

bool isRtlLocale(Locale locale) =>
    locale.languageCode == 'ar' || locale.languageCode == 'ur';

bool isRtlCode(String langCode) => langCode == 'ar' || langCode == 'ur';

class AppTr {
  AppTr._();

  static const List<String> supportedCodes = ['ar', 'en', 'ur', 'hi'];

  static String fontFamilyFor(String langCode) {
    switch (langCode) {
      case 'ar':
        return 'Tajawal';
      case 'ur':
        return 'NotoNaskhArabic';
      case 'hi':
        return 'NotoSansDevanagari';
      default:
        return 'Roboto';
    }
  }

  static AppLanguageOption optionFor(String langCode) {
    return appSupportedLanguages.firstWhere(
      (l) => l.code == langCode,
      orElse: () => appSupportedLanguages.first,
    );
  }

  static String t(
    String langCode, {
    required String ar,
    required String en,
    required String ur,
    required String hi,
  }) {
    switch (langCode) {
      case 'ar':
        return ar;
      case 'ur':
        return ur;
      case 'hi':
        return hi;
      default:
        return en;
    }
  }
}
