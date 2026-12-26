import 'package:capy_vocab/features/home/data/remote/streak_flame_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('reads the owner\'s flame and lesson days', () async {
    final asked = <Uri>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'key',
      httpClient: MockClient((request) async {
        asked.add(request.url);
        final lesson = request.url.path.endsWith('/lesson_streak_days');
        return http.Response(
          lesson
              ? '[{"mission_date":"2026-12-25"}]'
              : '[{"mission_date":"2026-12-24"},{"mission_date":"2026-12-23"}]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    expect(
      await SupabaseStreakFlameGateway(client: client)
          .recentDays(ownerId: 'owner'),
      {'2026-12-23', '2026-12-24', '2026-12-25'},
    );
    expect([for (final url in asked) url.pathSegments.last],
        unorderedEquals(['manual_streak_days', 'lesson_streak_days']));
    for (final url in asked) {
      expect(url.queryParameters['user_id'], 'eq.owner');
      expect(url.queryParameters['order'], startsWith('mission_date.desc'));
    }
  });

  final row = <String, Object?>{
    'user_id': 'owner',
    'streak_days': 8,
    'incremented': true,
    'updated_at': '2026-10-08T08:00:00Z'
  };
  test('decodes confirmed streak and duplicate-day result', () {
    expect(streakFlameFromRpc([row], 'owner').streakDays, 8);
    expect(
        streakFlameFromRpc([
          {...row, 'incremented': false}
        ], 'owner')
            .incremented,
        isFalse);
  });
  test('rejects another account and malformed server counts', () {
    for (final response in [
      [],
      [row, row],
      [
        {...row, 'user_id': 'other'}
      ],
      [
        {...row, 'streak_days': -1}
      ],
      [
        {...row, 'streak_days': 1.5}
      ],
      [
        {...row, 'updated_at': 'invalid'}
      ],
      [
        {...row, 'incremented': 1}
      ]
    ]) {
      expect(
          () => streakFlameFromRpc(response, 'owner'), throwsFormatException);
    }
  });
}
