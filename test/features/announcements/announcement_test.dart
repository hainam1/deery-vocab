import 'package:capy_vocab/core/entitlements/entitlement_provider.dart';
import 'package:capy_vocab/core/i18n/app_language.dart';
import 'package:capy_vocab/features/announcements/announcement_card.dart';
import 'package:capy_vocab/features/announcements/announcement_provider.dart';
import 'package:capy_vocab/features/settings/data/gift_code_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Map<String, dynamic> note(
  String id, {
  String? giftState,
  String? route,
  bool closed = false,
}) =>
    {
      'id': id,
      'title': 'Chúc mừng năm mới $id',
      'body': 'Deery chúc cả nhà học vui',
      'title_en': 'Happy new year',
      'body_en': '',
      'route': route,
      'ends_at': '2027-02-10T16:59:00Z',
      'closed': closed,
      'gift': giftState == null
          ? null
          : {
              'code': 'TET2027',
              'kind': 'coins',
              'amount': 200,
              'state': giftState,
            },
    };

class _Notes extends AnnouncementsController {
  _Notes(this.rows, this.closed);
  List<Map<String, dynamic>> rows;
  final List<String> closed;

  @override
  Future<List<Announcement>> build() async =>
      [for (final row in rows) Announcement.fromJson(row)];

  @override
  Future<void> refresh() async => state = AsyncData(await build());

  @override
  Future<void> close(String id) async {
    closed.add(id);
    state = AsyncData([
      for (final item in state.requireValue)
        if (item.id != id) item,
    ]);
  }
}

void main() {
  final closed = <String>[];
  final redeemed = <String>[];

  Future<void> pump(
    WidgetTester tester,
    List<Map<String, dynamic>> rows, {
    Object? refused,
  }) async {
    closed.clear();
    redeemed.clear();
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(
          body: SingleChildScrollView(child: HomeAnnouncement()),
        ),
      ),
      for (final path in ['/notifications', '/quests'])
        GoRoute(path: path, builder: (_, __) => Scaffold(body: Text(path))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        announcementsProvider.overrideWith(() => _Notes(rows, closed)),
        entitlementProvider.overrideWith((ref) => EntitlementNotifier(
              initialUserId: null,
              authUserIds: const Stream.empty(),
              loadActiveSubscription: (_) async => null,
              now: DateTime.now,
            )),
        redeemGiftCodeProvider.overrideWithValue((code) async {
          redeemed.add(code);
          if (refused != null) throw refused;
          return const Gift(kind: GiftKind.coins, amount: 200);
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('nothing to say takes no room', (tester) async {
    await pump(tester, [note('a', closed: true)]);
    expect(find.byType(AnnouncementCard), findsNothing);
    expect(tester.getSize(find.byType(HomeAnnouncement)).height, 0);
  });

  testWidgets('the gift is received with one tap and the message leaves Home',
      (tester) async {
    await pump(tester, [note('a', giftState: 'open', route: '/quests')]);
    expect(find.text('Mã TET2027: 200 xu vàng'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Nhận quà'));
    await tester.pumpAndSettle();
    expect(redeemed, ['TET2027']);
    expect(find.text('+200 xu vàng'), findsOneWidget);

    await tester.tap(find.byKey(const Key('gift-code-done')));
    await tester.pumpAndSettle();
    expect(closed, ['a']);
    expect(find.byType(AnnouncementCard), findsNothing);
  });

  testWidgets('a refused gift says why and the message stays', (tester) async {
    await pump(
      tester,
      [note('a', giftState: 'open')],
      refused: const GiftCodeException('Hãy xác nhận email.'),
    );
    await tester.tap(find.text('Nhận quà'));
    await tester.pumpAndSettle();
    expect(find.text('Hãy xác nhận email.'), findsOneWidget);
    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();
    expect(closed, isEmpty);
    expect(find.byType(AnnouncementCard), findsOneWidget);
  });

  testWidgets('one at a time, the others are in the notifications',
      (tester) async {
    await pump(tester, [
      note('a', giftState: 'received', route: '/quests'),
      note('b'),
      note('c', giftState: 'over'),
    ]);
    expect(find.byType(AnnouncementCard), findsOneWidget);
    expect(find.text('Đã nhận quà'), findsOneWidget);
    expect(find.text('Nhận quà'), findsNothing);

    await tester.tap(find.byKey(const Key('announcement-close')));
    await tester.pumpAndSettle();
    expect(closed, ['a']);
    expect(find.text('Chúc mừng năm mới b'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-announcements-more')));
    await tester.pumpAndSettle();
    expect(find.text('/notifications'), findsOneWidget);
  });

  test('English only when it was written, and no unknown page', () {
    final item = Announcement.fromJson(note('a', route: 'https://a.test'));
    expect(item.route, isNull);
    expect(item.titleIn(AppLanguage.vi), 'Chúc mừng năm mới a');
    expect(item.titleIn(AppLanguage.en), 'Happy new year');
    expect(item.bodyIn(AppLanguage.en), '');
    final plain = Announcement.fromJson(note('a')..['title_en'] = '');
    expect(plain.titleIn(AppLanguage.en), 'Chúc mừng năm mới a');
    expect(plain.bodyIn(AppLanguage.en), 'Deery chúc cả nhà học vui');
  });
}
