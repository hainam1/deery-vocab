import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/domain/repositories/library_repository.dart';
import '../library/presentation/providers/library_provider.dart';

/// What a new person does next: one photo, its words, the first gift.
enum FirstStep { scan, learn, gift, done }

@immutable
class FirstSteps {
  const FirstSteps({
    required this.step,
    this.photoNoteId,
    this.isNewAccount = false,
  });

  final FirstStep step;

  /// The photo whose words are learned in [FirstStep.learn].
  final String? photoNoteId;

  /// Signed up on this device, so Home may start with less on it. Others keep
  /// everything they already had.
  final bool isNewAccount;

  bool get isDone => step == FirstStep.done;
}

/// Kept on this device for each account.
final firstStepsProvider =
    AsyncNotifierProvider<FirstStepsController, FirstSteps?>(
        FirstStepsController.new);

class FirstStepsController extends AsyncNotifier<FirstSteps?> {
  static String _key(String userId) => 'first_steps_v1_$userId';

  /// Null for people who used the app before and have photos.
  @override
  Future<FirstSteps?> build() async {
    final userId = ref.watch(currentLibraryUserIdProvider);
    if (userId == null) return null;
    final saved = _parse(
        (await SharedPreferences.getInstance()).getStringList(_key(userId)));
    if (saved != null) return saved;
    final library = await ref.read(libraryRepositoryProvider.future);
    final photos = await library
        .watchPhotoNotes(PhotoNoteQuery(userId: userId, limit: 1))
        .first;
    return photos.isEmpty ? const FirstSteps(step: FirstStep.scan) : null;
  }

  /// Called when a new account has finished signing up.
  Future<void> start() =>
      _set(const FirstSteps(step: FirstStep.scan, isNewAccount: true));

  Future<void> photoScanned(String photoNoteId) =>
      _advance(FirstStep.scan, FirstStep.learn, photoNoteId: photoNoteId);

  Future<void> wordsLearned() => _advance(FirstStep.learn, FirstStep.gift);

  Future<void> finish() async {
    final now = await _current();
    await _set(FirstSteps(
      step: FirstStep.done,
      isNewAccount: now?.isNewAccount ?? false,
    ));
  }

  Future<void> _advance(
    FirstStep from,
    FirstStep to, {
    String? photoNoteId,
  }) async {
    final now = await _current();
    if (now == null || now.step != from) return;
    await _set(FirstSteps(
      step: to,
      photoNoteId: photoNoteId ?? now.photoNoteId,
      isNewAccount: now.isNewAccount,
    ));
  }

  Future<FirstSteps?> _current() async {
    try {
      return await future;
    } catch (_) {
      // Signed out, or the album cannot be read: there is no guide then.
      return null;
    }
  }

  Future<void> _set(FirstSteps next) async {
    // A build that is still running would replace the new state.
    await _current();
    final String? userId;
    try {
      userId = ref.read(currentLibraryUserIdProvider);
    } catch (_) {
      return;
    }
    if (userId == null) return;
    state = AsyncData(next);
    try {
      await (await SharedPreferences.getInstance()).setStringList(
        _key(userId),
        [next.step.name, next.photoNoteId ?? '', '${next.isNewAccount}'],
      );
    } catch (error) {
      debugPrint('First steps not kept: ${error.runtimeType}');
    }
  }

  static FirstSteps? _parse(List<String>? saved) {
    if (saved == null || saved.length != 3) return null;
    final step = FirstStep.values.asNameMap()[saved[0]];
    if (step == null) return null;
    return FirstSteps(
      step: step,
      photoNoteId: saved[1].isEmpty ? null : saved[1],
      isNewAccount: saved[2] == 'true',
    );
  }
}
