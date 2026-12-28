import 'package:flutter/foundation.dart';

import '../../core/i18n/tr.dart';
import '../library/domain/entities/normalized_bounding_box.dart';
import '../solo_arena/domain/arena_models.dart';

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid flashcard data');
}

/// A sentence of Tatoeba.org. The licence asks for its number and author.
@immutable
class ExampleText {
  const ExampleText({
    required this.id,
    required this.text,
    required this.author,
  });

  factory ExampleText.fromJson(Object? value) {
    final json = _object(value);
    return ExampleText(
      id: json['id'] as int,
      text: json['text'] as String,
      author: json['author'] as String,
    );
  }

  final int id;
  final String text;
  final String author;
}

/// An example sentence. [before] and [word] are its beginning, so the word can
/// be marked where it really stands: 彼女 also holds 女.
@immutable
class FlashcardExample {
  const FlashcardExample({
    required this.sentence,
    required this.before,
    required this.word,
    this.translation,
  });

  factory FlashcardExample.fromJson(Object? value) {
    final json = _object(value);
    final sentence = ExampleText.fromJson(json);
    final before = json['before'] as String;
    final word = json['word'] as String;
    if (!sentence.text.startsWith(before + word)) {
      throw const FormatException('The word is not in its sentence');
    }
    return FlashcardExample(
      sentence: sentence,
      before: before,
      word: word,
      translation: json['translation'] == null
          ? null
          : ExampleText.fromJson(json['translation']),
    );
  }

  final ExampleText sentence;
  final String before;
  final String word;
  final ExampleText? translation;

  String get after => sentence.text.substring(before.length + word.length);
}

/// What the word bank knows about a word.
@immutable
class WordInfo {
  const WordInfo({
    this.reading,
    this.plural,
    this.meaning,
    this.partOfSpeech,
    this.examples = const [],
  });

  factory WordInfo.fromJson(Object? value) {
    final json = _object(value);
    return WordInfo(
      reading: json['reading'] as String?,
      plural: json['plural'] as String?,
      meaning: json['meaning'] as String?,
      partOfSpeech: json['pos'] as String?,
      examples: [
        for (final example in json['examples'] as List)
          FlashcardExample.fromJson(example),
      ],
    );
  }

  final String? reading;
  final String? plural;
  final String? meaning;
  final String? partOfSpeech;
  final List<FlashcardExample> examples;
}

@immutable
class Flashcard {
  const Flashcard({
    required this.word,
    required this.language,
    this.phonetic,
    this.meaning,
    this.partOfSpeech,
    this.photoNoteId,
    this.box,
    this.info,
  });

  factory Flashcard.fromDictionary(Object? value, String language) {
    final info = WordInfo.fromJson(value);
    return Flashcard(
      word: _object(value)['word'] as String,
      language: language,
      phonetic: info.reading,
      meaning: info.meaning,
      partOfSpeech: info.partOfSpeech,
      info: info,
    );
  }

  /// Exactly the text the loudspeaker asks for, here and next to the photo, so
  /// that both find the same recording.
  final String word;
  final String language;
  final String? phonetic;
  final String? meaning;
  final String? partOfSpeech;

  /// The photo this word was found in, and where.
  final String? photoNoteId;
  final NormalizedBoundingBox? box;

  /// Comes with a dictionary card; asked for later for a photo word.
  final WordInfo? info;
}

String partOfSpeechLabel(String code) => switch (code.toLowerCase()) {
      'noun' => tr('Danh từ'),
      'verb' => tr('Động từ'),
      'adj' || 'adjective' => tr('Tính từ'),
      'adv' || 'adverb' => tr('Trạng từ'),
      _ => code,
    };

/// Where the cards of a round come from.
sealed class FlashcardSource {
  const FlashcardSource();
}

/// The words of one photo.
class PhotoFlashcards extends FlashcardSource {
  const PhotoFlashcards(this.photoNoteId);
  final String photoNoteId;

  @override
  bool operator ==(Object other) =>
      other is PhotoFlashcards && other.photoNoteId == photoNoteId;
  @override
  int get hashCode => photoNoteId.hashCode;
}

/// Words from all photos of this person, or only those of one [language].
class MyFlashcards extends FlashcardSource {
  const MyFlashcards([this.language]);
  final String? language;

  @override
  bool operator ==(Object other) =>
      other is MyFlashcards && other.language == language;
  @override
  int get hashCode => Object.hash(MyFlashcards, language);
}

/// The own words to practise today, see `wordsForToday`.
class TodayFlashcards extends FlashcardSource {
  const TodayFlashcards();
}

/// Words of the word bank.
class DictionaryFlashcards extends FlashcardSource {
  const DictionaryFlashcards(this.language, this.level);
  final String language;
  final ArenaLevel level;

  @override
  bool operator ==(Object other) =>
      other is DictionaryFlashcards &&
      other.language == language &&
      other.level == level;
  @override
  int get hashCode => Object.hash(language, level);
}

/// The words a teacher gave to a group.
class ReviewFlashcards extends FlashcardSource {
  const ReviewFlashcards(this.taskId);
  final String taskId;

  @override
  bool operator ==(Object other) =>
      other is ReviewFlashcards && other.taskId == taskId;
  @override
  int get hashCode => taskId.hashCode;
}

/// One round: a card that was not remembered comes back until it is.
class FlashcardRound {
  FlashcardRound(List<Flashcard> cards)
      : this._(cards, cards, const {}, cards.length);

  const FlashcardRound._(this.cards, this._queue, this._missed, this._turns);

  /// How many other cards come before a missed one returns.
  static const _comesBackAfter = 3;

  final List<Flashcard> cards;
  final List<Flashcard> _queue;
  final Set<Flashcard> _missed;
  final int _turns;

  bool get isFinished => _queue.isEmpty;
  Flashcard get current => _queue.first;
  int get remembered => cards.length - _queue.length;

  /// Different for every turn, also when the same card comes twice in a row.
  int get turn => _turns;

  /// The cards missed at least once, in the order of the round.
  List<Flashcard> get missed => cards.where(_missed.contains).toList();

  FlashcardRound answer({required bool known}) {
    final card = _queue.first;
    final rest = _queue.sublist(1);
    if (!known) {
      rest.insert(rest.length.clamp(0, _comesBackAfter), card);
    }
    return FlashcardRound._(
      cards,
      rest,
      known ? _missed : {..._missed, card},
      _turns + 1,
    );
  }
}
