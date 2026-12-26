import 'package:capy_vocab/core/services/app_presence.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<(Map<String, Object?>, String)> sent;
  late DateTime now;
  late String? token;
  late AppPresence presence;

  setUp(() {
    sent = [];
    now = DateTime(2026, 12, 25, 9);
    token = 'lan-1';
    presence = AppPresence(
      accessToken: () => token,
      send: (params, token) async => sent.add((params, token)),
      now: () => now,
    );
  });
  tearDown(() => presence.dispose());

  List<Object?> here() => [for (final (params, _) in sent) params['p_here']];
  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
  }

  testWidgets('says here every half minute, and left once', (tester) async {
    await wait(tester, const Duration(minutes: 2));
    expect(sent, isEmpty, reason: 'nobody is signed in');
    presence.signedIn('lan');
    presence.signedIn('lan');
    expect(here(), [true]);
    token = 'lan-2';
    await wait(tester, AppPresence.interval);
    expect(here(), [true, true]);
    expect(sent.last.$2, 'lan-2');
    presence.hidden();
    presence.hidden();
    await wait(tester, const Duration(minutes: 5));
    expect(here(), [true, true, false]);
    presence.shown();
    presence.shown();
    expect(here(), [true, true, false, true]);
    expect(
        [for (final (params, _) in sent) params['p_message_no']], [1, 2, 3, 4]);
    expect(
        {for (final (params, _) in sent) params['p_visit_id']}, hasLength(1));
    presence.hidden();
  });

  testWidgets('signing out leaves with the token of the old session',
      (tester) async {
    presence.signedIn('lan');
    token = null;
    presence.signedIn(null);
    expect(here(), [true, false]);
    expect(sent.last.$2, 'lan-1');
    presence.shown();
    presence.touched();
    expect(sent, hasLength(2));

    token = 'nam-1';
    presence.signedIn('nam');
    expect(sent.last.$2, 'nam-1');
    presence.hidden();
  });

  testWidgets('says it again with a renewed session', (tester) async {
    // The first message after hours away has the old token and is refused.
    presence.signedIn('lan');
    token = 'lan-2';
    presence.signedIn('lan');
    expect(here(), [true, true]);
    expect(sent.last.$2, 'lan-2');
    presence.signedIn('lan');
    expect(sent, hasLength(2), reason: 'the session is the same');

    presence.hidden();
    token = 'lan-3';
    presence.signedIn('lan');
    expect(here(), [true, true, false], reason: 'nobody is here');
  });

  testWidgets('says how long nobody touched the app', (tester) async {
    presence.follow(const Stream.empty());
    presence.signedIn('lan');
    await tester.pumpWidget(const MaterialApp(home: SizedBox.expand()));
    for (var i = 0; i < 12; i++) {
      await wait(tester, AppPresence.interval);
    }
    expect(sent.last.$1['p_idle_seconds'], 360);
    final before = sent.length;
    await tester.tapAt(const Offset(20, 20));
    expect(sent, hasLength(before + 1), reason: 'back at once');
    expect(sent.last.$1['p_idle_seconds'], 0);

    await wait(tester, const Duration(seconds: 10));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await wait(tester, const Duration(seconds: 20));
    expect(sent.last.$1['p_idle_seconds'], 20);
    presence.hidden();
  });

  testWidgets('leaving and returning to the app is noticed', (tester) async {
    presence.follow(const Stream.empty());
    presence.signedIn('lan');
    // As the engine says it; the binding fills in the steps between.
    Future<void> state(AppLifecycleState state) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.lifecycle.name,
          SystemChannels.lifecycle.codec.encodeMessage('$state'),
          (_) {},
        );
    await state(AppLifecycleState.resumed);
    await state(AppLifecycleState.inactive);
    expect(here(), [true], reason: 'another window is in front, still visible');
    await state(AppLifecycleState.hidden);
    expect(here(), [true, false]);
    await state(AppLifecycleState.resumed);
    expect(here(), [true, false, true]);
    await state(AppLifecycleState.detached);
    expect(here(), [true, false, true, false]);
    // The page was not closed after all.
    presence.touched();
    expect(here(), [true, false, true, false, true]);
    await state(AppLifecycleState.resumed);
    expect(here(), hasLength(5));
    presence.hidden();
  });

  testWidgets('a message that cannot be sent disturbs nothing', (tester) async {
    presence = AppPresence(
      accessToken: () => 'lan',
      send: (_, __) async => throw StateError('offline'),
    )..signedIn('lan');
    await tester.pump();
    expect(tester.takeException(), isNull);
    presence.hidden();
  });
}
