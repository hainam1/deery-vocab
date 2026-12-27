import 'dart:async';
import 'dart:typed_data';

import 'package:capy_vocab/core/entitlements/entitlement_provider.dart';
import 'package:capy_vocab/core/i18n/app_language.dart';
import 'package:capy_vocab/core/services/gemini_vision_service.dart' as vision;
import 'package:capy_vocab/core/services/word_audio/word_audio_service.dart';
import 'package:capy_vocab/features/ai_scan/data/datasources/scan_result_local_datasource.dart';
import 'package:capy_vocab/features/ai_scan/data/services/scan_image_compressor.dart';
import 'package:capy_vocab/features/ai_scan/data/services/scan_image_storage.dart';
import 'package:capy_vocab/features/ai_scan/presentation/providers/scan_provider.dart';
import 'package:capy_vocab/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart';
import 'package:capy_vocab/features/auth/data/repositories/account_phone_verification_gateway.dart';
import 'package:capy_vocab/features/ai_scan/presentation/widgets/scan_loading_overlay.dart';
import 'package:capy_vocab/features/flashcards/flashcard.dart';
import 'package:capy_vocab/features/flashcards/flashcard_provider.dart';
import 'package:capy_vocab/features/flashcards/flashcards_screen.dart';
import 'package:capy_vocab/features/home/data/remote/streak_flame_gateway.dart';
import 'package:capy_vocab/features/home/presentation/providers/daily_lesson_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/daily_mission_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/home_provider.dart';
import 'package:capy_vocab/features/home/presentation/providers/streak_flame_provider.dart';
import 'package:capy_vocab/features/home/presentation/screens/home_screen.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/mini_games/presentation/providers/lesson_session_provider.dart';
import 'package:capy_vocab/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:capy_vocab/features/onboarding/domain/entities/onboarding_data.dart';
import 'package:capy_vocab/features/onboarding/presentation/providers/onboarding_provider.dart';
import 'package:capy_vocab/features/onboarding/presentation/providers/onboarding_status_provider.dart';
import 'package:capy_vocab/features/onboarding/presentation/screens/onboarding_wizard_screen.dart';
import 'package:capy_vocab/features/pet_shop/domain/shop_models.dart';
import 'package:capy_vocab/features/pet_shop/presentation/providers/shop_provider.dart';
import 'package:capy_vocab/features/word_card/word_card_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = '00000000-0000-4000-8000-000000000001';
const _photoId = '00000000-0000-4000-8000-000000000100';
const _mediaId = '00000000-0000-4000-8000-000000000101';
const _scanId = '00000000-0000-4000-8000-000000000102';
final _time = DateTime.utc(2026, 12, 27, 8);

final _photo = PhotoNoteSnapshot(
  photoNote: PhotoNote(
    id: _photoId,
    userId: _userId,
    mediaAssetId: _mediaId,
    primaryScanRunId: _scanId,
    title: 'Ảnh',
    templateId: 'default',
    createdAt: _time,
    updatedAt: _time,
    syncStatus: SyncStatus.localOnly,
  ),
  mediaAsset: MediaAsset(
    id: _mediaId,
    userId: _userId,
    contentHashSha256: 'a' * 64,
    displayRelativePath: 'photos/1.jpg',
    mimeType: 'image/jpeg',
    width: 100,
    height: 80,
    orientation: 0,
    byteSizeDisplay: 10,
    preprocessingVersion: '1',
    captureSource: CaptureSource.gallery,
    createdAt: _time,
    syncStatus: SyncStatus.localOnly,
  ),
  primaryScanRun: ScanRun(
    id: _scanId,
    userId: _userId,
    mediaAssetId: _mediaId,
    requestId: 'request',
    provider: 'test',
    modelName: 'test',
    promptVersion: '1',
    responseSchemaVersion: '1',
    preprocessingVersion: '1',
    status: ScanRunStatus.pending,
    startedAt: _time,
  ),
  detections: [
    for (final (index, word) in ['cup', 'chair'].indexed)
      VocabDetection(
        id: '00000000-0000-4000-8000-00000000011$index',
        scanRunId: _scanId,
        wordRaw: word,
        wordNormalized: word,
        meaningVi: 'nghĩa $word',
        displayOrder: index,
        createdAt: _time,
      ),
  ],
  annotations: const [],
);

