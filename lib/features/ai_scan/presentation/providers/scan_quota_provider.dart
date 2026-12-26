import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import 'scan_provider.dart';

/// Photos the signed-in person can still scan today. The server decides; this
/// is only what the scan sheet shows.
@immutable
class ScanQuota {
  const ScanQuota({required this.limit, required this.remaining});

  static ScanQuota? tryParse(Object? json) => switch (json) {
        {'limit': final int limit, 'remaining': final int remaining}
            when limit > 0 =>
          ScanQuota(limit: limit, remaining: remaining.clamp(0, limit)),
        _ => null,
      };

  final int limit;
  final int remaining;
}

typedef LoadScanQuota = Future<Object?> Function();

final loadScanQuotaProvider = Provider<LoadScanQuota>(
  (ref) => () => SupabaseService.client.rpc('get_my_scan_quota'),
);

/// Null when it is unknown: offline, signed out, or an older server.
final scanQuotaProvider = FutureProvider.autoDispose<ScanQuota?>((ref) async {
  // Every finished scan, good or bad, may have changed the number.
  ref.listen(scanProvider, (previous, next) {
    if ((previous?.isLoading ?? false) && !next.isLoading) ref.invalidateSelf();
  });
  try {
    return ScanQuota.tryParse(await ref.read(loadScanQuotaProvider)());
  } catch (error) {
    debugPrint('Scan quota unavailable (${error.runtimeType}).');
    return null;
  }
});
