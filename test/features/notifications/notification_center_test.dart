import 'package:capy_vocab/features/notifications/data/datasources/notification_supabase_datasource.dart';
import 'package:capy_vocab/features/notifications/presentation/providers/my_gifts_provider.dart';
import 'package:capy_vocab/features/notifications/presentation/providers/notification_provider.dart';
import 'package:capy_vocab/features/notifications/presentation/screens/notification_center_screen.dart';
import 'package:capy_vocab/features/settings/data/gift_code_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeSource implements NotificationSupabaseDataSource {
  final read = <String>[];
  final deleted = <String>[];
  bool offline = false;

  @override
  Future<void> markAsRead(String notificationId) async =>
      read.add(notificationId);

  @override
  Future<void> delete(String notificationId) async {
    if (offline) throw Exception('offline');
    deleted.add(notificationId);
  }

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

AppNotification _row(String id,
        {Object? route, bool read = false, String type = 'arena'}) =>
    AppNotification.fromJson({
      'id': id,
      'type': type,
      'title': 'Tiêu đề $id',
      'body': 'Nội dung $id',
      'route': route,
      'is_read': read,
      'created_at': '2026-12-23T08:00:00Z',
    });

void main() {
  test('chỉ mở các đường dẫn nội bộ đã biết', () {
    const match = '/solo-arena/11111111-1111-4111-8111-111111111111';
    expect(_row('a', route: '/friends').route, '/friends');
    expect(_row('a', route: match).route, match);
    for (final route in [
      'https://example.com',
      '//example.com',
      '/settings',
      '/solo-arena/../settings',
      '$match/extra',
      42,
      null,
    ]) {
      expect(_row('a', route: route).route, isNull, reason: '$route');
    }
  });

  test('thời gian hiển thị theo khoảng cách', () {
    final now = DateTime(2026, 12, 23, 12);
    String age(Duration ago) => notificationAge(now.subtract(ago), now);
    expect(age(const Duration(seconds: 20)), 'Vừa xong');
    expect(age(const Duration(minutes: 5)), '5 phút trước');
    expect(age(const Duration(hours: 3)), '3 giờ trước');
    expect(age(const Duration(days: 2)), '2 ngày trước');
    expect(age(const Duration(days: 9)), '14/12/2026');
    // A phone clock running behind the server must not show a negative age.
    expect(age(const Duration(minutes: -3)), 'Vừa xong');
  });

  group('trung tâm thông báo', () {
    late _FakeSource source;

    Future<void> pump(
      WidgetTester tester,
      List<AppNotification> rows, {
      List<Override> overrides = const [],
    }) async {
      source = _FakeSource();
      final router = GoRouter(
        initialLocation: '/notifications',
        routes: [
          GoRoute(
            path: '/notifications',
            builder: (_, __) => const NotificationCenterScreen(),
          ),
          GoRoute(
            path: '/friends',
            builder: (_, __) => const Scaffold(body: Text('FriendsScreen')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationSourceProvider.overrideWithValue(source),
            notificationsProvider.overrideWith((_) => Stream.value(rows)),
            ...overrides,
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('chạm thì đánh dấu đã đọc và mở đúng chỗ', (tester) async {
      await pump(tester, [_row('a', route: '/friends')]);
      await tester.tap(find.text('Tiêu đề a'));
      await tester.pumpAndSettle();
      expect(source.read, ['a']);
      expect(find.text('FriendsScreen'), findsOneWidget);
    });

    testWidgets('xóa thất bại vẫn giữ thông báo và báo lỗi', (tester) async {
      await pump(tester, [_row('a')]);
      source.offline = true;
      await tester.tap(find.byTooltip('Xóa thông báo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Tiêu đề a'), findsOneWidget);
      expect(find.text('Chưa kết nối được. Kiểm tra mạng rồi thử lại.'),
          findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('quà chỉ được cộng khi bấm nhận trong thông báo',
        (tester) async {
      final used = <String>[];
      var state = 'open';
      await pump(
        tester,
        [
          _row('g', type: 'gift'),
          _row('late', type: 'gift', read: true),
          _row('old', type: 'gift', read: true),
        ],
        overrides: [
          myGiftsSourceProvider.overrideWithValue(() async => [
                for (final (id, now) in [('g', state), ('late', 'over')])
                  {
                    'notification_id': id,
                    'code': 'ABCDEFGHJK',
                    'kind': 'coins',
                    'amount': 500,
                    'state': now,
                    'expires_at': '2027-03-25T08:00:00Z',
                  },
              ]),
          redeemGiftCodeProvider.overrideWithValue((code) async {
            used.add(code);
            state = 'received';
            return const Gift(kind: GiftKind.coins, amount: 500);
          }),
        ],
      );
      expect(find.text('+500 xu vàng'), findsNWidgets(2));
      expect(find.text('Quà đã hết hạn'), findsOneWidget);
      expect(used, isEmpty);
      // The one that waits cannot be thrown away. A gift from before this
      // rule was paid at once and is a plain notification.
      expect(find.byTooltip('Xóa thông báo'), findsNWidgets(2));
      expect(find.text('Nội dung old'), findsOneWidget);

      await tester.tap(find.text('Nhận quà'));
      await tester.pumpAndSettle();
      expect(used, ['ABCDEFGHJK']);
      await tester.tap(find.byKey(const Key('gift-code-done')));
      await tester.pumpAndSettle();
      expect(find.text('Đã nhận quà'), findsOneWidget);
      expect(find.text('Nhận quà'), findsNothing);
      expect(find.byTooltip('Xóa thông báo'), findsNWidgets(3));
    });

    testWidgets('trạng thái trống có hướng dẫn', (tester) async {
      await pump(tester, const []);
      expect(find.text('Chưa có thông báo nào'), findsOneWidget);
      expect(find.byKey(const Key('notifications-read-all')), findsNothing);
    });
  });
}
