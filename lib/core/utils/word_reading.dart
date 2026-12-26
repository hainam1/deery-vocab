import '../i18n/tr.dart';

/// Stands between the reading and the plural in the reading a scan returns,
/// "/ʃtuːl/ · Pl. die Stühle". Keep in step with PLURAL_MARK of the function
/// gemini-vision-scan.
const readingPluralMark = ' · Pl. ';

/// The reading of a word and its plural, each null when there is none.
({String? reading, String? plural}) splitReading(String? text) {
  final (reading, plural) = switch (text?.lastIndexOf(readingPluralMark)) {
    null || -1 => (text, null),
    final at => (
        text!.substring(0, at),
        text.substring(at + readingPluralMark.length),
      ),
  };
  String? filled(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
  return (reading: filled(reading), plural: filled(plural));
}

String pluralLabel(String plural) => tr('Số nhiều: {0}', [plural]);

/// The reading and the plural as they stand below a word, one line each.
List<String> readingLines(String? text) {
  final (:reading, :plural) = splitReading(text);
  return [
    if (reading != null) reading,
    if (plural != null) pluralLabel(plural),
  ];
}
