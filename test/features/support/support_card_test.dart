import 'package:capy_vocab/features/support/support_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('the card opens the QR code and closes again', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(const SupportCard(visible: true)));
    await tester.tap(find.byKey(const Key('support-card')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Mã QR chuyển khoản cho nhà phát triển'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the installed apps show nothing', (tester) async {
    await tester.pumpWidget(app(const SupportCard()));
    expect(find.byKey(const Key('support-card')), findsNothing);
  });
}
