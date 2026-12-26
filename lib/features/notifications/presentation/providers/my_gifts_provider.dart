import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import '../../../settings/data/gift_code_repository.dart';
import 'notification_provider.dart';

enum MyGiftState { open, received, over }

/// A gift from the admin that waits in one notification.
class MyGift {
  const MyGift({
    required this.code,
    required this.kind,
    required this.amount,
    required this.state,
    required this.expiresAt,
  });

  factory MyGift.fromJson(Map<String, dynamic> json) => MyGift(
        code: json['code'] as String,
        kind: json['kind'] == 'coins' ? GiftKind.coins : GiftKind.proDays,
        amount: json['amount'] as int,
        state: MyGiftState.values.byName(json['state'] as String),
        expiresAt: DateTime.parse(json['expires_at'] as String).toLocal(),
      );

  final String code;
  final GiftKind kind;
  final int amount;
  final MyGiftState state;
  final DateTime expiresAt;
}

final myGiftsSourceProvider = Provider<Future<Object?> Function()>(
  (_) => () => SupabaseService.client
      .rpc('get_my_gifts')
      .timeout(const Duration(seconds: 20)),
);

/// By notification id. Asks the server only when a notification is a gift,
/// and again when one is read or arrives.
final myGiftsProvider =
    FutureProvider.autoDispose<Map<String, MyGift>>((ref) async {
  final gifts = ref.watch(notificationsProvider.select((rows) => [
        for (final row in rows.valueOrNull ?? const <AppNotification>[])
          if (row.type == 'gift') '${row.id} ${row.isRead}',
      ].join(',')));
  if (gifts.isEmpty) return const {};
  final rows = await ref.watch(myGiftsSourceProvider)() as List;
  return {
    for (final row in rows.cast<Map<String, dynamic>>())
      row['notification_id'] as String: MyGift.fromJson(row),
  };
});
