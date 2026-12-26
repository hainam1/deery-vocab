import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import '../../application/library_device_storage_cleaner.dart';
import '../../data/local/library_managed_media_purger_factory.dart';
import '../../data/local/library_media_loader_factory.dart';
import 'library_provider.dart';

typedef CleanDevicePhotos = Future<LibraryDeviceStorageCleanup> Function();

/// Removes this account's pictures from the device when the cloud holds them.
final cleanDevicePhotosProvider = Provider<CleanDevicePhotos>((ref) {
  return () async {
    final userId = ref.read(currentLibraryUserIdProvider);
    final purger = createLibraryManagedMediaPurger();
    if (userId == null || purger == null) {
      throw StateError('Device pictures cannot be removed here.');
    }
    final repository = await ref.read(libraryRepositoryProvider.future);
    final bucket = SupabaseService.client.storage.from('photo_notes');
    try {
      return await LibraryDeviceStorageCleaner(
        // The plain local loader: measuring must not download anything.
        localMedia: createLibraryMediaLoader(),
        purger: purger,
        existsInCloud: bucket.exists,
      ).clean(await repository.getStorageMediaAssets(userId: userId));
    } finally {
      ref.invalidate(libraryStorageSummaryProvider);
    }
  };
});
