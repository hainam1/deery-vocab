import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether a link that opened the app may finish a sign-in.
///
/// The app starts every sign-in itself and gets back a one-time `code`, which
/// is worthless without the secret kept on this device. A link that brings a
/// ready-made session is never ours: following it would silently move the
/// person into the account of whoever sent the link.
bool isTrustedAuthLink(Uri uri) {
  final Map<String, String> query;
  final Map<String, String> fragment;
  try {
    // Both throw on broken percent-encoding.
    query = uri.queryParameters;
    fragment = Uri.splitQueryString(uri.fragment);
  } on FormatException {
    return false;
  } on ArgumentError {
    return false;
  }
  bool has(String key) => query.containsKey(key) || fragment.containsKey(key);
  if (has('access_token') || has('refresh_token')) return false;
  return query.containsKey('code') ||
      has('error') ||
      has('error_code') ||
      has('error_description');
}

/// Central Supabase Service wrapper cho ứng dụng Capy Vocab
class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;

  static GoTrueClient get auth => client.auth;

  static String _publishableKey = '';

  /// For a request that brings its own token.
  static Map<String, String> apiHeaders(String accessToken) => {
        'apikey': _publishableKey,
        'Authorization': 'Bearer $accessToken',
      };

  static SupabaseStorageClient get storage => client.storage;

  /// Interface truy vấn bảng trong Supabase DB
  static SupabaseQueryBuilder from(String table) => client.from(table);

  /// Interface lắng nghe kênh Realtime
  static RealtimeChannel channel(String name) => client.channel(name);

  /// Khởi tạo Supabase Client; dart-define ưu tiên hơn `.env` cho build Staging.
  static Future<void> initialize() async {
    const definedUrl = String.fromEnvironment('SUPABASE_URL');
    const definedAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    final String supabaseUrl = definedUrl.trim().isNotEmpty
        ? definedUrl.trim()
        : dotenv.env['SUPABASE_URL'] ?? '';
    final String supabaseAnonKey = definedAnonKey.trim().isNotEmpty
        ? definedAnonKey.trim()
        : dotenv.env['SUPABASE_ANON_KEY'] ?? '';

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      debugPrint(
        'WARNING: SUPABASE_URL hoặc SUPABASE_ANON_KEY chưa được cấu hình trong assets/config/client.config!',
      );
    }

    _publishableKey = supabaseAnonKey;
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
      debug: kDebugMode,
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUriPredicate: isTrustedAuthLink,
      ),
    );

    debugPrint('SupabaseService đã khởi tạo thành công.');
  }

  /// Thử kết nối đến Supabase bằng cách query 1 bản ghi từ bảng 'vocabularies'
  static Future<bool> testConnection() async {
    try {
      await client.from('vocabularies').select().limit(1);
      debugPrint('✅ Supabase connected');
      return true;
    } catch (e) {
      debugPrint('❌ Supabase error: $e');
      return false;
    }
  }
}
