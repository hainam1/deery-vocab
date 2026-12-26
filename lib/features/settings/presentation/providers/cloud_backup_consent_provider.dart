import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/random_uuid.dart';
import '../../../ai_scan/presentation/providers/scan_provider.dart';
import '../../../library/application/library_media_loader.dart';
import '../../../library/data/local/sqlite_library_store.dart';
import '../../../library/domain/entities/consent_event.dart';
import '../../../library/domain/entities/library_enums.dart';
import '../../../library/domain/entities/local_account.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/providers/library_sync_provider.dart';

export '../../../library/presentation/providers/library_provider.dart'
    show currentLibraryUserIdProvider;

/// Shown before the choice is made, here and in the Album.
const photoSyncExplanation =
    'Mọi ảnh, từ vựng và album của bạn, cả cũ lẫn mới, được lưu ở vùng riêng tư trên máy chủ và hiện trên mọi thiết bị bạn đăng nhập. Người dùng khác không xem được. Dữ liệu này không dùng để huấn luyện AI.';

/// v2: turning sync on covers every photo in the Album, old and new.
const cloudBackupPolicyVersion = 'privacy-v2';
const cloudBackupConsentSourceAction = 'settings_cloud_backup_toggle';
const accountPhotoSyncSourceAction = 'account_photo_sync';

final cloudBackupConsentProvider = StreamProvider.autoDispose<LocalAccount?>((
  ref,
) async* {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) {
    yield null;
    return;
  }

  final store = await ref.watch(libraryStoreProvider.future);
  yield* store.watchLocalAccount(userId: userId);
});

final cloudBackupConsentControllerProvider =
    FutureProvider.autoDispose<CloudBackupConsentController?>((ref) async {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) return null;

  return CloudBackupConsentController(
    userId: userId,
    store: await ref.watch(libraryStoreProvider.future),
    mediaLoader: ref.watch(libraryMediaLoaderProvider),
    idGenerator: createRandomUuidV4,
  );
});

typedef SetCloudBackupConsent = Future<void> Function(bool enabled);

final setCloudBackupConsentProvider =
    Provider.autoDispose<SetCloudBackupConsent>(
  (ref) => (enabled) async {
    final controller =
        await ref.read(cloudBackupConsentControllerProvider.future);
    if (controller == null) {
      throw StateError('Cloud backup requires an authenticated account');
    }
    await controller.setEnabled(enabled);
    if (enabled) await controller.backfillExistingPhotoNotes();
    try {
      await SupabaseService.client.from('user_settings').update(
          {'photo_sync_enabled': enabled}).eq('user_id', controller.userId);
    } catch (error) {
      // This device already follows the choice; others can still be set there.
      debugPrint('Account photo sync choice not saved (${error.runtimeType}).');
    }
  },
);

/// Turns sync on here when the account chose it on another device.
final followAccountPhotoSyncProvider =
    Provider<Future<void> Function(String userId)>(
  (ref) => (userId) async {
    final controller = CloudBackupConsentController(
      userId: userId,
      store: await ref.read(libraryStoreProvider.future),
      mediaLoader: ref.read(libraryMediaLoaderProvider),
      idGenerator: createRandomUuidV4,
    );
    await controller.followAccountChoice(() async {
      final row = await SupabaseService.client
          .from('user_settings')
          .select('photo_sync_enabled')
          .eq('user_id', userId)
          .maybeSingle();
      return row?['photo_sync_enabled'] == true;
    });
  },
);

/// Changes still waiting to reach the account; null while sync is off.
///
/// Not an `async*` body: watched from there, a change of the consent did not
/// restart the stream and the count never appeared.
final photoSyncPendingProvider = StreamProvider.autoDispose<int?>((ref) {
  final userId = ref.watch(currentLibraryUserIdProvider);
  final enabled = ref.watch(cloudBackupConsentProvider.select(
    (account) => account.valueOrNull?.cloudBackupEnabled == true,
  ));
  final store = ref.watch(libraryStoreProvider).valueOrNull;
  if (!librarySyncEnabled || userId == null || !enabled || store == null) {
    return Stream.value(null);
  }
  return store.watchOperationCount(userId: userId);
});

