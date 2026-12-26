import 'dart:async';

import 'package:capy_vocab/core/services/app_reports.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<(String, Map<String, Object?>)> sent;
  late DateTime now;
  late AppReports reports;

  setUp(() {
    sent = [];
    now = DateTime(2026, 12, 24, 9);
    reports = AppReports(
      send: (name, params) async => sent.add((name, params)),
      now: () => now,
    );
  });
  tearDown(() => reports.dispose());

  Iterable<String> names() => sent.map((call) => call.$1);

  testWidgets('one opening per sign-in and per long break', (tester) async {
    final users = StreamController<String?>();
    addTearDown(users.close);
    reports.follow(users.stream);
    await tester.pump();
    expect(sent, isEmpty);

    users.add('lan');
    await tester.pump();
    await tester.pump();
    // The token is renewed every hour; that is not an opening.
    users.add('lan');
    await tester.pump();
    await tester.pump();
    expect(names(), ['log_app_open']);
    expect(sent.single.$2['p_start_ms'], isA<int>());

    now = now.add(const Duration(minutes: 5));
    reports.resumed();
    expect(sent, hasLength(1));
    now = now.add(const Duration(minutes: 40));
    reports.resumed();
    expect(sent, hasLength(2));
    expect(sent.last.$2['p_start_ms'], isNull);

    users.add(null);
    await tester.pump();
    now = now.add(const Duration(hours: 3));
    reports.resumed();
    expect(sent, hasLength(2));
  });

  testWidgets('errors wait for a sign-in and are sent once', (tester) async {
    final stack = StackTrace.fromString('#0 first\n#1 second');
    reports
      ..error(StateError('broken'), stack)
      ..error(StateError('broken'), stack);
    expect(sent, isEmpty);
    reports.signedIn('lan');
    await tester.pump();
    expect(names(), unorderedEquals(['report_app_error', 'log_app_open']));
    expect(
      sent.firstWhere((call) => call.$1 == 'report_app_error').$2['p_message'],
      contains('broken'),
    );
  });

  testWidgets('a lost connection is not an error of the app', (tester) async {
    reports
      ..signedIn('lan')
      ..error('SocketException: Failed host lookup', null)
      ..error('ClientException: Failed to fetch', null);
    await tester.pump();
    expect(names(), ['log_app_open']);
  });

  testWidgets('a loop of errors stops at twenty', (tester) async {
    reports.signedIn('lan');
    for (var i = 0; i < 100; i++) {
      reports.error('Broken $i', null);
    }
    await tester.pump();
    expect(names().where((name) => name == 'report_app_error'), hasLength(20));
  });

  testWidgets('a report that cannot be sent disturbs nothing', (tester) async {
    reports = AppReports(send: (_, __) async => throw StateError('offline'));
    reports.signedIn('lan');
    reports.error('Broken', null);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
