/// UI text lookup keyed by the Vietnamese source text.
///
/// Vietnamese is the source language, so it needs no catalog. A missing entry
/// falls back to English and then to the Vietnamese source, never to a key.
String tr(String source, [List<Object?> args = const []]) {
  final text = _active[source] ?? _fallback[source] ?? source;
  if (args.isEmpty) return text;
  return text.replaceAllMapped(_placeholder, (match) {
    final index = int.parse(match[1]!);
    return index < args.length ? '${args[index]}' : match[0]!;
  });
}

/// Translates text composed by the server, such as a notification body.
///
/// Fixed sentences are looked up directly. Sentences with a name or a number
/// are matched against [templates], which are ordinary catalog entries.
String trServer(String text, {List<String> templates = serverTemplates}) {
  if (_active.isEmpty && _fallback.isEmpty) return text;
  if (_active.containsKey(text) || _fallback.containsKey(text)) return tr(text);
  for (final template in templates) {
    final parts = template.split(_placeholder);
    final match =
        RegExp('^${parts.map(RegExp.escape).join('(.+?)')}\$').firstMatch(text);
    if (match != null) {
      return tr(template, [
        // An argument can itself be a catalog entry, such as an item name.
        for (var i = 1; i <= match.groupCount; i++) tr(match[i]!),
      ]);
    }
  }
  return text;
}

final _placeholder = RegExp(r'\{(\d+)\}');
Map<String, String> _active = const {};
Map<String, String> _fallback = const {};

void useCatalog(Map<String, String> active, Map<String, String> fallback) {
  _active = active;
  _fallback = fallback;
}

/// Sentences written by the database. `test/core/i18n` checks that every one
/// of them still exists in the migrations.
const serverTemplates = <String>[
  '{0} muốn kết bạn với bạn.',
  '{0} đã chấp nhận lời mời kết bạn.',
  'Trận với {0} đã có kết quả.',
  '{0} chưa thể đấu lúc này.',
  '{0} thách bạn đấu từ vựng với {1} xu vàng.',
  '{0} thách bạn đấu từ vựng.',
  '{0} đã nhận lời. Bạn có 24 giờ để hoàn thành.',
  'Đạt mốc {0} ngày!',
  'Bạn nhận {0} xu vàng cho chuỗi bài học liên tiếp.',
  'Hoàn thành bài học {0}',
  'Chơi lại bài học {0}',
  'Mốc {0} ngày học liên tiếp',
  'Mua {0} ×{1}',
  'Mua {0}',
];
