import 'dart:async';
import 'dart:convert';

import 'package:capy_vocab/features/admin/data/admin_data.dart';
import 'package:capy_vocab/features/admin/presentation/admin_screen.dart';
import 'package:capy_vocab/features/admin/presentation/pages/users_page.dart';
import 'package:capy_vocab/features/admin/presentation/widgets/admin_charts.dart';
import 'package:capy_vocab/features/admin/presentation/widgets/admin_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _days = [
  for (var i = 1; i <= 30; i++)
    {
      'day': '2026-12-${'$i'.padLeft(2, '0')}',
      'active': i,
      'new_users': i % 4,
      'scans': i * 3,
      'lessons': i,
      'ok': i * 2,
      'failed': i % 3,
      'earned': i * 100,
      'spent': i * 40,
      'errors': i % 2,
    },
];

/// What the server answers, in the shape of the migration.
final _answers = <String, Object?>{
  'admin_overview': {
    'users': 12345,
    'pro': 2,
    'active_today': 40,
    'now': {'new_users': 30, 'active': 100, 'scans': 50, 'lessons': 0},
    'before': {'new_users': 20, 'active': 200, 'scans': 0, 'lessons': 0},
    'todo': {'feedback': 3, 'reports': 0, 'errors': 0, 'coin_drift': 0},
    'days': _days,
    'platforms': [
      {'name': 'web', 'n': 80},
    ],
  },
  'admin_users': {
    'total': 60,
    'rows': [
      for (var i = 0; i < 25; i++)
        {
          'id': 'person-$i',
          'username': 'person_$i',
          'display_name': 'Người có tên khá dài số $i',
          'email': 'person_$i@example.test',
          'coins': 1000 + i,
          'created_at': '2026-12-01T03:00:00Z',
          'pro_until': i == 0 ? '2099-01-01T00:00:00Z' : null,
        },
    ],
  },
  'admin_online': {
    'using': 1,
    'idle': 1,
    'left_hour': 1,
    'today': 4,
    'total': 4,
    'rows': [
      for (final (index, state, seconds) in [
        (0, 'using', 750),
        (1, 'idle', 480),
        (2, 'left', 7500),
        (3, 'opened', 30),
      ])
        {
          'id': 'person-$index',
          'display_name': 'Người có tên khá dài số $index',
          'email': 'person_$index@example.test',
          'platforms': ['web', if (index == 0) 'android'],
          'state': state,
          'seconds': seconds,
        },
    ],
  },
  'admin_user': {
    'id': 'person-0',
    'username': 'person_0',
    'display_name': 'Lan',
    'email': 'person_0@example.test',
    'email_confirmed': true,
    'coins': 1000,
    'coin_lines': [
      {'kind': 'lesson_reward', 'amount': 50, 'balance': 1000},
    ],
  },
  'admin_scans': {
    'total': 100,
    'ok': 94,
    'days': _days,
    'p50_ms': 5700,
    'health': [
      {'model': 'gemini', 'state': 'healthy'},
    ],
  },
  'admin_economy': {
    'days': _days,
    'kinds': [
      {'name': 'lesson_reward', 'n': 3, 'total': 500},
      {'name': 'shop_purchase', 'n': 2, 'total': -300},
    ],
    'richest': [
      {'id': 'person-0', 'name': 'person_0', 'coins': 1000},
    ],
  },
  'admin_learning': {
    'funnel': [
      {'name': 'joined', 'n': 10},
      {'name': 'scanned', 'n': 5},
    ],
    'weeks': [
      {
        'week': '2026-12-21',
        'size': 4,
        'due1': 4,
        'd1': 1,
        'due7': 0,
        'd7': 0,
        'due30': 0,
        'd30': 0,
      },
    ],
  },
  'admin_feedback': {
    'total': 1,
    'rows': [
      {
        'id': 'note-1',
        'user_id': 'person-0',
        'kind': 'bug',
        'message': 'Ảnh bị xoay ngang',
        'app_version': '0.1.0',
        'platform': 'web',
        'name': 'person_0',
      },
    ],
  },
  'admin_reports': [
    {
      'kind': 'class',
      'id': 'class-1',
      'title': '10A1',
      'reports': 2,
      'owner': 'person_0',
      'owner_id': 'person-0',
      'hidden': false,
    },
  ],
  'admin_announcements': {
    'total': 1,
    'rows': [
      {
        'id': 'note-1',
        'title': 'Chúc mừng năm mới',
        'body': 'Quà cho cả nhà',
        'starts_at': '2026-12-25T00:00:00Z',
        'ends_at': '2099-02-10T00:00:00Z',
        'is_active': true,
        'code': 'NAMMOI',
        'gift_kind': 'coins',
        'gift_amount': 200,
        'received': 12,
      },
    ],
  },
  'admin_gift_codes': {
    'total': 1,
    'rows': [
      {
        'id': 'code-1',
        'code': 'TET2027',
        'reward_kind': 'coins',
        'reward_amount': 500,
        'used_count': 3,
        'max_uses': 10,
        'is_active': true,
        'note': 'Quà Tết',
      },
    ],
  },
  'admin_app_health': {
    'days': _days,
    'platforms': [
      {'name': 'web', 'people': 4, 'opens': 9, 'p50_ms': 2100},
    ],
    'errors': [
      {
        'fingerprint': 'f1',
        'message': 'RangeError',
        'times': 3,
        'platform': 'web',
        'app_version': '0.1.0',
      },
    ],
  },
  'admin_system': {
    'database_bytes': 25000000,
    'connections': 5,
    'max_connections': 60,
    'jobs': [
      {'name': 'cleanup', 'active': true, 'last_status': 'failed'},
    ],
  },
  'admin_history': {
    'total': 1,
    'rows': [
      {
        'action': 'reward',
        'target': 'person_0',
        'detail': {'kind': 'coins', 'amount': 500, 'note': 'đền bù'},
        'admin': 'nam',
      },
    ],
  },
};

