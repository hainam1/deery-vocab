import 'dart:io';

import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/onboarding/domain/entities/language_country_option.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mỗi ngôn ngữ xuất hiện một lần với locale và cờ hợp lệ', () {
    final codes = [for (final o in kLanguageCountries) o.languageCode];
    expect(codes.toSet(), hasLength(codes.length));
    expect(learningLanguageCodes, codes.skip(1).toSet());
    for (final option in kLanguageCountries) {
      expect(option.locale, matches(RegExp(r'^[a-z]{2,3}-[A-Z]{2}$')));
      expect(option.flag.runes, hasLength(2));
    }
  });

  test('locale cũ của nước khác vẫn ra đúng ngôn ngữ', () {
    expect(languageCountryByLocale('ja-JP').languageName, 'Tiếng Nhật');
    expect(languageCountryByLocale('en-GB').languageCode, 'en');
    expect(languageCountryByLocale('xx-XX').languageCode, 'vi');
  });

  test('app, máy chủ quét ảnh và database dùng chung một danh sách', () {
    final server =
        File('supabase/functions/gemini-vision-scan/learning_language.ts')
            .readAsStringSync();
    expect(
      RegExp(r'^  ([a-z]{2}): \{', multiLine: true)
          .allMatches(server)
          .map((match) => match[1]),
      unorderedEquals(learningLanguageCodes),
    );
    final sql =
        File('supabase/migrations/20261224150000_add_learning_languages.sql')
            .readAsStringSync();
    final lists =
        RegExp(r"\(\s*('vi', 'en', 'zh'[^)]*)\)").allMatches(sql).toList();
    expect(lists, hasLength(2));
    for (final list in lists) {
      expect(
        RegExp("'([a-z]{2})'").allMatches(list[1]!).map((match) => match[1]),
        unorderedEquals({'vi', ...learningLanguageCodes}),
      );
    }
  });

  test('hồ sơ nhận mọi ngôn ngữ học, tiếng giao tiếp chỉ Việt hoặc Anh', () {
    LanguageProfile profile(String native, String learning) => LanguageProfile(
          userId: 'u',
          nativeLanguageCode: native,
          learningLanguageCode: learning,
        );
    for (final code in learningLanguageCodes) {
      expect(profile('vi', code).isValid, isTrue, reason: code);
    }
    expect(profile('en', 'vi').isValid, isTrue);
    expect(profile('ja', 'en').isValid, isFalse);
    expect(profile('vi', 'xx').isValid, isFalse);
    expect(profile('en', 'en').isValid, isFalse);
    expect(languageLabel('ko'), 'Tiếng Hàn');
  });
}
