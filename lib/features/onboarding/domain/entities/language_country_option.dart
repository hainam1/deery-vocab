class LanguageCountryOption {
  const LanguageCountryOption({
    required this.countryCode,
    required this.countryName,
    required this.languageCode,
    required this.languageName,
  });

  final String countryCode;
  final String countryName;
  final String languageCode;
  final String languageName;

  String get locale => '$languageCode-$countryCode';

  String get flag => String.fromCharCodes(
        countryCode.codeUnits.map((unit) => unit + 127397),
      );
}

/// An English locale saved for another country still means English.
LanguageCountryOption languageCountryByLocale(String locale) {
  final language = locale.split('-').first;
  return kLanguageCountries.firstWhere(
    (option) => option.languageCode == language,
    orElse: () => kLanguageCountries.first,
  );
}

/// Languages a photo scan can answer in. The scan server and the database hold
/// the same list: `learning_language.ts` and `user_language_profiles`.
final learningLanguageCodes = <String>{
  for (final option in kLanguageCountries.skip(1)) option.languageCode,
};

/// Vietnamese first, then one country for each language that can be studied.
const kLanguageCountries = <LanguageCountryOption>[
  LanguageCountryOption(
      countryCode: 'VN',
      countryName: 'Việt Nam',
      languageCode: 'vi',
      languageName: 'Tiếng Việt'),
  LanguageCountryOption(
      countryCode: 'US',
      countryName: 'Hoa Kỳ',
      languageCode: 'en',
      languageName: 'Tiếng Anh'),
  LanguageCountryOption(
      countryCode: 'CN',
      countryName: 'Trung Quốc',
      languageCode: 'zh',
      languageName: 'Tiếng Trung'),
  LanguageCountryOption(
      countryCode: 'JP',
      countryName: 'Nhật Bản',
      languageCode: 'ja',
      languageName: 'Tiếng Nhật'),
  LanguageCountryOption(
      countryCode: 'KR',
      countryName: 'Hàn Quốc',
      languageCode: 'ko',
      languageName: 'Tiếng Hàn'),
  LanguageCountryOption(
      countryCode: 'FR',
      countryName: 'Pháp',
      languageCode: 'fr',
      languageName: 'Tiếng Pháp'),
  LanguageCountryOption(
      countryCode: 'DE',
      countryName: 'Đức',
      languageCode: 'de',
      languageName: 'Tiếng Đức'),
  LanguageCountryOption(
      countryCode: 'ES',
      countryName: 'Tây Ban Nha',
      languageCode: 'es',
      languageName: 'Tiếng Tây Ban Nha'),
  LanguageCountryOption(
      countryCode: 'IT',
      countryName: 'Ý',
      languageCode: 'it',
      languageName: 'Tiếng Ý'),
  LanguageCountryOption(
      countryCode: 'BR',
      countryName: 'Brazil',
      languageCode: 'pt',
      languageName: 'Tiếng Bồ Đào Nha'),
  LanguageCountryOption(
      countryCode: 'RU',
      countryName: 'Nga',
      languageCode: 'ru',
      languageName: 'Tiếng Nga'),
  LanguageCountryOption(
      countryCode: 'TH',
      countryName: 'Thái Lan',
      languageCode: 'th',
      languageName: 'Tiếng Thái'),
  LanguageCountryOption(
      countryCode: 'ID',
      countryName: 'Indonesia',
      languageCode: 'id',
      languageName: 'Tiếng Indonesia'),
];
