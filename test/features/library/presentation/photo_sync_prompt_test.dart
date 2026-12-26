import 'package:capy_vocab/features/library/presentation/widgets/photo_sync_prompt.dart';
import 'package:capy_vocab/features/settings/presentation/providers/cloud_backup_consent_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<bool>> pump(WidgetTester tester,
      {required bool undecided}) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final choices = <bool>[];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        photoSyncUndecidedProvider.overrideWith((_) => Stream.value(undecided)),
        setCloudBackupConsentProvider
            .overrideWith((_) => (enabled) async => choices.add(enabled)),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: PhotoSyncPrompt()),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return choices;
  }

  testWidgets('hỏi rõ rồi mới bật đồng bộ', (tester) async {
    final choices = await pump(tester, undecided: true);
    expect(find.text(photoSyncExplanation), findsOneWidget);
    expect(choices, isEmpty);
    await tester.tap(find.byKey(const Key('photo-sync-turn-on')));
    await tester.pump();
    expect(choices, [true]);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('để sau thì ẩn và không gửi gì', (tester) async {
    final choices = await pump(tester, undecided: true);
    await tester.tap(find.byKey(const Key('photo-sync-later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-sync-prompt')), findsNothing);
    expect(choices, isEmpty);
  });

  testWidgets('máy đã chọn thì không hỏi lại', (tester) async {
    await pump(tester, undecided: false);
    expect(find.byKey(const Key('photo-sync-prompt')), findsNothing);
  });
}
