import '../i18n/tr.dart';

/// Stands between the reading and the plural in the reading a scan returns,
/// "/ʃtuːl/ · Pl. die Stühle". Keep in step with PLURAL_MARK of the function
/// gemini-vision-scan.
const readingPluralMark = ' · Pl. ';

/// Whether the plural of a noun is shown to people learning [language]. It has
/// to be learned with the noun almost everywhere; English mostly adds an "s".
bool showsPlural(String language) => language != 'en';

/// What the scan writes before a Spanish, Italian or Portuguese noun.
final _article = RegExp(
    r"^((el|la|los|las|un|uno|una|i|gli|le|o|a|os|as) |un')",
    caseSensitive: false);
final _latin = RegExp(r'^[a-z]', caseSensitive: false);

/// Photos do not remember their language, and those from before 2026-12-28 have
/// English plurals. Only there both stand without an article: German has "die
/// Stühle", French "des chaises", Spanish "la silla" and Russian its own letters.
bool _isEnglish(String word, String plural) =>
    _latin.hasMatch(plural) &&
    !plural.startsWith('die ') &&
    !plural.startsWith('des ') &&
    !_article.hasMatch(word.trim());

/// The reading of [word] and its plural, each null when there is none to show.
({String? reading, String? plural}) splitReading(
  String? text, {
  required String word,
}) {
  final (reading, plural) = switch (text?.lastIndexOf(readingPluralMark)) {
    null || -1 => (text, null),
    final at => (
        text!.substring(0, at),
        text.substring(at + readingPluralMark.length),
      ),
  };
  String? filled(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
  final shown = filled(plural);
  return (
    reading: filled(reading),
    plural: shown == null || _isEnglish(word, shown) ? null : shown,
  );
}

String pluralLabel(String plural) => tr('Số nhiều: {0}', [plural]);

/// The reading and the plural as they stand below a word, one line each.
List<String> readingLines(String? text, {required String word}) {
  final (:reading, :plural) = splitReading(text, word: word);
  return [
    if (reading != null) reading,
    if (plural != null) pluralLabel(plural),
  ];
}
