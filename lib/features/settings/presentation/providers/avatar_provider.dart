import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../home/presentation/providers/period_yuzu_leaderboard_provider.dart';
import '../../../home/presentation/providers/weekly_yuzu_leaderboard_provider.dart';
import '../../../pet_shop/domain/shop_models.dart' show ShopRarity;
import '../../../pet_shop/presentation/art/pet_avatar.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import 'current_user_profile_provider.dart';

/// Where a picture that is not owned yet can be earned.
enum AvatarSource {
  starter('Có sẵn cho mọi người', '/home'),
  shop('Mua ở Cửa hàng', '/pet-shop'),
  journey('Nhận trong Hành trình', '/quests'),
  klass('Quà của Đại chiến lớp', '/class'),
  gift('Quà khi vào từ link thách đấu', '/challenge');

  const AvatarSource(this.label, this.route);

  final String label;
  final String route;

  static AvatarSource fromName(String name) => switch (name) {
        'starter' => starter,
        'journey' => journey,
        'class' => klass,
        'gift' => gift,
        _ => shop,
      };
}

@immutable
class AvatarChoice {
  const AvatarChoice({
    required this.id,
    required this.name,
    required this.rarity,
    required this.owned,
    required this.source,
    this.price,
  });

  factory AvatarChoice.fromJson(Object? value) {
    if (value is! Map) throw const FormatException('Invalid avatar');
    return AvatarChoice(
      id: value['id'] as String,
      name: value['name'] as String,
      rarity: ShopRarity.values.byName(value['rarity'] as String),
      owned: value['owned'] as bool,
      source: AvatarSource.fromName(value['source'] as String),
      price: value['price'] as int?,
    );
  }

  final String id;
  final String name;
  final ShopRarity rarity;
  final bool owned;
  final AvatarSource source;
  final int? price;

  /// Exclusive pictures are not a pet of the shop.
  bool get isSpecial => id.startsWith('avt_');
}

abstract interface class AvatarGateway {
  Future<List<AvatarChoice>> load();

  /// Saves an owned picture, or the default one for null.
  Future<void> save(String? id);
}

class SupabaseAvatarGateway implements AvatarGateway {
  @override
  Future<List<AvatarChoice>> load() async => [
        for (final row
            in await SupabaseService.client.rpc('get_my_avatars') as List)
          AvatarChoice.fromJson(row),
      ];

  @override
  Future<void> save(String? id) =>
      SupabaseService.client.rpc('set_my_avatar', params: {'p_pet_id': id});
}

final avatarGatewayProvider =
    Provider<AvatarGateway>((_) => SupabaseAvatarGateway());

/// Saves a picture and refreshes every place that shows the signed-in person.
Future<void> saveAvatar(WidgetRef ref, String? id) async {
  await ref.read(avatarGatewayProvider).save(id);
  ref
    ..invalidate(currentUserProfileProvider)
    ..invalidate(periodYuzuLeaderboardProvider)
    ..invalidate(weeklyYuzuLeaderboardProvider);
}

/// Every picture this version can draw; newer ones stay out until an update.
final avatarChoicesProvider =
    FutureProvider.autoDispose<List<AvatarChoice>>((ref) async {
  if (ref.watch(shopOwnerProvider) == null) {
    throw StateError('Authentication required');
  }
  final choices = await ref.watch(avatarGatewayProvider).load();
  return [
    for (final choice in choices)
      if (petIdOfAvatar(petAvatarUrl(choice.id)) != null) choice,
  ];
});

/// The picture of the Google or Facebook account, if there is one.
final accountPictureProvider = Provider<String?>((ref) {
  final metadata = ref.watch(authProvider.select(
    (session) => session.asData?.value?.user.userMetadata,
  ));
  for (final key in const ['avatar_url', 'picture']) {
    final value = metadata?[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
});
