import '../../../../core/i18n/tr.dart';
import '../../../onboarding/domain/entities/language_country_option.dart';

/// Languages chat can translate a message into.
const nativeLanguageCodes = <String>{'vi', 'en'};
const supportedProficiencyLevels = <String>{
  'beginner',
  'intermediate',
  'advanced',
};

class LanguageProfile {
  const LanguageProfile({
    required this.userId,
    required this.nativeLanguageCode,
    required this.learningLanguageCode,
    this.proficiencyLevel = 'beginner',
  });

  final String userId;
  final String nativeLanguageCode;
  final String learningLanguageCode;
  final String proficiencyLevel;

  bool get isValid =>
      userId.isNotEmpty &&
      nativeLanguageCodes.contains(nativeLanguageCode) &&
      canLearnLanguage(learningLanguageCode) &&
      nativeLanguageCode != learningLanguageCode &&
      supportedProficiencyLevels.contains(proficiencyLevel);

  Map<String, Object?> toJson() => {
        'user_id': userId,
        'native_language_code': nativeLanguageCode,
        'learning_language_code': learningLanguageCode,
        'proficiency_level': proficiencyLevel,
      };

  static LanguageProfile? tryFromJson(Map<String, Object?> json) {
    final profile = LanguageProfile(
      userId: json['user_id'] as String? ?? '',
      nativeLanguageCode: json['native_language_code'] as String? ?? '',
      learningLanguageCode: json['learning_language_code'] as String? ?? '',
      proficiencyLevel: json['proficiency_level'] as String? ?? 'beginner',
    );
    return profile.isValid ? profile : null;
  }
}

/// Vietnamese stays valid for accounts that already study it.
bool canLearnLanguage(String? code) =>
    code == 'vi' || learningLanguageCodes.contains(code);

String languageLabel(String? code) {
  for (final option in kLanguageCountries) {
    if (option.languageCode == code) return tr(option.languageName);
  }
  return tr('Chưa thiết lập');
}

/// The language inside a sentence: "tiếng Đức".
String languageInSentence(String? code) =>
    languageLabel(code).replaceFirst(RegExp('^Tiếng '), 'tiếng ');

String proficiencyLabel(String code) => switch (code) {
      'intermediate' => tr('Trung cấp'),
      'advanced' => tr('Nâng cao'),
      _ => tr('Mới bắt đầu'),
    };
