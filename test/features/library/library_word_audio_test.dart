import 'dart:async';
import 'dart:io';

import 'package:capy_vocab/core/services/word_audio/word_audio_preparer.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/features/library/application/library_spoken_words.dart';
import 'package:capy_vocab/features/library/data/local/library_database.dart';
import 'package:capy_vocab/features/library/data/local/sqlite_library_store.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/library/presentation/widgets/library_word_audio_runtime.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _me = '10000000-0000-0000-0000-000000000001';
const _other = '10000000-0000-0000-0000-000000000002';
final _sha = 'a' * 64;
final _start = DateTime.utc(2026, 12, 1);

String _id(int kind, int photo, [int word = 0]) =>
    '$kind${'0' * 7}-0000-0000-${word.toString().padLeft(4, '0')}-'
    '${photo.toString().padLeft(12, '0')}';

/// Photo number [photo]; a higher number was taken later. [corrected] gives
/// words by their place on the photo; without a word only the meaning changed.
PhotoNoteSnapshot _photo(
  int photo,
  List<String> words, {
  String userId = _me,
  String? example,
  int? hour,
  Map<int, List<(String?, bool deleted)>> corrected = const {},
  Map<String, Object?> response = const {'words': []},
}) {
  final time = _start.add(Duration(hours: hour ?? photo));
  return PhotoNoteSnapshot(
    photoNote: PhotoNote(
      id: _id(1, photo),
      userId: userId,
      mediaAssetId: _id(2, photo),
      primaryScanRunId: _id(3, photo),
      title: 'Photo',
      templateId: 'standard',
      createdAt: time,
      updatedAt: time,
      syncStatus: SyncStatus.localOnly,
    ),
    mediaAsset: MediaAsset(
      id: _id(2, photo),
      userId: userId,
      contentHashSha256: _sha,
      displayRelativePath: 'capy_scans/$photo.jpg',
      mimeType: 'image/jpeg',
      width: 10,
      height: 10,
      orientation: 0,
      byteSizeDisplay: 10,
      preprocessingVersion: 'v1',
      captureSource: CaptureSource.camera,
      capturedAt: time,
      createdAt: time,
      syncStatus: SyncStatus.localOnly,
    ),
    primaryScanRun: ScanRun(
      id: _id(3, photo),
      userId: userId,
      mediaAssetId: _id(2, photo),
      requestId: 'request-$photo',
      provider: 'google_gemini',
      modelName: 'model',
      promptVersion: 'v1',
      responseSchemaVersion: 'v1',
      preprocessingVersion: 'v1',
      rawResponseJson: response,
      responseHashSha256: _sha,
      status: ScanRunStatus.succeeded,
      startedAt: time,
      completedAt: time,
    ),
    detections: [
      for (final (index, word) in words.indexed)
        VocabDetection(
          id: _id(4, photo, index),
          scanRunId: _id(3, photo),
          wordRaw: word,
          wordNormalized: word.toLowerCase(),
          exampleEn: example,
          displayOrder: index,
          createdAt: time,
        ),
    ],
    annotations: [
      for (final MapEntry(key: place, value: versions) in corrected.entries)
        for (final (index, (word, deleted)) in versions.indexed)
          VocabAnnotation(
            id: _id(5 + index, photo, place),
            userId: userId,
            detectionId: _id(4, photo, place),
            source: AnnotationSource.userCorrected,
            qualityStatus: AnnotationQualityStatus.values.first,
            correctedWord: word,
            correctedMeaningVi: 'nghĩa',
            revision: index + 1,
            createdAt: time,
            updatedAt: time,
            deletedAt: deleted ? time : null,
          ),
    ],
  );
}

/// How the words were read before: every photo on its own.
Future<List<SpokenWord>> _photoByPhoto(
    LibraryRepository library, String learning) async {
  final words = <SpokenWord>{};
  final photos = await library
      .watchPhotoNotes(PhotoNoteQuery(userId: _me, limit: 500))
      .first;
  for (final photo in photos) {
    final snapshot = (await library.getPhotoNoteSnapshot(
        userId: _me, photoNoteId: photo.id))!;
    final language = photoWordLanguage(snapshot, learning: learning);
    for (final word in snapshot.detections) {
      final latest = snapshot.annotationsByDetectionId[word.id]
          ?.where((item) => item.deletedAt == null)
          .lastOrNull;
      words.add(
          (language: language, text: latest?.correctedWord ?? word.wordRaw));
    }
  }
  return words.toList();
}

class _CountingDatabase implements Database {
  _CountingDatabase(this._database);

  final Database _database;
  int queries = 0;

  @override
  Future<List<Map<String, Object?>>> rawQuery(String sql,
      [List<Object?>? arguments]) {
    queries++;
    return _database.rawQuery(sql, arguments);
  }

