import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../library/application/library_spoken_words.dart';
import '../library/domain/entities/photo_note_snapshot.dart';
import '../library/presentation/providers/library_provider.dart';
import '../my_words/my_words.dart';
import '../my_words/word_memory.dart';
import '../solo_arena/domain/arena_models.dart';
import '../word_card/word_card_screen.dart';
import 'flashcard.dart';

/// Cards of a round of own words or of the dictionary. A photo gives them all.
const flashcardsPerRound = 10;

/// The server answers for at most this many words at once.
const _wordsPerRequest = 60;

abstract interface class FlashcardGateway {
  Future<List<Flashcard>> dictionaryCards(String language, ArenaLevel level);

  /// What the word bank knows about [words]; unknown words are left out.
  Future<Map<String, WordInfo>> wordInfo(String language, List<String> words);

  /// The cards of a review given to a group.
  Future<List<Flashcard>> reviewCards(String taskId);

  /// False when the review was closed or is over.
  Future<bool> finishReview(String taskId);
}

class SupabaseFlashcardGateway implements FlashcardGateway {
  SupabaseFlashcardGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  static const _patience = Duration(seconds: 12);
  final SupabaseClient _client;

  @override
  Future<List<Flashcard>> dictionaryCards(
    String language,
    ArenaLevel level,
  ) async {
    final rows = await _client.rpc('get_dictionary_flashcards', params: {
      'p_language': language,
      'p_level': level.name,
      'p_count': flashcardsPerRound,
    }).timeout(_patience);
    if (rows is! List) throw const FormatException('Invalid flashcards');
    return [for (final row in rows) Flashcard.fromDictionary(row, language)];
  }

  @override
  Future<Map<String, WordInfo>> wordInfo(
    String language,
    List<String> words,
  ) async {
    final rows = await _client.rpc('get_word_examples', params: {
      'p_language': language,
      'p_words': words,
    }).timeout(_patience);
    if (rows is! List) throw const FormatException('Invalid word examples');
    return {
      for (final row in rows)
        (row as Map)['word'] as String: WordInfo.fromJson(row),
    };
  }

  @override
  Future<List<Flashcard>> reviewCards(String taskId) async {
    final review = await _client.rpc('get_learning_group_review', params: {
      'p_task_id': taskId,
    }).timeout(_patience);
    if (review is! Map) throw const FormatException('Invalid review');
    return [
      for (final row in review['cards'] as List)
        Flashcard.fromDictionary(row, review['language'] as String),
    ];
  }

  @override
  Future<bool> finishReview(String taskId) async =>
      await _client.rpc('finish_learning_group_review', params: {
        'p_task_id': taskId,
      }).timeout(_patience) ==
      true;
}

final flashcardGatewayProvider =
    Provider<FlashcardGateway>((ref) => SupabaseFlashcardGateway());

/// Null when the photo does not exist or belongs to somebody else.
///
/// Reads once: a photo synchronised in the background must not shuffle the
/// cards somebody is looking at.
final flashcardDeckProvider = FutureProvider.autoDispose
    .family<List<Flashcard>?, FlashcardSource>((ref, source) async {
  if (source is DictionaryFlashcards) {
    return ref
        .read(flashcardGatewayProvider)
        .dictionaryCards(source.language, source.level);
  }
  if (source is ReviewFlashcards) {
    return _uuid.hasMatch(source.taskId)
        ? ref.read(flashcardGatewayProvider).reviewCards(source.taskId)
        : null;
  }
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) return null;
  final learning = await _learningLanguage(ref);
  final library = await ref.read(libraryRepositoryProvider.future);

  if (source is PhotoFlashcards) {
    // The id comes from the address bar.
    if (!_uuid.hasMatch(source.photoNoteId)) return null;
    final photo = await library.getPhotoNoteSnapshot(
      userId: userId,
      photoNoteId: source.photoNoteId,
    );
    return photo == null || photo.photoNote.isDeleted
        ? null
        : photoFlashcards(photo, learning: learning);
  }

  final all = await collectMyWords(
    await library.getPhotoWords(userId: userId),
    learning: learning,
  );
  final memory = await _wordMemory(ref, userId);
  final now = DateTime.now();
  final List<MyWord> words;
  if (source is TodayFlashcards) {
    final language = practiceLanguage(all, learning: learning);
    words = wordsForToday(findMyWords(all, language: language), memory, now);
  } else {
    final language = source is MyFlashcards ? source.language : null;
    // Another selection each time, but what needs practice comes first.
    final (:due, :fresh, :resting) = sortByNeed(
        findMyWords(all, language: language)..shuffle(_random), memory, now);
    words = [...due, ...fresh, ...resting..shuffle(_random)];
  }
  final cards = <Flashcard>[];
  for (final word in words) {
    if (cards.length >= flashcardsPerRound) break;
    final photo = await library.getPhotoNoteSnapshot(
      userId: userId,
      photoNoteId: word.photoNoteIds.first,
    );
    if (photo == null) continue;
    cards.addAll(photoFlashcards(photo, learning: learning).where(
        (card) => normalizeMyWord(card.word) == normalizeMyWord(word.word)));
  }
  return cards..shuffle(_random);
});

