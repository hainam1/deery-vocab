import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/friend_entity.dart';
import 'friends_provider.dart';

enum FriendPresence { online, idle, offline }

/// The friends who have the app open or left it less than five minutes ago, by
/// id. Who is missing is offline.
class FriendsPresence {
  const FriendsPresence(this._here);

  factory FriendsPresence.fromRemote(Object? raw) {
    if (raw is! Map) {
      throw const FriendDataException('Invalid presence response.');
    }
    return FriendsPresence({
      for (final entry in raw.entries)
        '${entry.key}': entry.value == 'online'
            ? FriendPresence.online
            : FriendPresence.idle,
    });
  }

  final Map<String, FriendPresence> _here;

  FriendPresence of(String friendId) =>
      _here[friendId] ?? FriendPresence.offline;
}

final friendsPresenceLoaderProvider = Provider<Future<Object?> Function()>(
  (ref) => () => ref
      .read(friendsClientProvider)
      .rpc('get_friends_presence')
      .timeout(const Duration(seconds: 12)),
);

/// Asks again every [friendsPresenceInterval] while somebody looks at it and
/// the app is on the screen. Null while it is not known, for example offline.
final friendsPresenceProvider = StreamProvider.autoDispose
    .family<FriendsPresence?, FriendOwner>((ref, owner) {
  if (ref.watch(friendsOwnerProvider) != owner) return Stream.value(null);
  final load = ref.watch(friendsPresenceLoaderProvider);
  final states = StreamController<FriendsPresence?>();
  Timer? timer;

  Future<void> refresh() async {
    FriendsPresence? presence;
    try {
      presence = FriendsPresence.fromRemote(await load());
    } catch (error) {
      debugPrint('Friends presence was not loaded: $error');
    }
    if (!states.isClosed) states.add(presence);
  }

  void start() {
    timer?.cancel();
    unawaited(refresh());
    timer = Timer.periodic(friendsPresenceInterval, (_) => refresh());
  }

  final lifecycle = AppLifecycleListener(
    onShow: start,
    onHide: () => timer?.cancel(),
  );
  ref.onDispose(() {
    timer?.cancel();
    lifecycle.dispose();
    unawaited(states.close());
  });
  start();
  return states.stream;
});

/// As often as the app of a friend says that it is open.
const friendsPresenceInterval = Duration(seconds: 30);
