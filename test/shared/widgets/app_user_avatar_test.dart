import 'package:capy_vocab/features/pet_shop/presentation/art/pet_avatar.dart';
import 'package:capy_vocab/shared/widgets/app_user_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('user photo is requested and a failed load uses the default',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppUserAvatar(
            avatarUrl: 'https://example.com/avatar.png',
            size: 48,
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as NetworkImage).url, 'https://example.com/avatar.png');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('default-user-avatar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing avatar shows the default picture', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppUserAvatar(avatarUrl: null, size: 48),
        ),
      ),
    );

    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('default-user-avatar')), findsOneWidget);

    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(AppUserAvatar),
        matching: find.byType(Container),
      ),
    );
    final foreground = container.foregroundDecoration! as BoxDecoration;
    expect(foreground.borderRadius, BorderRadius.circular(24));
    expect(foreground.border, isNotNull);
  });

  testWidgets('invalid avatar URL shows the default picture', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppUserAvatar(avatarUrl: 'assets/demo-avatar.png', size: 48),
        ),
      ),
    );

    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('default-user-avatar')), findsOneWidget);
  });

  testWidgets('a chosen pet is drawn, never loaded', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppUserAvatar(avatarUrl: 'pet:pet_fox', size: 48),
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('default-user-avatar')), findsNothing);
    final painter = tester
        .widget<CustomPaint>(find.descendant(
          of: find.byType(AppUserAvatar),
          matching: find.byType(CustomPaint),
        ))
        .painter;
    expect((painter! as PetAvatarPainter).petId, 'pet_fox');
  });

  testWidgets('an unknown pet falls back to the default', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppUserAvatar(avatarUrl: 'pet:pet_nobody', size: 48),
        ),
      ),
    );
    expect(find.byKey(const Key('default-user-avatar')), findsOneWidget);
  });
}
