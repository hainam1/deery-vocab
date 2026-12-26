import 'dart:ui' show PointerDeviceKind;

import 'package:capy_vocab/core/constants/app_colors.dart';
import 'package:capy_vocab/core/services/social_backend.dart';
import 'package:capy_vocab/features/ai_scan/presentation/widgets/scan_paper_background.dart';
import 'package:capy_vocab/features/chat/application/operational_chat_coordinator.dart';
import 'package:capy_vocab/features/chat/data/operational_chat_database.dart';
import 'package:capy_vocab/features/chat/data/operational_chat_store.dart';
import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_overlay.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_correction_panel.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/groups/domain/group_models.dart';
import 'package:capy_vocab/features/groups/presentation/groups_provider.dart';
import 'package:capy_vocab/features/language_profile/application/language_profile_store.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../groups/groups_screen_test.dart' show ScreenGroupsRepository;
import 'operational_chat_coordinator_test.dart' show Gateway;

const _user = '10000000-0000-4000-8000-000000000001';
const _friend = '10000000-0000-4000-8000-000000000002';
const _conversation = '20000000-0000-0000-0000-000000000001';

void main() {
  final owner = ChatOwner(projectRef: SocialBackend.stagingRef, userId: _user);
  final conversation = ChatConversation(
    id: _conversation,
    peerId: _friend,
    lastMessageAt: DateTime.utc(2026, 9, 17, 12),
    lastMessageText: 'Bạn học tới đâu rồi?',
    unreadCount: 3,
  );
  final profile = ChatPeerProfile(
      id: _friend,
      displayName: 'Capy Mây',
      username: 'capy_may',
      avatarUrl: '');
  final message = OperationalChatMessage(
    id: '30000000-0000-0000-0000-000000000001',
    conversationId: _conversation,
    senderId: _friend,
    clientGeneratedId: '40000000-0000-0000-0000-000000000001',
    sourceLanguageCode: 'vi',
    clientCreatedAt: DateTime.utc(2026, 9, 17, 12),
    sentAt: DateTime.utc(2026, 9, 17, 12, 1),
    rawText: 'Giữ nguyên 📷 [Ảnh: demo.jpg] như nội dung text.',
    sendStatus: ChatSendStatus.sent,
  );
  final translation = OperationalChatTranslation(
    id: '50000000-0000-0000-0000-000000000001',
    messageId: message.id,
    targetLanguageCode: 'en',
    translatedText: 'Keep 📷 [Image: demo.jpg] as plain text.',
    provider: operationalChatTranslationProvider,
    model: operationalChatTranslationModel,
    promptVersion: operationalChatPromptVersion,
    translatorVersion: operationalChatTranslatorVersion,
    status: ChatTranslationStatus.succeeded,
    attemptCount: 1,
    createdAt: DateTime.utc(2026, 9, 17, 12, 1),
    updatedAt: DateTime.utc(2026, 9, 17, 12, 2),
    completedAt: DateTime.utc(2026, 9, 17, 12, 2),
  );

  Widget app({
    ValueChanged<String>? openConversation,
    String viewerNativeLanguageCode = 'vi',
    GoRouter? router,
    bool translate = true,
    OperationalChatCoordinator? coordinator,
    bool started = true,
    bool showBubble = true,
    Widget page = const Text('Trang chủ'),
    List<Override> overrides = const [],
  }) =>
      ProviderScope(
        overrides: [
          operationalChatEnabledProvider.overrideWithValue(true),
          operationalChatTranslationEnabledProvider
              .overrideWithValue(translate),
          operationalChatOwnerProvider.overrideWithValue(owner),
          operationalChatInboxProvider(owner)
              .overrideWith((_) => Stream.value([if (started) conversation])),
          operationalChatFriendsProvider(owner)
              .overrideWith((_) async => [_friend]),
          operationalChatPeerProfilesProvider(owner)
              .overrideWith((_) => Stream.value([profile])),
          operationalChatMessagesProvider((owner, _conversation))
              .overrideWith((_) => Stream.value([message])),
          operationalChatTranslationsProvider((owner, _conversation))
              .overrideWith((_) => Stream.value([translation])),
          operationalChatSourceProvider(owner)
              .overrideWith((_) => Stream.value(viewerNativeLanguageCode)),
          operationalChatStoreProvider(owner).overrideWith((_) async => null),
          if (coordinator != null)
            operationalChatCoordinatorProvider
                .overrideWith((_) async => coordinator),
          operationalChatProfileRefreshProvider(owner)
              .overrideWith((_) async {}),
          ...overrides,
        ],
        child: router != null
            ? MaterialApp.router(routerConfig: router)
            : MaterialApp(
                home: OperationalChatOverlay(
                  openConversation: openConversation,
                  showBubble: showBubble,
                  child: Scaffold(body: page),
                ),
              ),
      );

  testWidgets('hold text to pin it above chat, then unpin from the pin',
      (tester) async {
    final gateway = Gateway()..rows[message.id] = message;
    sqfliteFfiInit();
    final db = OperationalChatDatabase(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final store = OperationalChatStore(
        database: (await tester.runAsync(db.open))!, owner: owner);
    final runtime = OperationalChatCoordinator(
        store: store,
        remote: gateway,
        isCurrentSession: () => true,
        networkAvailable: () async => true,
        cachedSourceLanguageCode: () => 'vi');
    addTearDown(() async {
      await runtime.dispose();
      await store.dispose();
      await db.close();
    });
    await tester.pumpWidget(app(coordinator: runtime));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text(message.rawText).last);
    await tester.pumpAndSettle();
    expect(find.text('Lưu vào album'), findsNothing);
    await tester.tap(find.text('Ghim tin nhắn'));
    await tester.pumpAndSettle();
    expect(gateway.pins.containsKey(message.id), isTrue);
    await tester.longPress(find.byIcon(Icons.push_pin_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ ghim'));
    await tester.pumpAndSettle();
    expect(gateway.pins, isEmpty);
  });

  testWidgets('received photo has Save and Pin, own photo has only Pin',
      (tester) async {
    OperationalChatMessage photo(String author) => OperationalChatMessage(
          id: message.id,
          conversationId: _conversation,
          senderId: author,
          rawText: operationalChatAlbumImagePlaceholder,
          sourceLanguageCode: 'vi',
          clientGeneratedId: message.clientGeneratedId,
          clientCreatedAt: message.clientCreatedAt,
          sentAt: message.sentAt,
          sendStatus: ChatSendStatus.sent,
          albumImage: OperationalChatAlbumImage(
            sourcePhotoNoteId: message.id,
            objectPath: '$author/${message.id}/image.jpg',
            mimeType: 'image/jpeg',
            byteSize: 3,
            available: true,
          ),
        );
    for (final (sender, mayPin) in [
      (_friend, true),
      (_user, true),
      (_friend, false)
    ]) {
      final row = photo(sender);
      await tester.pumpWidget(app(overrides: [
        chatPinsProvider((owner, _conversation)).overrideWith(
            (_) async => (canPin: mayPin, pins: const <ChatPin>[])),
        operationalChatMessagesProvider((owner, _conversation))
            .overrideWith((_) => Stream.value([row])),
        operationalChatAlbumImageBytesProvider((owner, row.albumImage!))
            .overrideWith((_) async => throw StateError('not loaded')),
      ]));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('operational-chat-bubble')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Capy Mây'));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(ValueKey(row.id)));
      await tester.pumpAndSettle();
      expect(find.text('Lưu vào album'),
          sender == _user ? findsNothing : findsOneWidget);
      expect(
          find.text('Ghim tin nhắn'), mayPin ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
      'bubble shows unread, opens mailbox and opens conversation in-box',
      (tester) async {
    String? opened;
    await tester.pumpWidget(app(openConversation: (id) => opened = id));
    await tester.pump();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    expect(bubble, findsOneWidget);
    expect(tester.widget<Semantics>(bubble).properties.label,
        'Mở hộp thư chat, 3 tin nhắn chưa đọc');
    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(find.text('Hộp Thư Chat'), findsOneWidget);
    expect(
      tester.widget(find.byKey(const Key('chat-mailbox-close'))),
      isA<IconButton>(),
    );
    final frame = tester.widget<Container>(
      find.byKey(const Key('chat-mailbox-frame')),
    );
    expect(frame.padding, const EdgeInsets.all(3));
    expect((frame.decoration! as BoxDecoration).color, AppColors.ink);
    expect(frame.child, isA<ClipRRect>());
    expect(find.text('Capy Mây'), findsOneWidget);
    expect(find.text('Bạn học tới đâu rồi?'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    final badge = find
        .ancestor(
          of: find.byKey(const ValueKey('chat-unread-$_conversation')),
          matching: find.byType(Container),
        )
        .first;
    expect(tester.getSize(badge).height, lessThan(30));
    await tester.enterText(
        find.byKey(const Key('chat-mailbox-search')), 'không có');
    await tester.pump();
    expect(find.text('Capy Mây'), findsNothing);
    expect(find.text('Không tìm thấy bạn bè hoặc cuộc trò chuyện.'),
        findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('chat-mailbox-search')), 'capy mây');
    await tester.pump();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();
    expect(opened, _conversation);

    // In-box conversation view is rendered inside the box chat
    expect(
      tester.widget(find.byKey(const Key('chat-mailbox-back'))),
      isA<IconButton>(),
    );
    expect(
        find.text('Tin gốc luôn được giữ · bản dịch theo hồ sơ'), findsNothing);
    expect(
      find.text('Giữ nguyên 📷 [Ảnh: demo.jpg] như nội dung text.'),
      findsOneWidget,
    );
    expect(find.text('Tin gốc · Tiếng Việt'), findsOneWidget);
    expect(find.text('Bản dịch · Tiếng Anh'), findsOneWidget);
    expect(
        find.text('Keep 📷 [Image: demo.jpg] as plain text.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(ValueKey('chat-primary-${message.id}'))).dy,
      lessThan(tester
          .getTopLeft(find.byKey(ValueKey('chat-secondary-${message.id}')))
          .dy),
    );
    expect(find.byKey(const Key('chat-compose')), findsOneWidget);
    expect(
      tester
          .widget<ScanPaperBackground>(
            find.byKey(const Key('chat-paper-background')),
          )
          .backgroundColor,
      const Color(0xFFFCF9F0),
    );
    expect(find.byKey(const Key('chat-pick-image')), findsNothing);
    expect(find.byKey(const Key('chat-send')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('chat-send')),
        matching: find.byType(StickerButton),
      ),
      findsOneWidget,
    );

    // Tapping back button returns to the mailbox friend list
    await tester.tap(find.byKey(const Key('chat-mailbox-back')));
    await tester.pumpAndSettle();
    expect(find.text('Hộp Thư Chat'), findsOneWidget);
    expect(find.text('Capy Mây'), findsOneWidget);
  });

  testWidgets('only the message itself shows while translation is off',
      (tester) async {
    await tester.pumpWidget(app(translate: false));
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();
    expect(
      find.text('Giữ nguyên 📷 [Ảnh: demo.jpg] như nội dung text.'),
      findsOneWidget,
    );
    expect(find.textContaining('dịch'), findsNothing);
    expect(find.textContaining('Tin gốc'), findsNothing);
    expect(find.text('Keep 📷 [Image: demo.jpg] as plain text.'), findsNothing);
  });

  testWidgets('external Friends request opens conversation directly in mailbox',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.text('Trang chủ')),
    );

    container.read(operationalChatMailboxControllerProvider.notifier).open(
          owner: owner,
          conversationId: _conversation,
          peerId: _friend,
        );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chat-mailbox-frame')), findsOneWidget);
    expect(find.byKey(const Key('chat-mailbox-back')), findsOneWidget);
    expect(find.text('Capy Mây'), findsOneWidget);
    expect(find.byKey(const Key('chat-compose')), findsOneWidget);
    expect(find.text('Trò chuyện · Staging'), findsNothing);
  });

  testWidgets('a chat opened from Friends is not reopened by the bubble',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    final mailbox = ProviderScope.containerOf(
      tester.element(find.text('Trang chủ')),
    ).read(operationalChatMailboxControllerProvider.notifier);
    void openFromFriends() => mailbox.open(
          owner: owner,
          conversationId: _conversation,
          peerId: _friend,
        );

    openFromFriends();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-mailbox-close-conv')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    expect(find.text('Hộp Thư Chat'), findsOneWidget);
    expect(find.byKey(const Key('chat-compose')), findsNothing);

    // The same friend can still be opened again, even with the box open.
    openFromFriends();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-compose')), findsOneWidget);
  });

  testWidgets('system Back leaves the conversation, then the box, then the app',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/below/top',
      routes: [
        ShellRoute(
          builder: (_, __, child) => OperationalChatOverlay(child: child),
          routes: [
            GoRoute(
              path: '/below',
              builder: (_, __) => const Scaffold(body: Text('Màn dưới')),
              routes: [
                GoRoute(
                  path: 'top',
                  builder: (_, __) => const Scaffold(body: Text('Trang chủ')),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(app(router: router));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-compose')), findsOneWidget);

    // A dialog above the box keeps its own Back.
    showDialog<void>(
      context: tester.element(find.byKey(const Key('chat-compose'))),
      builder: (_) => const AlertDialog(title: Text('Hộp thoại')),
    ).ignore();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Hộp thoại'), findsNothing);
    expect(find.byKey(const Key('chat-compose')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-compose')), findsNothing);
    expect(find.text('Hộp Thư Chat'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-mailbox-frame')), findsNothing);
    expect(find.text('Trang chủ'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Màn dưới'), findsOneWidget);
  });

  testWidgets(
      'same shared row follows each viewer language without UI overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(app(viewerNativeLanguageCode: 'en'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();

    final primary = find.byKey(ValueKey('chat-primary-${message.id}'));
    final secondary = find.byKey(ValueKey('chat-secondary-${message.id}'));
    expect(primary, findsOneWidget);
    expect(secondary, findsOneWidget);
    expect(find.descendant(of: primary, matching: find.text(message.rawText)),
        findsOneWidget);
    expect(
      find.descendant(
          of: secondary, matching: find.text(translation.translatedText!)),
      findsOneWidget,
    );
    expect(
        find.bySemanticsLabel(RegExp('Dòng chính, Tin gốc')), findsOneWidget);
    expect(tester.getRect(find.byKey(const Key('chat-send'))).right,
        lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets(
      'archived group is listed and opens as read-only without correction',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final semantics = tester.ensureSemantics();
    const groupId = '60000000-0000-4000-8000-000000000001';
    final groupConversation = ChatConversation.group(
      id: '60000000-0000-0000-0000-000000000002',
      groupId: groupId,
      title: 'Lớp Anh văn A',
      memberCount: 4,
      groupArchived: true,
      unreadCount: 1,
    );
    final groupMessage = OperationalChatMessage(
      id: '60000000-0000-0000-0000-000000000003',
      conversationId: groupConversation.id,
      senderId: _friend,
      clientGeneratedId: '60000000-0000-0000-0000-000000000004',
      sourceLanguageCode: 'vi',
      clientCreatedAt: DateTime.utc(2026, 10, 17),
      sentAt: DateTime.utc(2026, 10, 17),
      rawText: 'Chào cả lớp',
      sendStatus: ChatSendStatus.sent,
    );
    final classes = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'student',
        teacherVerificationStatus: 'none',
        canManageGroups: true,
      ),
      groups: [
        LearningGroupSummary(
          id: groupId,
          title: 'Lớp Anh văn A',
          description: '',
          status: LearningGroupStatus.archived,
          role: LearningGroupRole.student,
          membershipStatus: LearningGroupMembershipStatus.active,
          isMuted: false,
          activeStudentCount: 3,
          pendingStudentCount: 0,
          updatedAt: DateTime.utc(2026, 10, 17),
        ),
      ],
    );
    addTearDown(classes.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        operationalChatEnabledProvider.overrideWithValue(true),
        operationalChatOwnerProvider.overrideWithValue(owner),
        operationalChatInboxProvider(owner)
            .overrideWith((_) => Stream.value([groupConversation])),
        groupsRepositoryProvider.overrideWith((_, __) async => classes),
        operationalChatFriendsProvider(owner).overrideWith((_) async => []),
        operationalChatPeerProfilesProvider(owner)
            .overrideWith((_) => Stream.value([profile])),
        operationalChatMessagesProvider((owner, groupConversation.id))
            .overrideWith((_) => Stream.value([groupMessage])),
        operationalChatTranslationsProvider((owner, groupConversation.id))
            .overrideWith((_) => Stream.value([])),
        operationalChatSourceProvider(owner)
            .overrideWith((_) => Stream.value('vi')),
        operationalChatStoreProvider(owner).overrideWith((_) async => null),
        operationalChatProfileRefreshProvider(owner).overrideWith((_) async {}),
      ],
      child: const MaterialApp(
        home: OperationalChatOverlay(
          child: Scaffold(body: Text('Trang chủ')),
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    expect(find.text('Lớp Anh văn A'), findsOneWidget);

    await tester.tap(find.text('Lớp Anh văn A'));
    await tester.pumpAndSettle();

    expect(find.text('4 thành viên'), findsOneWidget);
    expect(find.text('Capy Mây'), findsOneWidget);
    expect(
        find.byKey(const Key('chat-mailbox-group-read-only')), findsOneWidget);
    expect(find.byType(OperationalChatCorrectionPanel), findsNothing);
    expect(
        tester.widget<TextField>(find.byKey(const Key('chat-compose'))).enabled,
        isFalse);
    expect(find.bySemanticsLabel('Gửi tin nhắn'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The settings of a class open from its chat.
    await tester.tap(find.byKey(const Key('chat-mailbox-social-group-manage')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('group-dashboard-list')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('sending keeps the field ready and Enter sends on a computer',
      (tester) async {
    final gateway = Gateway();
    late OperationalChatDatabase local;
    late OperationalChatStore store;
    late OperationalChatCoordinator coordinator;
    await tester.runAsync(() async {
      sqfliteFfiInit();
      local = OperationalChatDatabase(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      store = OperationalChatStore(database: await local.open(), owner: owner);
      await store.cacheConversation(conversation);
      coordinator = OperationalChatCoordinator(
          store: store,
          remote: gateway,
          isCurrentSession: () => true,
          networkAvailable: () async => true,
          cachedSourceLanguageCode: () => 'vi');
    });
    Future<List<String>> written() async => [
          for (final m
              in (await tester.runAsync(() => store.messages(_conversation)))!)
            m.rawText
        ];
    Future<void> settle() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
    }

    await tester.pumpWidget(app(translate: false, coordinator: coordinator));
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('chat-compose'));
    final focus = tester.widget<TextField>(field).focusNode!;

    await tester.enterText(field, 'Tin một');
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-send')));
    await settle();
    expect(focus.hasFocus, isTrue);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);

    await tester.enterText(field, 'Tin hai');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle();
    expect(await written(), ['Tin một', 'Tin hai']);
    expect(focus.hasFocus, isTrue);

    // Shift+Enter, and an Enter that accepts a word being composed, do not send.
    await tester.enterText(field, 'Tin ba');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: 'にほん',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle();
    expect(await written(), hasLength(2));

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await coordinator.dispose();
      await store.dispose();
      await local.close();
    });
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('a first chat loads a missing profile and names what is wrong',
      (tester) async {
    final gateway = Gateway();
    final languages = MemoryLanguageProfileStore();
    final server = _Profiles();
    late OperationalChatDatabase local;
    late OperationalChatStore store;
    late OperationalChatCoordinator coordinator;
    await tester.runAsync(() async {
      sqfliteFfiInit();
      local = OperationalChatDatabase(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      store = OperationalChatStore(database: await local.open(), owner: owner);
      coordinator = OperationalChatCoordinator(
          store: store,
          remote: gateway,
          isCurrentSession: () => true,
          networkAvailable: () async => true,
          cachedSourceLanguageCode: () =>
              languages.profileFor(_user)?.nativeLanguageCode);
    });
    final opened = <String>[];
    await tester.pumpWidget(app(
      started: false,
      coordinator: coordinator,
      openConversation: opened.add,
      overrides: [
        currentLanguageProfileUserIdProvider.overrideWithValue(_user),
        languageProfileStoreProvider.overrideWithValue(languages),
        languageProfileRepositoryProvider.overrideWithValue(server),
      ],
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    Future<void> tryToChat() async {
      ScaffoldMessenger.of(tester.element(find.text('Capy Mây')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Capy Mây'));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
      }
    }

    await tryToChat();
    expect(find.text('Cần cấu hình ngôn ngữ trong Cài đặt.'), findsOneWidget);

    server.offline = true;
    await tryToChat();
    expect(find.text('Chưa kết nối được. Kiểm tra mạng rồi thử lại.'),
        findsOneWidget);
    expect(gateway.opens, 0);

    // The profile now exists on the server; no restart is needed.
    server
      ..offline = false
      ..profile = const LanguageProfile(
          userId: _user, nativeLanguageCode: 'vi', learningLanguageCode: 'en');
    gateway.denyOpen = true;
    await tryToChat();
    expect(find.textContaining('hai bạn cần đang là bạn bè'), findsOneWidget);

    gateway.denyOpen = false;
    await tryToChat();
    expect(gateway.opens, 2);
    expect(opened, hasLength(1));

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await coordinator.dispose();
      await store.dispose();
      await local.close();
    });
  });

  testWidgets('mailbox exposes the social group creator with accepted friends',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.tap(find.byKey(const Key('operational-chat-bubble')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-mailbox-create-group')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('social-group-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('social-group-member-$_friend')),
        findsOneWidget);
    expect(find.byKey(const Key('social-group-create')), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-mailbox-frame')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mailbox has no chatbot and idle bubble retreats to edge',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    final before = tester.getCenter(bubble);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getCenter(bubble).dx, greaterThan(before.dx));

    await tester.tapAt(const Offset(797, 450));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-mailbox-search')), findsOneWidget);
    expect(find.byKey(const Key('chat-ai-card')), findsNothing);
    expect(find.byKey(const Key('chatbot-window')), findsNothing);
  });

  testWidgets(
      'a desktop window keeps a larger bubble in the bottom right corner',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    const corner = Rect.fromLTWH(1920 - 20 - 64, 1000 - 20 - 64, 64, 64);
    expect(tester.getRect(bubble), corner);

    await tester.pump(const Duration(seconds: 6));
    await tester.drag(bubble, const Offset(-600, -300));
    await tester.pumpAndSettle();
    expect(tester.getRect(bubble), corner);

    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-mailbox-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 1920.0]) {
    testWidgets('scrolling tucks the bubble into the edge at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
        page: ListView(children: const [SizedBox(height: 4000)]),
      ));
      await tester.pumpAndSettle();
      final bubble = find.byKey(const Key('operational-chat-bubble'));
      expect(tester.getRect(bubble).right, lessThan(width),
          reason: 'an unread message brings it out');
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(bubble).left, width - 30);

      // What is left of it still opens the chat.
      await tester.tapAt(Offset(width - 15, tester.getCenter(bubble).dy));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-mailbox-search')), findsOneWidget);
    });
  }

  testWidgets('on a desktop the quiet bubble rests beside the page',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(started: false));
    await tester.pumpAndSettle();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    expect(tester.getRect(bubble).left, 1280 - 30);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(Offset(1270, tester.getCenter(bubble).dy));
    await tester.pumpAndSettle();
    expect(tester.getRect(bubble).right, 1280);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tester.getRect(bubble).left, 1280 - 30);
  });

  testWidgets('pages with buttons in the corner have no bubble',
      (tester) async {
    await tester.pumpWidget(app(showBubble: false));
    await tester.pump();
    expect(find.byKey(const Key('operational-chat-bubble')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bubble can be dragged and docks to the nearest edge',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    final before = tester.getCenter(bubble);
    await tester.drag(bubble, const Offset(-700, -160));
    await tester.pumpAndSettle();
    final docked = tester.getCenter(bubble);
    expect(docked.dx, lessThan(before.dx));
    expect(docked.dx, lessThan(80));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getCenter(bubble).dx, lessThan(docked.dx));
  });

  testWidgets('bubble follows pointer in real time while user holds and drags',
      (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    final initialPos = tester.getCenter(bubble);

    // Start gesture and move past touch slop
    final gesture = await tester.startGesture(initialPos);
    await tester.pump();
    await gesture.moveBy(const Offset(-25, -20));
    await tester.pump();

    // Now actively drag by (-80, -60)
    await gesture.moveBy(const Offset(-80, -60));
    await tester.pump(); // without pumpAndSettle, position updates immediately

    final currentPos = tester.getCenter(bubble);
    expect((currentPos.dx - (initialPos.dx - 80)).abs(), lessThan(5.0));
    expect((currentPos.dy - (initialPos.dy - 60)).abs(), lessThan(5.0));

    // Finish gesture (snaps to edge on release)
    await gesture.up();
    await tester.pumpAndSettle();
    final dockedPos = tester.getCenter(bubble);
    expect(dockedPos.dx, isNot(equals(currentPos.dx)));
  });

  testWidgets('chat mailbox can be dragged across screen by its header',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(app());
    await tester.pump();
    final bubble = find.byKey(const Key('operational-chat-bubble'));
    await tester.tap(bubble);
    await tester.pumpAndSettle();

    final headerTitle = find.text('Hộp Thư Chat');
    expect(headerTitle, findsOneWidget);
    final initialPos = tester.getTopLeft(headerTitle);

    // Drag the header to the left and up
    await tester.drag(headerTitle, const Offset(-120, -50));
    await tester.pump();

    final draggedPos = tester.getTopLeft(headerTitle);
    expect(draggedPos.dx, lessThan(initialPos.dx));
    expect(draggedPos.dy, lessThan(initialPos.dy));

    // Drag down to verify downward movement
    await tester.drag(headerTitle, const Offset(60, 100));
    await tester.pump();
    final draggedDownPos = tester.getTopLeft(headerTitle);
    expect(draggedDownPos.dy, greaterThan(draggedPos.dy));

    // Open conversation directly from the open mailbox to verify dragging in conversation view
    await tester.tap(find.text('Capy Mây'));
    await tester.pumpAndSettle();

    final convHeaderTitle = find.text('Capy Mây');
    expect(convHeaderTitle, findsOneWidget);
    final convInitialPos = tester.getTopLeft(convHeaderTitle);
    await tester.drag(convHeaderTitle, const Offset(-100, -30));
    await tester.pump();
    final convDraggedPos = tester.getTopLeft(convHeaderTitle);
    expect(convDraggedPos.dx, lessThan(convInitialPos.dx));
    expect(convDraggedPos.dy, lessThan(convInitialPos.dy));

    // Close conversation button works
    final convCloseBtn = find.byKey(const Key('chat-mailbox-close-conv'));
    await tester.tap(convCloseBtn);
    await tester.pumpAndSettle();
    expect(find.text('Capy Mây'), findsNothing);
  });
}

final class _Profiles implements LanguageProfileRepository {
  LanguageProfile? profile;
  bool offline = false;

  @override
  Future<LanguageProfile?> load(String userId) async {
    if (offline) throw Exception('offline');
    return profile;
  }

  @override
  Future<void> save(LanguageProfile profile) async => this.profile = profile;
}
