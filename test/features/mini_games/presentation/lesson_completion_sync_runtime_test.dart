import 'package:capy_vocab/features/mini_games/presentation/providers/lesson_completion_sync_provider.dart';
import 'package:capy_vocab/features/mini_games/presentation/widgets/lesson_completion_sync_runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('a visitor who is not signed in opens no database',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => Supabase.initialize(
          url: 'https://example.supabase.co',
          anonKey: 'test',
          debug: false,
        ));
    var opened = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        lessonCompletionSyncCoordinatorProvider.overrideWith((_) async {
          opened++;
          return null;
        }),
      ],
      child: const LessonCompletionSyncRuntime(child: SizedBox()),
    ));
    await tester.pump();
    // Not through the binding: that would also start the timers of Supabase.
    (tester.state(find.byType(LessonCompletionSyncRuntime))
            as WidgetsBindingObserver)
        .didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(opened, 0);
  });
}
