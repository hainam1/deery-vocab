import 'dart:ui';

import 'catalogs/en.dart';
import 'catalogs/es.dart';
import 'catalogs/fr.dart';
import 'catalogs/ja.dart';
import 'catalogs/ko.dart';
import 'catalogs/zh.dart';
import 'tr.dart';

/// A language the interface is fully translated into.
///
/// This is separate from the language profile: what someone speaks or studies
/// does not decide which language their buttons are in.
enum AppLanguage {
  vi('Tiếng Việt', 'Vietnamese', 'Tiếng Việt', {}),
  en('English', 'English', 'Tiếng Anh', enCatalog),
  zh('简体中文', 'Chinese (Simplified)', 'Tiếng Trung giản thể', zhCatalog),
  ja('日本語', 'Japanese', 'Tiếng Nhật', jaCatalog),
  ko('한국어', 'Korean', 'Tiếng Hàn', koCatalog),
  es('Español', 'Spanish', 'Tiếng Tây Ban Nha', esCatalog),
  fr('Français', 'French', 'Tiếng Pháp', frCatalog);

  const AppLanguage(
    this.nativeName,
    this.englishName,
    this.vietnameseName,
    this.catalog,
  );

  final String nativeName;
  final String englishName;
  final String vietnameseName;
  final Map<String, String> catalog;

  Locale get locale => Locale(name);

  static AppLanguage? fromCode(String? code) =>
      values.where((language) => language.name == code).firstOrNull;

  /// First supported language in the device's preference order.
  static AppLanguage? fromLocales(List<Locale> locales) {
    for (final locale in locales) {
      final match = fromCode(locale.languageCode);
      if (match != null) return match;
    }
    return null;
  }

  void activate() => useCatalog(
        catalog,
        this == vi ? const {} : enCatalog,
      );
}
