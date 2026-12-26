import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/word_audio/word_audio_preparer.dart';
import '../../../language_profile/presentation/language_profile_provider.dart';
import '../../application/library_spoken_words.dart';
import '../../domain/library_domain.dart';
import '../providers/library_provider.dart';

/// The signed-in account and the language it learns. Without the language a
/// word could be prepared in another one than the loudspeaker asks for.
final _learnerProvider = Provider<({String userId, String learning})?>((ref) {
  final userId = ref.watch(currentLanguageProfileUserIdProvider);
  final profile =
      ref.watch(languageProfileProvider.select((state) => state.profile));
  if (userId == null || profile == null || profile.userId != userId) {
    return null;
  }
  return (userId: userId, learning: profile.learningLanguageCode);
});

/// Prepares the spoken words of the library in the background: after the start
/// of the app and whenever the library changes, so also after a new photo, a
/// corrected word or a photo that came from another device.
class LibraryWordAudioRuntime extends ConsumerStatefulWidget {
  const LibraryWordAudioRuntime({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LibraryWordAudioRuntime> createState() =>
      _LibraryWordAudioRuntimeState();
}

class _LibraryWordAudioRuntimeState
    extends ConsumerState<LibraryWordAudioRuntime> with WidgetsBindingObserver {
  /// The start of the app has more important things to load.
  static const _startDelay = Duration(seconds: 8);

  /// One saved or synchronised photo changes the library several times.
  static const _changeDelay = Duration(seconds: 2);

  late final WordAudioPreparer _preparer;
  StreamSubscription<List<PhotoNote>>? _changes;
  Timer? _timer;
  ({String userId, String learning})? _learner;

  /// Kept until the library changes, so coming back to the app reads nothing.
  Future<List<SpokenWord>>? _words;

  @override
  void initState() {
    super.initState();
    _preparer = ref.read(wordAudioPreparerProvider);
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(_learnerProvider, (_, learner) => _follow(learner),
        fireImmediately: true);
  }

  Future<void> _follow(({String userId, String learning})? learner) async {
    if (learner == _learner) return;
    _learner = learner;
    _words = null;
    _timer?.cancel();
    unawaited(_changes?.cancel());
    _changes = null;
    _preparer.stop();
    if (learner == null) return;
    try {
      final library = await ref.read(libraryRepositoryProvider.future);
      if (!mounted || learner != _learner) return;
      var delay = _startDelay;
      _changes = library
          .watchPhotoNotes(PhotoNoteQuery(userId: learner.userId, limit: 1))
          .listen(
        (_) {
          _words = null;
          _prepareAfter(delay);
          delay = _changeDelay;
        },
        onError: (Object error) =>
            debugPrint('Word audio cannot follow the library: $error'),
      );
    } catch (error) {
      debugPrint('Word audio cannot read the library: $error');
    }
  }

  void _prepareAfter(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_prepare()));
  }

  Future<void> _prepare() async {
    final learner = _learner;
    if (learner == null) return;
    try {
      final library = await ref.read(libraryRepositoryProvider.future);
      if (!mounted || learner != _learner) return;
      final words = await (_words ??= librarySpokenWords(library,
          userId: learner.userId, learning: learner.learning));
      if (!mounted || learner != _learner) return;
      await _preparer.prepare(learner.userId, words);
    } catch (error) {
      _words = null;
      debugPrint('Word audio cannot collect the words: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Goes on after a lost connection or on the next day.
    if (state == AppLifecycleState.resumed) _prepareAfter(_changeDelay);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_changes?.cancel());
    _preparer.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
