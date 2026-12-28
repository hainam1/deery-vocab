import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../../core/utils/search_text.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../library/application/library_spoken_words.dart';
import '../library/domain/repositories/library_repository.dart';
import '../library/presentation/providers/library_provider.dart';
import 'topic_words.dart';
import 'word_topics.dart';

/// A word of the person's own album, however many photos show it.
@immutable
class MyWord {
  const MyWord({
    required this.word,
    required this.language,
    required this.photoNoteIds,
    this.phonetic,
    this.meaning,
    this.partOfSpeech,
    this.topics = const {},
    this.lessonPhotoIds = const {},
  });

  /// Exactly as next to the photo, so that both find the same recording.
  final String word;
  final String language;
  final String? phonetic;
  final String? meaning;
  final String? partOfSpeech;

  /// Of `photoTopics`; empty when no topic is known.
  final Set<String> topics;

  /// The newest photo first.
  final List<String> photoNoteIds;

  /// Those of [photoNoteIds] in which a lesson can ask for it.
  final Set<String> lessonPhotoIds;
}

String normalizeMyWord(String word) => unorm.nfc(word.trim()).toLowerCase();

String? _filled(String? text) =>
    text == null || text.trim().isEmpty ? null : text.trim();

/// Every word once for each language, the newest first. Corrections of the
/// owner win; what the newest photo lacks comes from an older one. A topic comes
/// from the scan ([scanned]), or else from the lists of photo homework.
Future<List<MyWord>> collectMyWords(
  List<PhotoWord> rows, {
  String? learning,
  Map<String, Map<String, String>> scanned = const {},
}) async {
  final photos = <String, List<PhotoWord>>{};
  for (final row in rows) {
    photos.putIfAbsent(row.photoNoteId, () => []).add(row);
  }
  final words = <(String, String), MyWord>{};
  for (final (index, photo) in photos.values.indexed) {
    // In small parts: this must not hold up what is on the screen.
    if (index > 0 && index % 20 == 0) await Future<void>.delayed(Duration.zero);
    final language = photoWordsLanguage(photo, learning: learning);
    for (final row in photo) {
      final word = _filled(row.correctedWord) ?? row.wordRaw.trim();
      if (word.isEmpty) continue;
      final key = (language, normalizeMyWord(word));
      final known = words[key];
      // The scan looked at its own word, not at the one put in its place.
      final topic = normalizeMyWord(word) == normalizeMyWord(row.wordRaw)
          ? (scanned[row.photoNoteId] ?? const {})[row.wordRaw.trim()]
          : null;
      words[key] = MyWord(
        word: known?.word ?? word,
        language: language,
        phonetic: known?.phonetic ??
            _filled(row.correctedPhonetic) ??
            _filled(row.phonetic),
        meaning: known?.meaning ??
            _filled(row.correctedMeaningVi) ??
            _filled(row.meaningVi),
        partOfSpeech: known?.partOfSpeech ?? _filled(row.partOfSpeech),
        topics: {
          ...?known?.topics,
          if (topic != null && isWordTopic(topic)) topic,
        },
        photoNoteIds: {...?known?.photoNoteIds, row.photoNoteId}.toList(),
        lessonPhotoIds: {
          ...?known?.lessonPhotoIds,
          if (row.inLesson) row.photoNoteId,
        },
      );
    }
  }
  return [
    for (final word in words.values)
      word.topics.isNotEmpty
          ? word
          : MyWord(
              word: word.word,
              language: word.language,
              phonetic: word.phonetic,
              meaning: word.meaning,
              partOfSpeech: word.partOfSpeech,
              topics: listedWordTopics(word.word, word.language, word.meaning),
              photoNoteIds: word.photoNoteIds,
              lessonPhotoIds: word.lessonPhotoIds,
            ),
  ];
}

/// All words of the album; read again when a photo comes, changes or goes.
final myWordsProvider = FutureProvider.autoDispose<List<MyWord>>((ref) async {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) return const [];
  final learning = ref.watch(languageProfileProvider
      .select((state) => state.profile?.learningLanguageCode));
  await ref.watch(libraryPhotoNotesProvider.future);
  final library = await ref.watch(libraryRepositoryProvider.future);
  return collectMyWords(
    await library.getPhotoWords(userId: userId),
    learning: learning,
    scanned: await library.getScannedTopics(userId: userId),
  );
});

/// The languages of [words], the one with the most words first.
List<String> myWordLanguages(List<MyWord> words) {
  final counts = <String, int>{};
  for (final word in words) {
    counts.update(word.language, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
}

bool _hasTopic(MyWord word, String topic) =>
    topic == otherWordTopic ? word.topics.isEmpty : word.topics.contains(topic);

/// How many of [words] each topic has, in the order of `photoTopics` and the
/// words without one last. Topics without words are left out.
Map<String, int> myWordTopics(List<MyWord> words) => {
      for (final topic in [...topicWords.keys, otherWordTopic])
        if (words.where((word) => _hasTopic(word, topic)).length
            case final count when count > 0)
          topic: count,
    };

/// What to practise when nobody chose: the language being learned, or else the
/// one with the most words. Null without words.
String? practiceLanguage(List<MyWord> words, {String? learning}) {
  final languages = myWordLanguages(words);
  return languages.contains(learning) ? learning : languages.firstOrNull;
}

/// The words that hold [search] in themselves or in their meaning, with or
/// without accents.
List<MyWord> findMyWords(
  List<MyWord> words, {
  String search = '',
  String? language,
  String? topic,
  bool alphabetical = false,
}) {
  final wanted = foldSearchText(unorm.nfc(search.trim()));
  final found = [
    for (final word in words)
      if ((language == null || word.language == language) &&
          (topic == null || _hasTopic(word, topic)) &&
          (wanted.isEmpty ||
              foldSearchText(unorm.nfc(word.word)).contains(wanted) ||
              foldSearchText(unorm.nfc(word.meaning ?? '')).contains(wanted)))
        word,
  ];
  if (alphabetical) {
    final keys = {for (final word in found) word: _sortKey(word)};
    found.sort((a, b) => keys[a]!.compareTo(keys[b]!));
  }
  return found;
}

String _sortKey(MyWord word) =>
    foldSearchText(withoutArticle(unorm.nfc(word.word.trim()), word.language));

final _articles = {
  'en': RegExp(r'^(a|an|the) ', caseSensitive: false),
  'de': RegExp(r'^(der|die|das|ein|eine) ', caseSensitive: false),
  'fr': RegExp(r"^((le|la|les|un|une|des) |l['’])", caseSensitive: false),
  'es': RegExp(r'^(el|la|los|las|un|una) ', caseSensitive: false),
  'it': RegExp(r"^((il|lo|la|i|gli|le|un|uno|una) |l['’]|un['’])",
      caseSensitive: false),
  'pt': RegExp(r'^(o|a|os|as|um|uma) ', caseSensitive: false),
};

/// "der Stuhl" is spelled and sorted as "Stuhl".
String withoutArticle(String word, String language) {
  final article = _articles[language];
  return article == null ? word : word.replaceFirst(article, '');
}
