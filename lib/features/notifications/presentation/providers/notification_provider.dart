import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../data/datasources/notification_supabase_datasource.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.route,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: '${json['id']}',
        type: '${json['type'] ?? 'info'}',
        title: '${json['title'] ?? ''}',
        body: '${json['body'] ?? ''}',
        route: _safeRoute(json['route']),
        isRead: json['is_read'] == true,
        createdAt: DateTime.parse('${json['created_at']}').toLocal(),
      );

  final String id;
  final String type;
  final String title;
  final String body;
  final String? route;
  final bool isRead;
  final DateTime createdAt;

  /// Unknown destinations stay readable but do nothing when tapped.
  static String? _safeRoute(Object? value) {
    const known = ['/home', '/friends', '/groups', '/pet-shop', '/solo-arena'];
    if (value is! String) return null;
    final allowed = known.contains(value) ||
        RegExp(r'^/solo-arena/[0-9a-f-]{36}$').hasMatch(value);
    return allowed ? value : null;
  }
}

final notificationSourceProvider = Provider<NotificationSupabaseDataSource>(
    (_) => NotificationSupabaseDataSource());

final notificationsProvider =
    StreamProvider.autoDispose<List<AppNotification>>((ref) {
  final owner = ref.watch(authProvider.select((s) => s.asData?.value?.user.id));
  if (owner == null) return Stream.value(const []);
  return ref.watch(homeNotificationStreamProvider)(owner).map(
        (rows) => rows.map(AppNotification.fromJson).toList(growable: false)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );
});
