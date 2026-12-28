import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/supabase_service.dart';
import 'lesson_completion_sync_provider.dart';
import 'lesson_session_provider.dart';

/// Finished lessons by day, with their number of words.
typedef LessonReceiptLoader = Future<Map<DateTime, int>> Function(
    LessonProgressRangeKey range);

final lessonReceiptLoaderProvider = Provider<LessonReceiptLoader?>(
    (_) => lessonResultSyncEnabled ? _loadFromServer : null);

Future<Map<DateTime, int>> _loadFromServer(LessonProgressRangeKey range) async {
  final rows = await SupabaseService.client
      .from('lesson_completion_receipts')
      .select('mission_date, total_items')
      .eq('user_id', range.userId)
      .gte('mission_date', _date(range.fromInclusive))
      .lt('mission_date', _date(range.toExclusive))
      .timeout(const Duration(seconds: 12));
  return {
    for (final row in rows)
      DateTime.parse('${row['mission_date']}T00:00:00Z'):
          (row['total_items'] as num).toInt(),
  };
}

String _date(DateTime day) => day.toIso8601String().substring(0, 10);

/// The lessons the server knows, from whatever device. An error offline: then
/// only the lessons of this device count.
final lessonReceiptsProvider = FutureProvider.autoDispose
    .family<Map<DateTime, int>, LessonProgressRangeKey>((ref, range) async =>
        await ref.watch(lessonReceiptLoaderProvider)?.call(range) ?? const {});