/// Cards can be shown without it.
Future<WordMemory> _wordMemory(Ref ref, String userId) async {
  try {
    final learning = await ref.read(learningRepositoryProvider.future);
    return {
      for (final progress
          in await learning.watchSrsProgress(userId: userId).first)
        progress.vocabKey: progress,
    };
  } catch (error) {
    debugPrint('Word memory unavailable: ${error.runtimeType}');
    return const {};
  }
}

/// Tells the group that this person did the review. Asking again is harmless.
final reviewFinishedProvider = FutureProvider.autoDispose.family<bool, String>(
    (ref, taskId) => ref.read(flashcardGatewayProvider).finishReview(taskId));

final _random = Random();
final _uuid = RegExp(r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$');

Future<String?> _learningLanguage(Ref ref) async {
  if (ref.read(languageProfileProvider).profile == null) {
    // Opened by its address, before the profile has arrived.
    await ref
        .read(languageProfileProvider.notifier)
        .refresh()
        .timeout(const Duration(seconds: 4), onTimeout: () {});
  }
  return ref.read(languageProfileProvider).profile?.learningLanguageCode;
}

/// The words of a photo with the owner's corrections, each word once.
@visibleForTesting
List<Flashcard> photoFlashcards(PhotoNoteSnapshot photo, {String? learning}) {
  final language = photoWordLanguage(photo, learning: learning);
  final words = cardWords(photo);
  return _different([
    for (final (index, word) in words.indexed)
      Flashcard(
        word: word.word,
        language: language,
        phonetic: word.phonetic,
        meaning: word.meaning,
        partOfSpeech: photo.detections[index].partOfSpeech,
        photoNoteId: photo.photoNote.id,
        box: word.box,
      ),
  ]);
}

List<Flashcard> _different(List<Flashcard> cards) {
  final seen = <(String, String)>{};
  return [
    for (final card in cards)
      if (seen.add((card.language, card.word.trim().toLowerCase()))) card,
  ];
}

/// Words to look up together: one language, one word per line.
typedef WordQuery = ({String language, String words});

/// One request for each language of the photo words in a round.
List<WordQuery> wordQueries(List<Flashcard> cards) {
  final byLanguage = <String, List<String>>{};
  for (final card in cards) {
    if (card.info == null &&
        arenaLanguages.contains(card.language) &&
        card.word.length <= 100 &&
        !card.word.contains('\n')) {
      byLanguage.putIfAbsent(card.language, () => []).add(card.word);
    }
  }
  return [
    for (final MapEntry(key: language, value: words) in byLanguage.entries)
      (language: language, words: words.take(_wordsPerRequest).join('\n')),
  ];
}

final wordInfoProvider = FutureProvider.autoDispose
    .family<Map<String, WordInfo>, WordQuery>((ref, query) => ref
        .watch(flashcardGatewayProvider)
        .wordInfo(query.language, query.words.split('\n')));

/// Whether a new card is read aloud by itself. Kept on this device.
class FlashcardAutoPlay extends StateNotifier<bool> {
  FlashcardAutoPlay() : super(true) {
    _load();
  }

  static const _key = 'flashcard_auto_play_v1';
  bool _changed = false;

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getBool(_key);
      if (mounted && !_changed && saved != null) state = saved;
    } catch (error) {
      debugPrint('Flashcard setting unavailable: ${error.runtimeType}');
    }
  }

  Future<void> toggle() async {
    _changed = true;
    state = !state;
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, state);
    } catch (error) {
      debugPrint('Flashcard setting not kept: ${error.runtimeType}');
    }
  }
}

final flashcardAutoPlayProvider =
    StateNotifierProvider<FlashcardAutoPlay, bool>((_) => FlashcardAutoPlay());
