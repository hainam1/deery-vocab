import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';

/// Supabase source for the current profile and the confirmed coin balance.
///
/// Read-only by design: coins, points and streaks change only through
/// server RPCs, which keep the balance equal to the coin ledger.
class UserSupabaseDataSource {
  final SupabaseClient _supabaseClient;

  UserSupabaseDataSource({SupabaseClient? supabaseClient})
      : _supabaseClient = supabaseClient ?? SupabaseService.client;

  static const String _usersTable = 'users';

  /// Lấy thông tin User Profile theo userId
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final response = await _supabaseClient
        .from(_usersTable)
        .select()
        .eq('id', userId)
        .maybeSingle();

    return response;
  }

  /// Stream thông tin User theo thời gian thực (Supabase Realtime Stream)
  Stream<Map<String, dynamic>?> streamUserProfile(String userId) {
    return _supabaseClient
        .from(_usersTable)
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((data) => data.isNotEmpty ? data.first : null);
  }
}
