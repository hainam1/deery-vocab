import '../../../core/services/word_audio/word_audio_preparer.dart';
import '../../../core/services/word_audio/word_language.dart';
import '../domain/library_domain.dart';

/// The language of all words of a photo together: one word alone says little.
String photoWordLanguage(PhotoNoteSnapshot photo, {String? learning}) =>
    _photoLanguage(
      photo.detections.map((item) => (item.wordRaw, item.exampleEn)),
      learning,
    );

/// The same for the words of one photo as the album lists them.
String photoWordsLanguage(Iterable<PhotoWord> words, {String? learning}) =>
    _photoLanguage(
      words.map((word) => (word.wordRaw, word.exampleEn)),
      learning,
    );

String _photoLanguage(
  Iterable<(String word, String? example)> words,
  String? learning,
) =>
    wordLanguage(
      [
        for (final (word, example) in words) ...[word, example ?? ''],
      ],
      learning: learning,
    );

/// All words of the photos that are not deleted, the newest photo first, as
/// their loudspeakers read them. Keep in step with the photo's page: another
/// spelling or language is another recording.
Future<List<SpokenWord>> librarySpokenWords(
  LibraryRepository library, {
  required String userId,
  required String learning,
}) async {
  final photos = <String, List<PhotoWord>>{};
  for (final word in await library.getPhotoWords(userId: userId)) {
    photos.putIfAbsent(word.photoNoteId, () => []).add(word);
  }
  final words = <SpokenWord>{};
  for (final (index, photo) in photos.values.indexed) {
    // In small parts: this must not hold up what is on the screen.
    if (index > 0 && index % 20 == 0) await Future<void>.delayed(Duration.zero);
    final language = photoWordsLanguage(photo, learning: learning);
    for (final word in photo) {
      words.add((language: language, text: word.correctedWord ?? word.wordRaw));
    }
  }
  return words.toList();
}
