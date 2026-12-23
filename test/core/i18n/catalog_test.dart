import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:capy_vocab/core/i18n/app_language.dart';
import 'package:capy_vocab/core/i18n/tr.dart';

final _placeholder = RegExp(r'\{\d+\}');

List<String> _placeholders(String text) =>
    [for (final match in _placeholder.allMatches(text)) match[0]!]..sort();

/// Every literal passed straight to `tr(...)` in the app source.
Set<String> _literalKeys() {
  final call = RegExp(r"""\btr\(\s*((?:'(?:[^'\\\n]|\\.)*'\s*)+)[,)]""");
  final part = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
  final keys = <String>{};
  for (final file in Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .where((file) => !file.path.replaceAll('\\', '/').contains('/i18n/'))) {
    for (final match in call.allMatches(file.readAsStringSync())) {
      keys.add([
        for (final piece in part.allMatches(match[1]!))
          piece[1]!
              .replaceAll(r"\'", "'")
              .replaceAll(r'\n', '\n')
              .replaceAll(r'\$', r'$'),
      ].join());
    }
  }
  return keys;
}

void main() {
  tearDown(() => AppLanguage.vi.activate());

  final translated =
      AppLanguage.values.where((language) => language != AppLanguage.vi);

  for (final language in translated) {
    test('${language.englishName} giữ đủ tham số và không có bản dịch rỗng',
        () {
      expect(language.catalog, isNotEmpty);
      for (final MapEntry(key: source, value: text)
          in language.catalog.entries) {
        expect(text.trim(), isNotEmpty, reason: source);
        expect(_placeholders(text), _placeholders(source), reason: source);
      }
    });
  }

  test('mọi câu trong giao diện đều có bản dịch', () {
    final keys = _literalKeys();
    // Guards the scanner itself: a broken pattern would pass on nothing.
    expect(keys.length, greaterThan(900));
    // English skips words that read the same in both languages.
    final vietnamese = RegExp('[À-ỹđĐ]');
    for (final language in translated) {
      expect(
        keys.where((key) =>
            !language.catalog.containsKey(key) &&
            (language != AppLanguage.en || vietnamese.hasMatch(key))),
        isEmpty,
        reason: language.englishName,
      );
    }
  });

  test('mẫu câu của máy chủ còn khớp với migration và có bản dịch', () {
    final sql = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .map((file) => file.readAsStringSync())
        .join('\n');
    for (final template in serverTemplates) {
      for (final part in template.split(_placeholder)) {
        // The SQL joins these fragments, sometimes across two literals.
        final words = part.trim().replaceFirst(RegExp(r'( với|\.)$'), '');
        expect(sql.contains(words), isTrue, reason: '$template: "$words"');
      }
      for (final language in translated) {
        expect(language.catalog, contains(template));
      }
    }
  });

  test('trServer dịch câu có tên, số và tên vật phẩm', () {
    AppLanguage.en.activate();
    expect(
      trServer('Lan Anh thách bạn đấu từ vựng với 50 xu vàng.'),
      tr('{0} thách bạn đấu từ vựng với {1} xu vàng.', ['Lan Anh', 50]),
    );
    expect(
      trServer('Mua Khiên ×3'),
      allOf(isNot(contains('Khiên')), contains('3')),
    );
    expect(
        trServer('Câu máy chủ mới chưa có mẫu'), 'Câu máy chủ mới chưa có mẫu');

    AppLanguage.vi.activate();
    expect(trServer('Mua Khiên ×3'), 'Mua Khiên ×3');
  });

  test('câu chưa dịch lùi về tiếng Anh rồi tới câu gốc', () {
    useCatalog(const {'a': 'A1'}, const {'a': 'A2', 'b': 'B2 {0}'});
    expect(tr('a'), 'A1');
    expect(tr('b', [7]), 'B2 7');
    expect(tr('c {0}'), 'c {0}');
  });

  test('tham số không bị thay thế lần hai', () {
    expect(tr('{0} và {1}', ['{1}', 'x']), '{1} và x');
  });
}