typedef _Calls = List<(String, Map<String, Object?>)>;

Future<_Calls> _open(
  WidgetTester tester,
  String tab, {
  Size size = const Size(1440, 900),
  bool isAdmin = true,
  Exception? Function()? accessError,
  Object? Function(String name)? answer,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = <(String, Map<String, Object?>)>[];
  final router = GoRouter(
    initialLocation: '/admin/$tab',
    routes: [
      GoRoute(path: '/home', builder: (_, __) => const Text('Home')),
      GoRoute(
        path: '/admin/:tab',
        builder: (_, state) => AdminScreen(
          tab: AdminTab.values.byName(state.pathParameters['tab']!),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        isAdminProvider.overrideWith((ref) async {
          final error = accessError?.call();
          if (error != null) throw error;
          return isAdmin;
        }),
        adminCallProvider.overrideWithValue((name, [params = const {}]) async {
          calls.add((name, params));
          final special = await answer?.call(name);
          if (special is Exception) throw special;
          return jsonDecode(jsonEncode(special ?? _answers[name]));
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

void main() {
  for (final size in const [Size(1440, 900), Size(800, 900), Size(360, 740)]) {
    for (final tab in AdminTab.values) {
      testWidgets('${tab.name} fits ${size.width.toInt()} px', (tester) async {
        final calls = await _open(tester, tab.name, size: size);
        expect(tester.takeException(), isNull);
        expect(calls, hasLength(1));
        expect(find.byType(AdminMessage), findsNothingOrEmptyParts);
      });
    }
  }

  testWidgets('who is here, and how long the others are gone', (tester) async {
    final calls = await _open(tester, 'online');
    expect(find.text('Vào 12 phút trước'), findsOneWidget);
    expect(find.text('Đã 8 phút'), findsOneWidget);
    expect(find.text('2 giờ 5 phút trước'), findsOneWidget);
    expect(
      find.text('Mở app dưới 1 phút trước'),
      findsOneWidget,
    );
    expect(find.text('Web, Android'), findsOneWidget);

    await tester.tap(find.text('Đang mở app'));
    await tester.pumpAndSettle();
    expect(calls.last.$2, {'p_filter': 'here', 'p_page': 0});
    final before = calls.length;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(calls, hasLength(before + 1));
    expect(calls.last.$2, {'p_filter': 'here', 'p_page': 0});
  });

  testWidgets('an empty server still gives every page', (tester) async {
    for (final tab in AdminTab.values) {
      await _open(tester, tab.name, answer: (_) => <String, Object?>{});
      expect(tester.takeException(), isNull, reason: tab.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('other accounts see no number and ask for none', (tester) async {
    final calls = await _open(tester, 'overview', isAdmin: false);
    expect(find.text('Trang này chỉ dành cho quản trị viên.'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.text('Về Trang chủ'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('the period is asked from the server and kept between pages',
      (tester) async {
    final calls = await _open(tester, 'overview');
    expect(find.text('12.345'), findsOneWidget);
    expect(find.text('Tăng 50% so với kỳ trước'), findsOneWidget);
    expect(find.text('Giảm 50% so với kỳ trước'), findsOneWidget);
    expect(find.text('Kỳ trước chưa có'), findsOneWidget);

    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();
    expect(calls.last.$2, {'p_days': 7});
    await tester.tap(find.byKey(const Key('admin-tab-scans')));
    await tester.pumpAndSettle();
    expect(calls.last, isA<(String, Map<String, Object?>)>());
    expect(calls.last.$1, 'admin_scans');
    expect(calls.last.$2, {'p_days': 7});
  });

  testWidgets('a chart shows the pointed day and can be read as a table',
      (tester) async {
    await _open(tester, 'overview');
    final chart = find.byType(DayChart).first;
    await tester.tapAt(tester.getCenter(chart));
    await tester.pump();
    expect(find.byKey(const Key('chart-tooltip')), findsOneWidget);

    await tester.tap(
      find.descendant(of: chart, matching: find.byType(IconButton)),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: chart, matching: find.text('30/12')),
      findsOneWidget,
    );
  });

  testWidgets('search waits for typing to end and starts at the first page',
      (tester) async {
    final calls = await _open(tester, 'users');
    await tester.ensureVisible(find.byTooltip('Trang sau'));
    await tester.tap(find.byTooltip('Trang sau'));
    await tester.pumpAndSettle();
    expect(calls.last.$2['p_page'], 1);

    final before = calls.length;
    await tester.enterText(find.byKey(const Key('admin-user-search')), 'la');
    await tester.enterText(find.byKey(const Key('admin-user-search')), 'lan');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(calls, hasLength(before + 1));
    expect(calls.last.$2['p_search'], 'lan');
    expect(calls.last.$2['p_page'], 0);
  });

  testWidgets('a gift that failed is sent again with the same id',
      (tester) async {
    var fail = true;
    final calls = await _open(
      tester,
      'users',
      answer: (name) => name == 'admin_give_reward' && fail
          ? const PostgrestException(message: 'network')
          : null,
    );
    await tester.tap(find.text('Người có tên khá dài số 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-give-reward')));
    await tester.pumpAndSettle();

    final send = find.byKey(const Key('admin-reward-send'));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Hãy nhập một số lớn hơn 0.'), findsOneWidget);
    expect(calls.where((call) => call.$1 == 'admin_give_reward'), isEmpty);

    await tester.enterText(
      find.byKey(const Key('admin-reward-amount')),
      '500',
    );
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.byType(RewardDialog), findsOneWidget);
    fail = false;
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.byType(RewardDialog), findsNothing);

    final sent = [
      for (final (name, params) in calls)
        if (name == 'admin_give_reward') params,
    ];
    expect(sent, hasLength(2));
    expect(sent[0]['p_operation_id'], sent[1]['p_operation_id']);
    expect(sent[1]['p_user_id'], 'person-0');
    expect(sent[1]['p_kind'], 'coins');
    expect(sent[1]['p_amount'], 500);
  });

  testWidgets('a gift being sent keeps its box open', (tester) async {
    final answer = Completer<Object?>();
    await _open(
      tester,
      'users',
      answer: (name) => name == 'admin_give_reward' ? answer.future : null,
    );
    await tester.tap(find.text('Người có tên khá dài số 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-give-reward')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('admin-reward-amount')), '5');
    await tester.tap(find.byKey(const Key('admin-reward-send')));
    await tester.pump();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(RewardDialog), findsOneWidget);
    answer.complete({'repeated': false});
    await tester.pumpAndSettle();
    expect(find.byType(RewardDialog), findsNothing);
  });

  testWidgets('a page whose last line is gone steps back', (tester) async {
    var total = 26;
    final calls = await _open(
      tester,
      'history',
      answer: (name) => {'total': total, 'rows': <Object>[]},
    );
    await tester.tap(find.byTooltip('Trang sau'));
    total = 25;
    await tester.pumpAndSettle();
    expect([for (final call in calls) call.$2['p_page']], [0, 1, 0]);
  });

  testWidgets('a failed check of the account can be tried again',
      (tester) async {
    var fail = true;
    await _open(
      tester,
      'system',
      accessError: () =>
          fail ? const PostgrestException(message: 'network') : null,
    );
    expect(find.textContaining('chỉ dành cho quản trị viên'), findsNothing);
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('23,8 MB'), findsOneWidget);
  });

  testWidgets('a new gift code is made and shown to copy', (tester) async {
    final calls = await _open(
      tester,
      'gifts',
      answer: (name) => name == 'admin_create_gift_codes' ? ['HE2027'] : null,
    );
    await tester.tap(find.byKey(const Key('admin-new-codes')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-code-name')),
      'he2027',
    );
    await tester.tap(find.text('Ngày Deery Pro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('admin-reward-amount')), '30');
    await tester.tap(find.byKey(const Key('admin-create-codes')));
    await tester.pumpAndSettle();

    final params =
        calls.firstWhere((call) => call.$1 == 'admin_create_gift_codes').$2;
    expect(params['p_code'], 'he2027');
    expect(params['p_kind'], 'pro_days');
    expect(params['p_amount'], 30);
    expect(params['p_max_uses'], 1);
    expect(find.text('Đã tạo 1 mã'), findsOneWidget);
    expect(find.text('HE2027'), findsOneWidget);
  });

  testWidgets('a message with a gift goes to everyone', (tester) async {
    final calls = await _open(tester, 'announcements');
    expect(find.text('12 người đã nhận'), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-new-announcement')));
    await tester.pumpAndSettle();
    Future<void> type(String key, String text) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.enterText(find.byKey(Key(key)), text);
    }

    await type('admin-note-title', 'Vui Tết');
    await tester.ensureVisible(find.text('Kèm mã quà'));
    await tester.tap(find.text('Kèm mã quà'));
    await tester.pumpAndSettle();
    final send = find.byKey(const Key('admin-send-announcement'));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(
        calls.where((call) => call.$1 == 'admin_create_announcement'), isEmpty);

    await type('admin-note-code', 'TET2027');
    await type('admin-reward-amount', '200');
    await tester.tap(send);
    await tester.pumpAndSettle();
    final params =
        calls.firstWhere((call) => call.$1 == 'admin_create_announcement').$2;
    expect(params['p_title'], 'Vui Tết');
    expect(params['p_code'], 'TET2027');
    expect(params['p_kind'], 'coins');
    expect(params['p_amount'], 200);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('a refused reading can be tried again', (tester) async {
    var fail = true;
    await _open(
      tester,
      'system',
      answer: (_) =>
          fail ? const PostgrestException(message: 'admin_required') : null,
    );
    expect(
      find.text('Tài khoản này không có quyền quản trị.'),
      findsOneWidget,
    );
    fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('23,8 MB'), findsOneWidget);
  });

  test('axis steps are round numbers', () {
    expect(axisStep(0), 1);
    expect(axisStep(3), 1);
    expect(axisStep(34), 10);
    expect(axisStep(70), 20);
    expect(axisStep(1000000), 500000);
  });

  test('numbers are grouped', () {
    expect(groupedNumber(1234567), '1.234.567');
    expect(groupedNumber(-950), '−950');
    expect(groupedNumber(93.94, decimals: 1), '93,9');
    expect(groupedNumber(-0.01, decimals: 1), '0,0');
  });
}

/// Parts of a page may be empty; the page itself may not have failed.
final Matcher findsNothingOrEmptyParts = predicate<Finder>(
  (finder) => finder
      .evaluate()
      .map((element) => (element.widget as AdminMessage).icon)
      .every((icon) => icon != Icons.cloud_off_rounded),
  'has no failed part',
);
