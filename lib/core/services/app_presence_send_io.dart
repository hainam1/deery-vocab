import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// With its own token, because the last message comes after signing out.
Future<void> sendPresence(Map<String, Object?> params, String accessToken) =>
    PostgrestClient(
      SupabaseService.client.rest.url,
      headers: SupabaseService.apiHeaders(accessToken),
    )
        .rpc<void>('report_presence', params: params)
        .timeout(const Duration(seconds: 15));
