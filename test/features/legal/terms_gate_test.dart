import 'dart:async';

import 'package:capy_vocab/features/legal/terms_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements TermsGateway {
  _Gateway({this.accepted = false, this.offline = false});

  bool accepted;
  final bool offline;

  @override
  Future<bool> hasAccepted(String version) async =>
      offline ? throw Exception('offline') : accepted;

  @override
  Future<void> accept(String version) async => accepted = true;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(
    WidgetTester tester,
    _Gateway gateway, {
    String? userId = 'u1',
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: TermsGate(
        currentUserId: () => userId,
        userIds: const Stream.empty(),
        gateway: gateway,
        onSignOut: () {},
        child: const Scaffold(body: Text('app')),
      ),
    ));
    await tester.pumpAndSettle();
  }

  final gate = find.byKey(const Key('terms-gate'));

  testWidgets('a new account agrees once, with the box ticked', (tester) async {
    final gateway = _Gateway();
    await pump(tester, gateway);
    expect(gate, findsOneWidget);

    final accept = find.byKey(const Key('terms-accept'));
    await tester.ensureVisible(accept);
    await tester.tap(accept);
    await tester.pumpAndSettle();
    expect(gateway.accepted, isFalse);

    await tester.ensureVisible(find.byKey(const Key('terms-checkbox')));
    await tester.tap(find.byKey(const Key('terms-checkbox')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(accept);
    await tester.tap(accept);
    await tester.pumpAndSettle();
    expect(gateway.accepted, isTrue);
    expect(gate, findsNothing);
  });

  testWidgets('nobody is asked twice, signed out or offline', (tester) async {
    await pump(tester, _Gateway(accepted: true));
    expect(gate, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, _Gateway(), userId: null);
    expect(gate, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, _Gateway(offline: true), userId: 'u2');
    expect(gate, findsNothing);
  });
}
