import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../../core/utils/random_uuid.dart';
import '../ai_scan/data/services/scan_image_storage.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';

/// The four stickers a friend can put on a photo.
enum HuntSticker {
  love('Mê', '😍'),
  laugh('Cười xỉu', '😂'),
  wow('Ghê thật', '😮'),
  cool('Đỉnh', '😎');

  const HuntSticker(this.label, this.emoji);

  final String label;
  final String emoji;
}

Map<String, dynamic> _object(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Invalid hunt data');
}

@immutable
class HuntPost {
  const HuntPost({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.objectPath,
    required this.word,
    required this.meaning,
    required this.reactions,
    required this.myReaction,
  });

  factory HuntPost.fromJson(Object? value) {
    final json = _object(value);
    return HuntPost(
      id: json['id'] as String,
      name: json['name'] as String,
      avatarUrl: json['avatar_url'] as String?,
      objectPath: json['object_path'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String?,
      reactions: {
        for (final MapEntry(:key, :value) in _object(json['reactions']).entries)
          HuntSticker.values.byName(key): value as int,
      },
      myReaction: switch (json['my_reaction']) {
        final String sticker => HuntSticker.values.byName(sticker),
        _ => null,
      },
    );
  }

  final String id;
  final String name;
  final String? avatarUrl;
  final String objectPath;
  final String word;
  final String? meaning;
  final Map<HuntSticker, int> reactions;
  final HuntSticker? myReaction;
}

@immutable
class HuntDay {
  const HuntDay({
    required this.isToday,
    required this.prompt,
    required this.promptEn,
    required this.mine,
    required this.friendsPosted,
    required this.posts,
    required this.oldFiles,
  });

  factory HuntDay.fromJson(Object? value) {
    final json = _object(value);
    return HuntDay(
      isToday: json['is_today'] as bool,
      prompt: json['prompt'] as String,
      promptEn: json['prompt_en'] as String,
      mine: json['mine'] == null ? null : HuntPost.fromJson(json['mine']),
      friendsPosted: json['friends_posted'] as int,
      posts: [
        for (final post in json['posts'] as List) HuntPost.fromJson(post),
      ],
      oldFiles: List<String>.from(json['old_files'] as List),
    );
  }

  final bool isToday;
  final String prompt;
  final String promptEn;
  final HuntPost? mine;
  final int friendsPosted;

  /// Empty until [mine] exists: the server decides, not the app.
  final List<HuntPost> posts;

  /// Own files that nobody can see any more.
  final List<String> oldFiles;

  HuntDay withPost(HuntPost post) => HuntDay(
        isToday: isToday,
        prompt: prompt,
        promptEn: promptEn,
        mine: mine,
        friendsPosted: friendsPosted,
        posts: [for (final old in posts) old.id == post.id ? post : old],
        oldFiles: oldFiles,
      );
}

abstract interface class DailyHuntGateway {
  Future<HuntDay> load({required bool yesterday});
  Future<HuntDay> post(Uint8List photo, String word, String? meaning);
  Future<HuntDay> withdraw(HuntPost post);
  Future<HuntPost> react(String postId, HuntSticker? sticker);
  Future<void> report(String postId);
  Future<Uint8List> photo(String objectPath);
}

class SupabaseDailyHuntGateway implements DailyHuntGateway {
  SupabaseDailyHuntGateway({SupabaseClient? client})
      : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  StorageFileApi get _files => _client.storage.from('daily_hunt');

  /// A leftover file is private and is offered again next time.
  Future<void> _remove(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _files.remove(paths);
    } on Object catch (error) {
      debugPrint('Old hunt photos were kept (${error.runtimeType}).');
    }
  }

  @override
  Future<HuntDay> load({required bool yesterday}) async {
    final day = HuntDay.fromJson(
      await _client.rpc('get_daily_hunt', params: {'p_yesterday': yesterday}),
    );
    unawaited(_remove(day.oldFiles));
    return day;
  }

  @override
  Future<HuntDay> post(Uint8List photo, String word, String? meaning) async {
    final path = '${_client.auth.currentUser!.id}/${createRandomUuidV4()}'
        '.${scanImageExtension(photo)}';
    await _files.uploadBinary(
      path,
      photo,
      fileOptions: FileOptions(
        contentType: isWebpImage(photo) ? 'image/webp' : 'image/jpeg',
      ),
    );
    try {
      return HuntDay.fromJson(await _client.rpc('post_daily_hunt', params: {
        'p_object_path': path,
        'p_word': word,
        'p_meaning': meaning,
      }));
    } on PostgrestException {
      // Refused, so the file belongs to nothing.
      await _remove([path]);
      rethrow;
    }
  }

  @override
  Future<HuntDay> withdraw(HuntPost post) async {
    final day = HuntDay.fromJson(await _client
        .rpc('withdraw_daily_hunt', params: {'p_post_id': post.id}));
    await _remove([post.objectPath]);
    return day;
  }

  @override
  Future<HuntPost> react(String postId, HuntSticker? sticker) async =>
      HuntPost.fromJson(await _client.rpc('react_daily_hunt', params: {
        'p_post_id': postId,
        'p_sticker': sticker?.name,
      }));

  @override
  Future<void> report(String postId) =>
      _client.rpc('report_daily_hunt', params: {'p_post_id': postId});

  @override
  Future<Uint8List> photo(String objectPath) => _files.download(objectPath);
}

final dailyHuntGatewayProvider =
    Provider<DailyHuntGateway>((_) => SupabaseDailyHuntGateway());

/// The hunt of today, or of yesterday when the argument is true.
final dailyHuntProvider = AsyncNotifierProvider.autoDispose
    .family<DailyHuntController, HuntDay, bool>(DailyHuntController.new);

/// Photos stay in memory only, never in the album or the cache of the device.
final huntPhotoProvider =
    FutureProvider.autoDispose.family<Uint8List, String>((ref, objectPath) {
  ref.watch(shopOwnerProvider);
  return ref.watch(dailyHuntGatewayProvider).photo(objectPath);
});

class DailyHuntController
    extends AutoDisposeFamilyAsyncNotifier<HuntDay, bool> {
  DailyHuntGateway get _gateway => ref.read(dailyHuntGatewayProvider);

  @override
  Future<HuntDay> build(bool arg) async {
    if (ref.watch(shopOwnerProvider) == null) {
      throw StateError('Authentication required');
    }
    return ref.watch(dailyHuntGatewayProvider).load(yesterday: arg);
  }

  Future<void> post(Uint8List photo, String word, String? meaning) async {
    state = AsyncData(await _gateway.post(photo, word, meaning));
    unawaited(ref.read(shopProvider.notifier).refresh());
  }

  Future<void> withdraw(HuntPost post) async =>
      state = AsyncData(await _gateway.withdraw(post));

  Future<void> react(HuntPost post, HuntSticker sticker) async {
    final changed = await _gateway.react(
      post.id,
      post.myReaction == sticker ? null : sticker,
    );
    final day = state.valueOrNull;
    if (day != null) state = AsyncData(day.withPost(changed));
  }

  Future<void> report(HuntPost post) async {
    await _gateway.report(post.id);
    state = AsyncData(await _gateway.load(yesterday: arg));
  }
}