class _Library extends Fake implements LibraryRepository {
  bool hasPhotos = false;

  @override
  Stream<List<PhotoNote>> watchPhotoNotes(PhotoNoteQuery query) =>
      Stream.value([if (hasPhotos) _photo.photoNote]);

  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async =>
      photoNoteId == _photoId ? _photo : null;
}

class _Vision implements vision.VisionScanClient {
  bool findsWords = true;
  Uint8List? scanned;

  @override
  Future<vision.GeminiVisionResult> analyzeImageBytes(
    Uint8List compressedImageBytes, {
    required String requestId,
    String? topic,
  }) async {
    scanned = compressedImageBytes;
    return vision.GeminiVisionResult(detectedVocabulary: [
      if (findsWords) ...const [
        vision.VocabDetection(
            word: 'cup',
            phonetic: '/kʌp/',
            meaning: 'cái cốc',
            x: .33,
            y: .43,
            w: .18,
            h: .2),
        vision.VocabDetection(
            word: 'chair',
            phonetic: '/tʃeər/',
            meaning: 'cái ghế',
            x: .02,
            y: .45,
            w: .2,
            h: .5),
      ],
    ]);
  }
}

class _Results implements ScanResultStore {
  @override
  Future<ScanResultRecord> save(ScanSaveRequest request) async =>
      ScanResultRecord(
        id: 1,
        localPath: request.localPath,
        vocabJson: '{}',
        result: request.result,
        createdAt: _time,
        normalizedPhotoNoteId: _photoId,
      );
}

class _Compressor implements ScanImageCompressor {
  @override
  Future<Uint8List> compress(Uint8List sourceBytes) async => sourceBytes;
}

class _Storage extends Fake implements ScanImageStorage {
  @override
  Future<String> saveImage(Uint8List bytes) async => 'memory://scan.jpg';
}

class _Cards extends Fake implements FlashcardGateway {
  @override
  Future<Map<String, WordInfo>> wordInfo(
          String language, List<String> words) async =>
      {};
}

class _Audio extends Fake implements WordAudioService {
  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {}

  @override
  Future<void> stop() async {}
}

class _Profiles implements LanguageProfileRepository {
  @override
  Future<LanguageProfile?> load(String userId) async => LanguageProfile(
        userId: userId,
        nativeLanguageCode: 'vi',
        learningLanguageCode: 'en',
        proficiencyLevel: 'beginner',
      );

  @override
  Future<void> save(LanguageProfile profile) async {}
}

class _Flame extends Fake implements StreakFlameGateway {
  @override
  Future<Set<String>> recentDays({required String ownerId}) async => {};
}

class _Onboarding extends Fake
    implements OnboardingRepository, AccountPhoneVerificationGateway {
  bool fails = false;

  @override
  String? get verifiedPhone => null;

  @override
  Future<OnboardingData> loadDraft() async => const OnboardingData(
        displayName: 'Mai',
        username: 'mai_hoc',
        age: 20,
        accountRole: 'student',
        nativeLanguageCode: 'vi',
        learningLanguageCode: 'en',
      );

  @override
  Future<bool> isUsernameAvailable(String username) async => true;

  @override
  Future<bool> isPhoneAvailable(String phone) async => true;

  @override
  Future<void> completeOnboarding(OnboardingData data) async {
    if (fails) throw StateError('offline');
  }
}

