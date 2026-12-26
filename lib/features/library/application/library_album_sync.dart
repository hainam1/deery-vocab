import '../domain/entities/album_models.dart';

typedef LibraryAlbumState = ({
  List<Album> albums,
  List<AlbumPhotoNote> memberships,
});

abstract interface class LibraryAlbumCloud {
  Future<LibraryAlbumState> load(String userId);

  Future<void> save(String userId, LibraryAlbumState changed);
}

abstract interface class LibraryAlbumMergeStore {
  /// Writes what is newer in [cloud] and returns what is newer on this device.
  Future<LibraryAlbumState> mergeAlbumState({
    required String userId,
    required LibraryAlbumState cloud,
  });
}

/// Albums are few and small, so both sides are compared whole and the newest
/// version of each row wins. Running it again with no change writes nothing.
Future<void> syncLibraryAlbums({
  required String userId,
  required LibraryAlbumMergeStore local,
  required LibraryAlbumCloud cloud,
}) async {
  final changed = await local.mergeAlbumState(
    userId: userId,
    cloud: await cloud.load(userId),
  );
  if (changed.albums.isEmpty && changed.memberships.isEmpty) return;
  await cloud.save(userId, changed);
}
