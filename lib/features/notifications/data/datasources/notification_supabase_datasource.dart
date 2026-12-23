import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';

/// Supabase Data Source cho Thông báo (notifications)
class NotificationSupabaseDataSource {
  final SupabaseClient _supabaseClient;

  NotificationSupabaseDataSource({SupabaseClient? supabaseClient})
      : _supabaseClient = supabaseClient ?? SupabaseService.client;

  static const String _notificationsTable = 'notifications';

  /// Đánh dấu thông báo đã đọc
  Future<void> markAsRead(String notificationId) async {
    await _supabaseClient
        .from(_notificationsTable)
        .update({'is_read': true}).eq('id', notificationId);
  }

  Future<void> markAllAsRead(String userId) async {
    await _supabaseClient
        .from(_notificationsTable)
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<void> delete(String notificationId) async {
    await _supabaseClient
        .from(_notificationsTable)
        .delete()
        .eq('id', notificationId);
  }

  /// Stream thông báo mới theo thời gian thực
  Stream<List<Map<String, dynamic>>> streamNotifications(String userId) {
    return _supabaseClient
        .from(_notificationsTable)
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
  }
}