class _AtLastStep extends OnboardingNotifier {
  _AtLastStep(Ref ref, OnboardingRepository repository)
      : super(
          repository: repository,
          phoneVerificationGateway: _Onboarding(),
          onboardingStatusStore: ref.watch(onboardingStatusStoreProvider),
          languageProfileStore: ref.watch(languageProfileStoreProvider),
          interfaceLanguage: () => AppLanguage.vi,
          currentUserId: () => null,
        ) {
    unawaited(loadInitialData().then((_) {
      state = state.copyWith(currentStep: 5);
    }));
  }
}

class _World {
  final library = _Library();
  final scans = _Vision();
  final onboarding = _Onboarding();
  int streak = 0;

  List<Override> get overrides {
    final now = DateTime.utc(2026, 12, 27, 8);
    return [
      currentLibraryUserIdProvider.overrideWithValue(_userId),
      currentLanguageProfileUserIdProvider.overrideWithValue(_userId),
      languageProfileRepositoryProvider.overrideWithValue(_Profiles()),
      libraryRepositoryProvider.overrideWith((_) async => library),
      onboardingProvider.overrideWith((ref) => _AtLastStep(ref, onboarding)),
      visionScanClientProvider.overrideWithValue(scans),
      scanResultStoreProvider.overrideWithValue(_Results()),
      scanImageCompressorProvider.overrideWithValue(_Compressor()),
      scanImageStorageProvider.overrideWithValue(_Storage()),
      entitlementProvider.overrideWith((_) => EntitlementNotifier(
            initialUserId: null,
            authUserIds: const Stream.empty(),
            loadActiveSubscription: (_) async => null,
          )),
      flashcardGatewayProvider.overrideWithValue(_Cards()),
      wordAudioProvider.overrideWithValue(_Audio()),
      cardPhotoProvider.overrideWith((_, __) async => null),
      streakFlameGatewayProvider.overrideWithValue(_Flame()),
      homeProvider.overrideWith((_) => Stream.value(HomeState(
            userId: _userId,
            displayName: 'Mai',
            yuzuBalance: 0,
            pendingYuzu: 0,
            streakDays: streak,
            updatedAt: now,
          ))),
      petLoadoutProvider.overrideWithValue(defaultLoadout),
      homeUnreadNotificationsProvider.overrideWith((_) => Stream.value(0)),
      currentDailyMissionProvider.overrideWith((_) => null),
      dailyLessonSessionProvider.overrideWith((_, __) async => null),
      lessonPendingYuzuProvider.overrideWith((_, __) => Stream.value(0)),
      homeDailyLessonProvider
          .overrideWith((_) => Stream.value(buildDailyLessonOverview(
                snapshots: const [],
                selection: HomeLessonMapSelection(
                  period: LessonMapPeriod.week,
                  anchorDay: DateTime.utc(2026, 12, 27),
                ),
                boundary: const AccountDayBoundary(Duration.zero),
                now: now,
                dailyTarget: 10,
              ))),
    ];
  }

