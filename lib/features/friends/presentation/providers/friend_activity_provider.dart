import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/friend_entity.dart';
import 'friends_provider.dart';

enum FriendOrder { usual, recentActivity }

/// How the list of friends is ordered until the app is closed.
final friendOrderProvider =
    StateProvider<FriendOrder>((_) => FriendOrder.usual);

final friendActivityLoaderProvider = Provider<Future<Object?> Function()>(
  (ref) => () => ref
      .read(friendsClientProvider)
      .rpc('list_friends_by_activity')
      .timeout(const Duration(seconds: 12)),
);

/// The ids of all friends, the one who used the app last first. The server
/// tells the order, never a time.
final friendActivityProvider = FutureProvider.autoDispose
    .family<List<String>, FriendOwner>((ref, owner) async {
  if (ref.watch(friendsOwnerProvider) != owner) return const [];
  final raw = await ref.watch(friendActivityLoaderProvider)();
  if (raw is! List) {
    throw const FriendDataException('Invalid friend activity response.');
  }
  return [for (final id in raw) id as String];
});

/// [friends] in the order of [activity]. Who is not in it comes last, in the
/// order they had.
List<FriendConnection> sortFriendsByActivity(
  List<FriendConnection> friends,
  List<String> activity,
) {
  final byId = {for (final friend in friends) friend.profile.id: friend};
  return [
    for (final id in activity)
      if (byId.remove(id) case final friend?) friend,
    ...byId.values,
  ];
}