/// True while this device has never been asked about photo sync.
final photoSyncUndecidedProvider =
    StreamProvider.autoDispose<bool>((ref) async* {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (!librarySyncEnabled || userId == null) {
    yield false;
    return;
  }
  final store = await ref.watch(libraryStoreProvider.future);
  yield* store.watchConsentHistory(userId: userId).map((events) =>
      !events.any((event) => event.consentType == ConsentType.cloudBackup));
});

typedef CloudBackupBackfillResult = ({
  int queuedCount,
  int missingMediaCount,
});
typedef BackfillExistingPhotoNotes = Future<CloudBackupBackfillResult>
    Function();

final backfillExistingPhotoNotesProvider =
    Provider.autoDispose<BackfillExistingPhotoNotes>(
  (ref) => () async {
    final controller =
        await ref.read(cloudBackupConsentControllerProvider.future);
    if (controller == null) {
      throw StateError(
          'Cloud backup backfill requires an authenticated account');
    }
    return controller.backfillExistingPhotoNotes();
  },
);

final class CloudBackupConsentController {
  CloudBackupConsentController({
    required this.userId,
    required SqliteLibraryStore store,
    required LibraryMediaLoader mediaLoader,
    required String Function() idGenerator,
    DateTime Function()? clock,
  })  : _store = store,
        _mediaLoader = mediaLoader,
        _idGenerator = idGenerator,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final String userId;
  final SqliteLibraryStore _store;
  final LibraryMediaLoader _mediaLoader;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  /// Follows [readAccountChoice] unless this device already made its own
  /// choice, so turning sync off here is never undone by another device.
  Future<void> followAccountChoice(
    Future<bool> Function() readAccountChoice,
  ) async {
    final history = await _store.watchConsentHistory(userId: userId).first;
    if (history.any((event) => event.consentType == ConsentType.cloudBackup)) {
      return;
    }
    if (!await readAccountChoice()) return;
    await setEnabled(true, sourceAction: accountPhotoSyncSourceAction);
    await backfillExistingPhotoNotes();
  }

  Future<void> setEnabled(
    bool enabled, {
    String sourceAction = cloudBackupConsentSourceAction,
  }) async {
    var account = await _store.watchLocalAccount(userId: userId).first;
    if (account == null) {
      final now = _clock().toUtc();
      await _store.ensureLocalAccount(
        LocalAccount(
          userId: userId,
          accountState: AccountState.active,
          cloudBackupEnabled: false,
          localPersonalizationEnabled: false,
          federatedContributionEnabled: false,
          lastAuthenticatedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      account = await _store.watchLocalAccount(userId: userId).first;
    }

    if (account == null) {
      throw StateError('Could not bootstrap the local account');
    }
    if (account.cloudBackupEnabled == enabled) return;

    await _store.recordChange(
      ConsentEvent(
        id: _idGenerator(),
        userId: userId,
        consentType: ConsentType.cloudBackup,
        oldValue: account.cloudBackupEnabled,
        newValue: enabled,
        policyVersion: cloudBackupPolicyVersion,
        sourceAction: sourceAction,
        enforcementState: ConsentEnforcementState.applied,
        occurredAt: _clock().toUtc(),
      ),
    );
  }

  Future<CloudBackupBackfillResult> backfillExistingPhotoNotes() async {
    final account = await _store.watchLocalAccount(userId: userId).first;
    if (account?.cloudBackupEnabled != true) {
      throw StateError('Cloud backup consent is required for backfill');
    }

    final candidates = await _store.getCloudBackfillCandidates(userId: userId);
    final availableNoteIds = <String>[];
    var missingMediaCount = 0;
    for (final candidate in candidates) {
      if (!candidate.requiresMediaUpload) {
        availableNoteIds.add(candidate.photoNoteId);
        continue;
      }
      try {
        for (final path in candidate.requiredRelativePaths) {
          await _mediaLoader.sizeBytes(path);
        }
        availableNoteIds.add(candidate.photoNoteId);
      } on LibraryMediaLoadException {
        missingMediaCount++;
      }
    }
    final queuedCount = await _store.enqueueCloudBackfill(
      userId: userId,
      photoNoteIds: availableNoteIds,
    );
    return (
      queuedCount: queuedCount,
      missingMediaCount: missingMediaCount,
    );
  }
}
