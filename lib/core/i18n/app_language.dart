import 'dart:ui';

import 'catalogs/en.dart';
import 'tr.dart';

/// The two languages the interface is written in.
///
/// This is separate from the language profile: someone can study Japanese from
/// photos while every button stays Vietnamese.
enum AppLanguage {
  vi('Tiếng Việt', 'Tiếng Việt', {}),
  en('English', 'Tiếng Anh', enCatalog);

  const AppLanguage(this.nativeName, this.vietnameseName, this.catalog);

  final String nativeName;
  final String vietnameseName;
  final Map<String, String> catalog;

  Locale get locale => Locale(name);

  static AppLanguage? fromCode(String? code) =>
      values.where((language) => language.name == code).firstOrNull;

  void activate() => useCatalog(catalog);
}