  @override
  Future<List<Map<String, Object?>>> query(String table,
      {bool? distinct,
      List<String>? columns,
      String? where,
      List<Object?>? whereArgs,
      String? groupBy,
      String? having,
      String? orderBy,
      int? limit,
      int? offset}) {
    queries++;
    return _database.query(table,
        columns: columns,
        where: where,
        whereArgs: whereArgs,
        orderBy: orderBy,
        limit: limit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Database> _openDatabase() async {
  sqfliteFfiInit();
  final folder = await Directory.systemTemp.createTemp('spoken_words_');
  final file = LibraryDatabase(
    factory: databaseFactoryFfi,
    path: '${folder.path}${Platform.pathSeparator}library.db',
  );
  addTearDown(() async {
    await file.close();
    await folder.delete(recursive: true);
  });
  return file.open();
}

Future<SqliteLibraryStore> _storeWithAccounts(Database database) async {
  var next = 0;
  final store = SqliteLibraryStore(
    database: database,
    idGenerator: () => _id(9, ++next),
  );
  addTearDown(store.dispose);
  for (final userId in [_me, _other]) {
    await store.saveLocalAccount(LocalAccount(
      userId: userId,
      accountState: AccountState.active,
      cloudBackupEnabled: false,
      localPersonalizationEnabled: false,
      federatedContributionEnabled: false,
      lastAuthenticatedAt: _start,
      createdAt: _start,
      updatedAt: _start,
    ));
  }
  return store;
}

class _FakePreparer implements WordAudioPreparer {
  final calls = <String>[];

  @override
  Future<void> prepare(String userId, Iterable<SpokenWord> words) async {
    final list = [for (final word in words) '${word.language}:${word.text}'];
    calls.add('${userId == _me ? 'me' : 'other'} $list');
  }

  @override
  void stop() => calls.add('stop');
}

class _FakeLibrary implements LibraryRepository {
  final photos = <PhotoNoteSnapshot>[];
  final changes = StreamController<void>.broadcast();

  void change([PhotoNoteSnapshot? photo]) {
    if (photo != null) photos.insert(0, photo);
    changes.add(null);
  }

  @override
  Stream<List<PhotoNote>> watchPhotoNotes(PhotoNoteQuery query) async* {
    List<PhotoNote> mine() => [
          for (final photo in photos)
            if (photo.photoNote.userId == query.userId) photo.photoNote,
        ];
    yield mine();
    await for (final _ in changes.stream) {
      yield mine();
    }
  }

  int reads = 0;

  @override
  Future<List<PhotoWord>> getPhotoWords({required String userId}) async {
    reads++;
    return [
      for (final photo in photos)
        if (photo.photoNote.userId == userId)
          for (final word in photo.detections)
            (
              photoNoteId: photo.photoNote.id,
              wordRaw: word.wordRaw,
              exampleEn: word.exampleEn,
              phonetic: null,
              meaningVi: null,
              partOfSpeech: null,
              correctedWord: photo
                  .annotationsByDetectionId[word.id]?.lastOrNull?.correctedWord,
              correctedPhonetic: null,
              correctedMeaningVi: null,
              inLesson: word.boundingBox != null,
            ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profiles implements LanguageProfileRepository {
  final arrived = Completer<void>();

  @override
  Future<LanguageProfile?> load(String userId) async {
    await arrived.future;
    return LanguageProfile(
      userId: userId,
      nativeLanguageCode: 'vi',
      learningLanguageCode: userId == _me ? 'de' : 'fr',
      proficiencyLevel: 'beginner',
    );
  }

  @override
  Future<void> save(LanguageProfile profile) async {}
}

void main() {
  test('reads the topics that scans gave, of the own photos that are left',
      () async {
    final store = await _storeWithAccounts(await _openDatabase());
    Map<String, Object?> response(Object? topic) => {
          'words': [
            {'word': 'beef', 'topic': topic},
            {'word': 'spoon'},
            'broken',
          ],
        };
    for (final photo in [
      _photo(1, ['beef', 'spoon'], response: response('food')),
      _photo(2, ['beef']),
      _photo(3, ['beef'], response: response(null)),
      _photo(4, ['beef'], response: response('food')),
      _photo(5, ['beef'], userId: _other, response: response('food')),
    ]) {
      await store.saveCapturedPhotoNote(photo);
    }
    await store.movePhotoNotesToTrash(
      userId: _me,
      photoNoteIds: [_id(1, 4)],
      deletedAt: _start.add(const Duration(days: 9)),
    );
    expect(await store.getScannedTopics(userId: _me), {
      _id(1, 1): {'beef': 'food'},
      _id(1, 3): <String, String>{},
    });
  });

  test('gives the same words as reading every photo on its own', () async {
    final store = await _storeWithAccounts(await _openDatabase());
    for (final photo in [
      _photo(1, [
        'der Hund',
        'Katze',
        'Lampe',
        'Tisch'
      ], corrected: {
        1: [('die Katzen', false), ('die Katze', false)],
        2: [('die Leuchte', false), ('das Licht', true)],
        3: [('Tische', false), (null, false)],
      }),
      _photo(2, ['lampe'], example: 'La lampe est sur la table'),
      _photo(3, ['das Geheimnis']),
      _photo(4, []),
      // At the same moment: in the order of their ids.
      _photo(6, ['das Brot'], hour: 5),
      _photo(5, ['die Maus', 'der Hund'], hour: 5),
      _photo(7, ['le secret'], userId: _other),
    ]) {
      await store.saveCapturedPhotoNote(photo);
    }
    await store.movePhotoNotesToTrash(
      userId: _me,
      photoNoteIds: [_id(1, 3)],
      deletedAt: _start.add(const Duration(days: 9)),
    );

    final words = await librarySpokenWords(store, userId: _me, learning: 'de');
    expect(words, [
      (language: 'de', text: 'die Maus'),
      (language: 'de', text: 'der Hund'),
      (language: 'de', text: 'das Brot'),
      (language: 'fr', text: 'lampe'),
      (language: 'de', text: 'die Katze'),
      (language: 'de', text: 'die Leuchte'),
      (language: 'de', text: 'Tisch'),
    ]);
    expect(words, await _photoByPhoto(store, 'de'));

    // The list of all words takes the meaning of the same, latest correction.
    final rows = await store.getPhotoWords(userId: _me);
    // These objects have no place in the photo.
    expect(rows.map((row) => row.inLesson), everyElement(isFalse));
    expect(
      [
        for (final row in rows)
          if (row.photoNoteId == _id(1, 1))
            (row.wordRaw, row.correctedWord, row.correctedMeaningVi),
      ],
      [
        ('der Hund', null, null),
        ('Katze', 'die Katze', 'nghĩa'),
        ('Lampe', 'die Leuchte', 'nghĩa'),
        ('Tisch', null, 'nghĩa'),
      ],
    );
    expect(await librarySpokenWords(store, userId: _other, learning: 'de'),
        [(language: 'fr', text: 'le secret')]);
  });

  test('one query reads the words of 100 photos', () async {
    final database = _CountingDatabase(await _openDatabase());
    final writer = await _storeWithAccounts(database._database);
    for (var photo = 1; photo <= 100; photo++) {
      await writer.saveCapturedPhotoNote(_photo(photo, ['das Wort $photo']));
    }
    final store =
        SqliteLibraryStore(database: database, idGenerator: () => _id(8, 1));
    addTearDown(store.dispose);

    final before = await _photoByPhoto(store, 'de');
    expect(database.queries, 501);
    database.queries = 0;
    expect(
        await librarySpokenWords(store, userId: _me, learning: 'de'), before);
    expect(before, hasLength(100));
    expect(database.queries, 1);
  });

  testWidgets('follows the account, its language and its library',
      (tester) async {
    final account = StateProvider<String?>((ref) => null);
    final library = _FakeLibrary();
    final preparer = _FakePreparer();
    final profiles = _Profiles();
    addTearDown(library.changes.close);
    library.photos
      ..add(_photo(1, [
        'Hund'
      ], corrected: {
        0: [('Katze', false)],
      }))
      ..add(_photo(2, ['chien'], userId: _other));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentLanguageProfileUserIdProvider
            .overrideWith((ref) => ref.watch(account)),
        languageProfileRepositoryProvider.overrideWithValue(profiles),
        libraryRepositoryProvider.overrideWith((ref) => library),
        wordAudioPreparerProvider.overrideWithValue(preparer),
      ],
      child: const LibraryWordAudioRuntime(child: SizedBox()),
    ));
    final container = ProviderScope.containerOf(
        tester.element(find.byType(LibraryWordAudioRuntime)));
    void signIn(String? userId) =>
        container.read(account.notifier).state = userId;
    Future<List<String>> after(Duration time) async {
      preparer.calls.clear();
      // The account, then its profile, then its library.
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      await tester.pump(time);
      await tester.pump();
      return [...preparer.calls];
    }

    signIn(_me);
    expect(await after(const Duration(minutes: 1)), isEmpty,
        reason: 'the language is not known yet');
    profiles.arrived.complete();
    await tester.pump();
    expect(await after(const Duration(seconds: 6)), isNot(contains('me')));
    expect(await after(const Duration(seconds: 3)), ['me [de:Katze]']);

    // A scan, or a photo from another device: several changes, one look.
    library
      ..change(_photo(3, ['Maus']))
      ..change();
    expect(await after(const Duration(seconds: 3)), ['me [de:Maus, de:Katze]']);

    // Back in the app: goes on with the same words without reading them again.
    final reads = library.reads;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await after(const Duration(seconds: 3)), ['me [de:Maus, de:Katze]']);
    expect(library.reads, reads);

    signIn(_other);
    expect(await after(const Duration(seconds: 9)),
        ['stop', 'stop', 'other [fr:chien]']);
    library.change();
    signIn(null);
    expect(await after(const Duration(minutes: 1)), ['stop']);
  });
}
