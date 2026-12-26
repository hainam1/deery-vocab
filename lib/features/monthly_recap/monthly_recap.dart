import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../library/presentation/providers/library_provider.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import '../word_card/word_card_screen.dart' show cardWords;

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid recap data');
}

typedef RecapRival = ({String name, String? avatarUrl, int lost, int won});

@immutable
class MonthlyRecap {
  const MonthlyRecap({
    required this.words,
    required this.lessons,
    required this.studyDays,
    required this.bestDay,
    required this.wins,
    required this.losses,
    required this.rival,
    required this.coins,
    required this.hunts,
  });

  factory MonthlyRecap.fromJson(Object? value) {
    final json = _object(value);
    return MonthlyRecap(
      words: json['words'] as int,
      lessons: json['lessons'] as int,
      studyDays: json['study_days'] as int,
      bestDay: json['best_day'] == null
          ? null
          : (
              day: DateTime.parse(_object(json['best_day'])['day'] as String),
              words: _object(json['best_day'])['words'] as int,
            ),
      wins: json['wins'] as int,
      losses: json['losses'] as int,
      rival: json['rival'] == null
          ? null
          : (
              name: _object(json['rival'])['name'] as String,
              avatarUrl: _object(json['rival'])['avatar_url'] as String?,
              lost: _object(json['rival'])['lost'] as int,
              won: _object(json['rival'])['won'] as int,
            ),
      coins: json['coins'] as int,
      hunts: json['hunts'] as int,
    );
  }

  final int words;
  final int lessons;
  final int studyDays;
  final ({DateTime day, int words})? bestDay;

  /// Matches against friends; practice does not count.
  final int wins;
  final int losses;

  /// The friend who won most often against this person.
  final RecapRival? rival;
  final int coins;
  final int hunts;

  bool get isEmpty =>
      words == 0 && wins + losses == 0 && hunts == 0 && coins == 0;
}

/// The month to open with: the finished one during the first week of the next.
DateTime recapMonth(DateTime now) =>
    DateTime(now.year, now.day <= 7 ? now.month - 1 : now.month);

typedef RecapLoader = Future<MonthlyRecap> Function(DateTime month);

final recapLoaderProvider = Provider<RecapLoader>(
  (_) => (month) async => MonthlyRecap.fromJson(
        await SupabaseService.client.rpc('get_monthly_recap', params: {
          'p_month': '${month.year.toString().padLeft(4, '0')}'
              '-${month.month.toString().padLeft(2, '0')}-01',
        }),
      ),
);

final monthlyRecapProvider = FutureProvider.autoDispose
    .family<MonthlyRecap, DateTime>((ref, month) async {
  if (ref.watch(shopOwnerProvider) == null) {
    throw StateError('Authentication required');
  }
  return ref.watch(recapLoaderProvider)(month);
});

/// The thing somebody photographed most, counted on the device itself.
typedef RecapThing = ({
  String word,
  String meaning,
  int photos,
  int allPhotos,
  ui.Image? picture,
});

/// One vote per photo and word; the earlier word wins a tie.
({String word, String meaning, int photos, String photoId})? mostPhotographed(
  Iterable<({String photoId, String word, String meaning})> words,
) {
  final photos = <String, Set<String>>{};
  final first = <String, ({String word, String meaning})>{};
  for (final entry in words) {
    final key = entry.word.trim().toLowerCase();
    if (key.isEmpty) continue;
    photos.putIfAbsent(key, () => {}).add(entry.photoId);
    first.putIfAbsent(key, () => (word: entry.word, meaning: entry.meaning));
  }
  String? best;
  for (final key in photos.keys) {
    if (best == null || photos[key]!.length > photos[best]!.length) best = key;
  }
  return best == null
      ? null
      : (
          word: first[best]!.word,
          meaning: first[best]!.meaning,
          photos: photos[best]!.length,
          photoId: photos[best]!.last,
        );
}

/// Null when the album has nothing from this month.
final recapThingProvider = FutureProvider.autoDispose
    .family<RecapThing?, DateTime>((ref, month) async {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) return null;
  final notes = await ref.watch(
    libraryPhotoNotesByCapturedRangeProvider((
      fromInclusive: month.toUtc(),
      toExclusive: DateTime(month.year, month.month + 1).toUtc(),
    )).future,
  );
  final repository = await ref.watch(libraryRepositoryProvider.future);
  final paths = <String, String>{};
  final words = <({String photoId, String word, String meaning})>[];
  // Newest first in the list, so the picture shown is the newest one.
  for (final note in notes.reversed) {
    final snapshot = await repository.getPhotoNoteSnapshot(
      userId: userId,
      photoNoteId: note.id,
    );
    if (snapshot == null) continue;
    paths[note.id] = snapshot.mediaAsset.displayRelativePath;
    for (final word in cardWords(snapshot)) {
      words.add(
          (photoId: note.id, word: word.word, meaning: word.meaning ?? ''));
    }
  }
  final best = mostPhotographed(words);
  if (best == null) return null;
  ui.Image? picture;
  try {
    final Uint8List bytes = await ref.watch(
      libraryMediaBytesProvider(paths[best.photoId]!).future,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    picture = (await codec.getNextFrame()).image;
    codec.dispose();
    ref.onDispose(picture.dispose);
  } on Object catch (error) {
    // The words still count when the picture is on another device.
    debugPrint('Recap picture unavailable (${error.runtimeType}).');
  }
  return (
    word: best.word,
    meaning: best.meaning,
    photos: best.photos,
    allPhotos: notes.length,
    picture: picture,
  );
});
