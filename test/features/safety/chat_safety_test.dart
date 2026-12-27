import 'package:capy_vocab/features/safety/chat_safety.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway extends ChatSafetyGateway {
  bool on = true;
  final blocked = <String>{'u2'};
  final reports = <String>[];

  @override
  Future<({bool directMessages, List<({String id, String name})> blocked})>
      load() async => (
            directMessages: on,
            blocked: [for (final id in blocked) (id: id, name: 'Bình')],
          );

  @override
  Future<void> setDirectMessages(bool value) async => on = value;

  @override
  Future<void> setBlocked(String userId, bool value) async =>
      value ? blocked.add(userId) : blocked.remove(userId);

  @override
  Future<void> report(String reason,
          {String? userId, String? messageId}) async =>
      reports.add('$reason $userId $messageId');
}

void main() {
  testWidgets('messages can be turned off and a block lifted', (tester) async {
    final gateway = _Gateway();
    await tester.pumpWidget(ProviderScope(
      overrides: [chatSafetyProvider.overrideWithValue(gateway)],
      child: MaterialApp(
        home: Scaffold(
          body: ChatSafetySettings(
            iconBadge: ({required icon, required color}) => Icon(icon),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('direct-messages-switch')));
    await tester.pumpAndSettle();
    expect(gateway.on, isFalse);

    await tester.tap(find.text('Bỏ chặn'));
    await tester.pumpAndSettle();
    expect(gateway.blocked, isEmpty);
    expect(find.text('Bình'), findsNothing);
  });

  testWidgets('a report needs a reason and a block needs a yes',
      (tester) async {
    final gateway = _Gateway()..blocked.clear();
    bool? blocked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(children: [
            TextButton(
              onPressed: () => reportChat(context, gateway, messageId: 'm1'),
              child: const Text('report'),
            ),
            TextButton(
              onPressed: () async =>
                  blocked = await blockUser(context, gateway, 'u3'),
              child: const Text('block'),
            ),
          ]),
        ),
      ),
    ));

    await tester.tap(find.text('report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quảng cáo hoặc lừa đảo'));
    await tester.pumpAndSettle();
    expect(gateway.reports, ['spam null m1']);

    await tester.tap(find.text('block'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(blocked, isFalse);
    expect(gateway.blocked, isEmpty);

    await tester.tap(find.text('block'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-block')));
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(gateway.blocked, {'u3'});
  });
}
