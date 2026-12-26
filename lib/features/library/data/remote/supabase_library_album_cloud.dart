import 'package:supabase_flutter/supabase_flutter.dart';

import '../../application/library_album_sync.dart';
import '../../domain/entities/album_models.dart';
import '../../domain/entities/library_enums.dart';

final class SupabaseLibraryAlbumCloud implements LibraryAlbumCloud {
  const SupabaseLibraryAlbumCloud(this._client);

  static const _pageSize = 1000;

  final SupabaseClient _client;

  @override
  Future<LibraryAlbumState> load(String userId) async => (
        albums: [
          for (final row in await _all('library_albums', userId, 'id'))
            Album(
              id: row['id']! as String,
              userId: row['user_id']! as String,
              name: row['name']! as String,
              icon: row['icon']! as String,
              isFavorite: row['is_favorite']! as bool,
              createdAt: _date(row['created_at'])!,
              updatedAt: _date(row['updated_at'])!,
              deletedAt: _date(row['deleted_at']),
              syncStatus: SyncStatus.synced,
            ),
        ],
        memberships: [
          for (final row in await _all(
              'library_album_photo_notes', userId, 'album_id', 'photo_note_id'))
            AlbumPhotoNote(
              albumId: row['album_id']! as String,
              photoNoteId: row['photo_note_id']! as String,
              addedAt: _date(row['added_at'])!,
              removedAt: _date(row['removed_at']),
              // Not shared: it only identifies the local change.
              operationId: row['photo_note_id']! as String,
            ),
        ],
      );

  Future<List<Map<String, dynamic>>> _all(
    String table,
    String userId,
    String order, [
    String? thenBy,
  ]) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      var query = _client
          .from(table)
          .select()
          .eq('user_id', userId)
          .order(order, ascending: true);
      if (thenBy != null) query = query.order(thenBy, ascending: true);
      final page = await query.range(rows.length, rows.length + _pageSize - 1);
      rows.addAll(page);
      if (page.length < _pageSize) return rows;
    }
  }

  @override
  Future<void> save(String userId, LibraryAlbumState changed) async {
    if (changed.albums.isNotEmpty) {
      await _client.from('library_albums').upsert([
        for (final album in changed.albums)
          {
            'id': album.id,
            'user_id': userId,
            'name': album.name,
            'icon': album.icon,
            'is_favorite': album.isFavorite,
            'created_at': album.createdAt.toIso8601String(),
            'updated_at': album.updatedAt.toIso8601String(),
            'deleted_at': album.deletedAt?.toIso8601String(),
          },
      ]);
    }
    for (var start = 0;
        start < changed.memberships.length;
        start += _pageSize) {
      await _client.from('library_album_photo_notes').upsert([
        for (final item in changed.memberships.skip(start).take(_pageSize))
          {
            'album_id': item.albumId,
            'photo_note_id': item.photoNoteId,
            'user_id': userId,
            'added_at': item.addedAt.toIso8601String(),
            'removed_at': item.removedAt?.toIso8601String(),
          },
      ], onConflict: 'album_id,photo_note_id');
    }
  }
}

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toUtc();