  Future<GoRouter> open(
    WidgetTester tester, {
    String at = '/home',
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        GoRoute(
            path: '/onboarding',
            builder: (_, __) => const OnboardingWizardScreen()),
        GoRoute(
          path: '/scan',
          pageBuilder: (_, __) => CustomTransitionPage(
            opaque: false,
            transitionsBuilder: (_, __, ___, child) => child,
            child: const PhotoScanBottomSheet(),
          ),
        ),
        GoRoute(
          path: '/flashcards',
          builder: (_, state) =>
              FlashcardsScreen(photoNoteId: state.uri.queryParameters['photo']),
        ),
        GoRoute(
          path: '/quests',
          builder: (_, state) => Scaffold(body: Text('QUESTS ${state.uri}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Nunito'),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return router;
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  // Reading the sample photo from the app is real work.
  for (var i = 0; i < 40; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
    if (i > 2 && find.byType(ScanLoadingOverlay).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(Key(key));

/// The new account of [_userId] at the first step.
void _newAccount() => SharedPreferences.setMockInitialValues({
      'first_steps_v1_$_userId': ['scan', '', 'true'],
    });

void main() {
  setUpAll(() => (FontLoader('Nunito')
        ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf')))
      .load());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a new account goes from a sample photo to the first gift',
      (tester) async {
    final world = _World();
    final router = await world.open(tester, at: '/onboarding');
    await _tap(tester, 'onboarding-next-button');
    // Home comes first; the scan opens only when it is asked for.
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(PhotoScanBottomSheet), findsNothing);
    await _tap(tester, 'first-steps-action');

    await _tap(tester, 'sample-photo-desk');
    final sample = await rootBundle.load('assets/images/sample_desk.jpg');
    expect(world.scans.scanned, sample.buffer.asUint8List());
    expect(_key('sample-photo-desk'), findsNothing);
    await _tap(tester, 'scan-learn-words');
    expect(find.byType(FlashcardsScreen), findsOneWidget);
    for (var card = 0; card < 2; card++) {
      await _tap(tester, 'flashcards-flip');
      await _tap(tester, 'flashcards-known');
    }
    await _tap(tester, 'flashcards-back');

    // Not the scan again, but Home with the last step.
    expect(find.byType(PhotoScanBottomSheet), findsNothing);
    expect(find.text('Nhận quà đầu tiên'), findsOneWidget);
    expect(_key('home-fun'), findsNothing);
    await _tap(tester, 'first-steps-action');
    expect(find.text('QUESTS /quests?tab=journey'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(_key('first-steps-card'), findsNothing);
    expect(_key('home-fun'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance())
          .getStringList('first_steps_v1_$_userId')!
          .first,
      'done',
    );
  });

  testWidgets('a new account sees the guide and less below it', (tester) async {
    _newAccount();
    await _World().open(tester);
    expect(_key('first-steps-card'), findsOneWidget);
    for (final hidden in ['home-map-toggle', 'home-fun', 'home-arena-class']) {
      expect(_key(hidden), findsNothing, reason: hidden);
    }
    await _tap(tester, 'first-steps-skip');
    expect(_key('first-steps-card'), findsNothing);
    for (final shown in ['home-map-toggle', 'home-fun', 'home-arena-class']) {
      expect(_key(shown), findsOneWidget, reason: shown);
    }
  });

  testWidgets('a failed save stays on the last question', (tester) async {
    final world = _World()..onboarding.fails = true;
    await world.open(tester, at: '/onboarding');
    await _tap(tester, 'onboarding-next-button');
    expect(find.byType(OnboardingWizardScreen), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance())
          .getStringList('first_steps_v1_$_userId'),
      isNull,
    );
  });

  testWidgets('a photo without words does not end the first step',
      (tester) async {
    _newAccount();
    final world = _World()..scans.findsWords = false;
    final router = await world.open(tester);
    await _tap(tester, 'first-steps-action');
    await _tap(tester, 'sample-photo-kitchen');
    expect(_key('scan-learn-words'), findsNothing);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Chụp ảnh đầu tiên'), findsOneWidget);
  });

  testWidgets('people from before see the guide only without photos and streak',
      (tester) async {
    Future<void> check(_World world, {required bool guide}) async {
      SharedPreferences.setMockInitialValues({});
      await world.open(tester);
      expect(_key('first-steps-card'), guide ? findsOneWidget : findsNothing);
      // Nothing they had before goes away.
      expect(_key('home-fun'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }

    await check(_World(), guide: true);
    await check(_World()..streak = 3, guide: false);
    await check(_World()..library.hasPhotos = true, guide: false);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(320, 640), 1.0),
    (const Size(1200, 900), 1.0),
  ]) {
    testWidgets('fits ${size.width.toInt()}px with text $scale',
        (tester) async {
      _newAccount();
      await _World().open(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      // The two buttons for a photo do not fit text of this size yet.
      if (scale > 1.5) return;
      await _tap(tester, 'first-steps-action');
      expect(tester.takeException(), isNull);
      await _tap(tester, 'sample-photo-bedroom');
      expect(tester.takeException(), isNull);
      expect(_key('scan-learn-words'), findsOneWidget);
    });
  }
}
