import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/supabase_service.dart';
import '../auth/presentation/providers/auth_provider.dart';
import '../settings/data/gift_code_repository.dart';

/// `over`: stopped, or somebody else took the last one.
enum AnnouncementGiftState { open, received, over }

typedef AnnouncementGift = ({
  String code,
  GiftKind kind,
  int amount,
  AnnouncementGiftState state,
});

/// Pages a message may lead to, with the words on its button. The server
/// keeps the same list.
Map<String, String> announcementRoutes() => {
      '/scan': tr('Quét ảnh'),
      '/quests': tr('Hành trình'),
      '/pet-shop': tr('Cửa hàng'),
      '/solo-arena': tr('Đấu trường'),
      '/groups': tr('Lớp học'),
      '/class': tr('Đại chiến lớp'),
      '/hunt': tr('Săn từ mỗi ngày'),
    };

/// A message from the publisher to everyone.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.titleEn,
    required this.bodyEn,
    required this.endsAt,
    required this.closed,
    this.route,
    this.gift,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final gift = json['gift'];
    return Announcement(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String? ?? '',
      titleEn: json['title_en'] as String? ?? '',
      bodyEn: json['body_en'] as String? ?? '',
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
      closed: json['closed'] == true,
      route: announcementRoutes().containsKey(json['route'])
          ? json['route'] as String
          : null,
      gift: gift is Map
          ? (
              code: gift['code'] as String,
              kind: gift['kind'] == 'coins' ? GiftKind.coins : GiftKind.proDays,
              amount: gift['amount'] as int,
              state: AnnouncementGiftState.values.asNameMap()[gift['state']] ??
                  AnnouncementGiftState.over,
            )
          : null,
    );
  }

  final String id;
  final String title;
  final String body;
  final String titleEn;
  final String bodyEn;
  final DateTime endsAt;

  /// Put away by this person: gone from Home, still in the notifications.
  final bool closed;
  final String? route;
  final AnnouncementGift? gift;

  String titleIn(AppLanguage language) =>
      language == AppLanguage.en && titleEn.isNotEmpty ? titleEn : title;

  /// The body belongs to the title, so both are in the same language.
  String bodyIn(AppLanguage language) =>
      language == AppLanguage.en && titleEn.isNotEmpty ? bodyEn : body;
}

typedef AnnouncementCall = Future<Object?> Function(
  String name, [
  Map<String, Object?> params,
]);

final announcementCallProvider = Provider<AnnouncementCall>(
  (ref) => (name, [params = const {}]) => SupabaseService.client
      .rpc(name, params: params)
      .timeout(const Duration(seconds: 20)),
);

final announcementsProvider =
    AsyncNotifierProvider<AnnouncementsController, List<Announcement>>(
        AnnouncementsController.new);

class AnnouncementsController extends AsyncNotifier<List<Announcement>> {
  static const _fresh = Duration(minutes: 10);
  DateTime? _readAt;

  @override
  Future<List<Announcement>> build() async {
    final owner =
        ref.watch(authProvider.select((s) => s.asData?.value?.user.id));
    if (owner == null) return const [];
    final lifecycle = AppLifecycleListener(onResume: () {
      final readAt = _readAt;
      if (readAt == null || DateTime.now().difference(readAt) > _fresh) {
        ref.invalidateSelf();
      }
    });
    ref.onDispose(lifecycle.dispose);
    return _load();
  }

  Future<List<Announcement>> _load() async {
    final rows =
        await ref.read(announcementCallProvider)('get_app_announcements');
    _readAt = DateTime.now();
    return [
      for (final row in rows as List)
        Announcement.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
  }

  /// Leaves Home at once. Without a connection it comes back next time.
  Future<void> close(String id) async {
    final items = state.valueOrNull ?? const [];
    state = AsyncData([
      for (final item in items)
        if (item.id == id)
          Announcement(
            id: item.id,
            title: item.title,
            body: item.body,
            titleEn: item.titleEn,
            bodyEn: item.bodyEn,
            endsAt: item.endsAt,
            closed: true,
            route: item.route,
            gift: item.gift,
          )
        else
          item,
    ]);
    try {
      await ref.read(announcementCallProvider)(
          'close_app_announcement', {'p_id': id});
    } catch (_) {
      // Only this visit remembers it.
    }
  }

  Future<void> refresh() async {
    try {
      state = AsyncData(await _load());
    } catch (_) {
      // What is on the screen stays.
    }
  }
}
