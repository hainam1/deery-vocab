import 'package:capy_vocab/features/chat/data/operational_chat_supabase_gateway.dart';
import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_overlay.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/chat/presentation/operational_social_group_creator.dart';
import 'package:capy_vocab/features/chat/presentation/operational_social_group_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _ownerUser = '10000000-0000-0000-0000-000000000001';
const _memberUser = '10000000-0000-0000-0000-000000000002';
const _otherUser = '10000000-0000-0000-0000-000000000003';
const _groupConvId = '20000000-0000-0000-0000-000000000001';

void main() {
  final owner = ChatOwner(
    projectRef: OperationalChatSupabaseGateway.stagingRef,
    userId: _ownerUser,
  );
  final memberViewer = ChatOwner(
    projectRef: OperationalChatSupabaseGateway.stagingRef,
    userId: _memberUser,
  );

  final activeSocialGroup = ChatConversation.group(
    id: _groupConvId,
    groupId: _groupConvId,
    title: 'Nhóm học từ vựng',
    socialOwnerId: _ownerUser,
    memberCount: 3,
    groupArchived: false,
    unreadCount: 0,
  );

  final closedSocialGroup = ChatConversation.group(
    id: _groupConvId,
    groupId: _groupConvId,
    title: 'Nhóm học từ vựng (Đã đóng)',
    socialOwnerId: _ownerUser,
    memberCount: 3,
    groupArchived: true,
    unreadCount: 0,
  );

  final ownerProfile = ChatPeerProfile(
    id: _ownerUser,
    displayName: 'Capy Trưởng',
    username: 'capy_leader',
    avatarUrl: '',
  );

  final memberProfile = ChatPeerProfile(
    id: _memberUser,
    displayName: 'Capy Học Viên',
    username: 'capy_student',
    avatarUrl: '',
  );

  final otherProfile = ChatPeerProfile(
    id: _otherUser,
    displayName: 'Capy Bạn Bè',
    username: 'capy_friend',
    avatarUrl: '',
  );

  final membersList = [
    SocialChatMember(
      conversationId: _groupConvId,
      profile: memberProfile,
      isOwner: false,
    ),
    SocialChatMember(
      conversationId: _groupConvId,
      profile: otherProfile,
      isOwner: false,
    ),
    SocialChatMember(
      conversationId: _groupConvId,
      profile: ownerProfile,
      isOwner: true,
    ),
  ];

  Widget testApp({
    required ChatOwner currentOwner,
    required Widget child,
    List<SocialChatMember>? members,
    List<String>? friends,
    List<ChatPeerProfile>? profiles,
  }) {
    return ProviderScope(
      overrides: [
        operationalChatEnabledProvider.overrideWithValue(true),
        operationalChatOwnerProvider.overrideWithValue(currentOwner),
        operationalSocialChatMembersProvider((currentOwner, _groupConvId))
            .overrideWith((_) async => members ?? membersList),
        operationalChatFriendsProvider(currentOwner)
            .overrideWith((_) async => friends ?? [_memberUser, _otherUser]),
        operationalChatPeerProfilesProvider(currentOwner).overrideWith((_) =>
            Stream.value(
                profiles ?? [ownerProfile, memberProfile, otherProfile])),
        operationalChatSourceProvider(currentOwner)
            .overrideWith((_) => Stream.value('vi')),
        operationalChatStoreProvider(currentOwner)
            .overrideWith((_) async => null),
        operationalChatProfileRefreshProvider(currentOwner)
            .overrideWith((_) async {}),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Nunito'),
        home: Scaffold(body: child),
      ),
    );
  }

  group('Sheet Thông tin nhóm UI', () {
    testWidgets(
        'Header hiển thị tên nhóm, x/20 thành viên, và status badge Đang hoạt động',
        (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: OperationalSocialGroupSheet(
          owner: owner,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Nhóm học từ vựng'), findsOneWidget);
      expect(find.text('3/20 thành viên'), findsOneWidget);
      expect(find.text('Đang hoạt động'), findsOneWidget);
      expect(find.bySemanticsLabel('Đóng thông tin nhóm'), findsOneWidget);
    });

    testWidgets('Header hiển thị badge Đã đóng khi nhóm bị lưu trữ',
        (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: OperationalSocialGroupSheet(
          owner: owner,
          conversation: closedSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Đã đóng'), findsOneWidget);
    });

    testWidgets(
        'Danh sách sắp xếp Chủ nhóm lên đầu, sau đó đến Bạn, kèm đúng badge vai trò',
        (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: memberViewer,
        child: OperationalSocialGroupSheet(
          owner: memberViewer,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      // Check badges exist
      expect(find.text('Chủ nhóm'), findsOneWidget);
      expect(find.text('Bạn'), findsOneWidget);

      // Verify vertical ordering: Owner -> Self (memberViewer) -> Other
      final ownerFinder =
          find.byKey(const ValueKey('social-group-profile-$_ownerUser'));
      final selfFinder =
          find.byKey(const ValueKey('social-group-profile-$_memberUser'));
      final otherFinder =
          find.byKey(const ValueKey('social-group-profile-$_otherUser'));

      expect(ownerFinder, findsOneWidget);
      expect(selfFinder, findsOneWidget);
      expect(otherFinder, findsOneWidget);

      final ownerY = tester.getTopLeft(ownerFinder).dy;
      final selfY = tester.getTopLeft(selfFinder).dy;
      final otherY = tester.getTopLeft(otherFinder).dy;

      expect(ownerY, lessThan(selfY));
      expect(selfY, lessThan(otherY));
    });

    testWidgets('Owner thấy Đổi tên và Đóng nhóm', (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: OperationalSocialGroupSheet(
          owner: owner,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('social-group-rename')), findsOneWidget);
      expect(find.byKey(const Key('social-group-close')), findsOneWidget);
      expect(find.byKey(const Key('social-group-leave')), findsNothing);
    });

    testWidgets('Member thấy Rời nhóm', (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: memberViewer,
        child: OperationalSocialGroupSheet(
          owner: memberViewer,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('social-group-rename')), findsNothing);
      expect(find.byKey(const Key('social-group-close')), findsNothing);
      expect(find.byKey(const Key('social-group-leave')), findsOneWidget);
    });

    testWidgets(
        'Dialog đổi tên: đếm ký tự (x/80), disable nút Lưu khi rỗng hoặc trùng tên cũ',
        (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: OperationalSocialGroupSheet(
          owner: owner,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('social-group-rename')));
      await tester.pumpAndSettle();

      expect(find.text('Đổi tên nhóm'), findsWidgets);
      expect(find.text('16/80'), findsOneWidget); // 'Nhóm học từ vựng' length

      final saveButton = find.byKey(const Key('social-group-rename-confirm'));
      expect(saveButton, findsOneWidget);
      // Currently same name as currentTitle => disabled
      expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);

      // Type an empty name => disabled
      await tester.enterText(
          find.byKey(const Key('social-group-rename-input')), '   ');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);

      // Type a new valid name => enabled
      await tester.enterText(find.byKey(const Key('social-group-rename-input')),
          'Tên mới siêu hay');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
      expect(find.text('16/80'), findsOneWidget);
    });

    testWidgets(
        'Responsive ở màn hình 360dp với text scale 1.3 không bị overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: OperationalSocialGroupSheet(
          owner: owner,
          conversation: activeSocialGroup,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Nhóm học từ vựng'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Màn tạo nhóm UI', () {
    testWidgets(
        'Hiển thị tìm kiếm bạn bè, chip người đã chọn, và lý do disable nút tạo',
        (tester) async {
      await tester.pumpWidget(testApp(
        currentOwner: owner,
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () =>
                showOperationalSocialGroupCreator(context, owner: owner),
            child: const Text('Mở tạo nhóm'),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mở tạo nhóm'));
      await tester.pumpAndSettle();

      expect(find.text('Tạo nhóm chat mới'), findsOneWidget);
      expect(find.byKey(const Key('social-group-title')), findsOneWidget);

      // Initially disabled reason because title is empty
      expect(find.text('Nhập tên nhóm để tiếp tục.'), findsOneWidget);
      expect(
          tester
              .widget<FilledButton>(
                  find.byKey(const Key('social-group-create')))
              .onPressed,
          isNull);

      // Enter group title
      await tester.enterText(
          find.byKey(const Key('social-group-title')), 'Nhóm siêu vui');
      await tester.pumpAndSettle();

      // Disabled reason changes to selecting at least 1 friend
      expect(find.text('Chọn ít nhất 1 bạn bè để lập nhóm.'), findsOneWidget);

      // Check one friend
      await tester
          .tap(find.byKey(const ValueKey('social-group-member-$_memberUser')));
      await tester.pumpAndSettle();

      // Selected friend chip appears and counter shows 1/19
      expect(find.text('Đã chọn 1/19 bạn bè'), findsOneWidget);
      expect(find.byType(InputChip), findsOneWidget);

      // Search filters friends
      await tester.enterText(
          find.widgetWithText(TextField, 'Tìm kiếm bạn bè...'), 'Bạn Bè');
      await tester.pumpAndSettle();

      expect(
          find.descendant(
              of: find.byType(CheckboxListTile),
              matching: find.text('Capy Bạn Bè')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(CheckboxListTile),
              matching: find.text('Capy Học Viên')),
          findsNothing);
    });
  });

  group('Khung chat nhóm UI', () {
    testWidgets(
        'Header cho phép chạm vào tên/avatar nhóm để mở sheet thông tin',
        (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          operationalChatEnabledProvider.overrideWithValue(true),
          operationalChatOwnerProvider.overrideWithValue(owner),
          operationalChatInboxProvider(owner)
              .overrideWith((_) => Stream.value([activeSocialGroup])),
          operationalChatFriendsProvider(owner)
              .overrideWith((_) async => [_memberUser]),
          operationalChatPeerProfilesProvider(owner)
              .overrideWith((_) => Stream.value([ownerProfile, memberProfile])),
          operationalChatMessagesProvider((owner, activeSocialGroup.id))
              .overrideWith((_) => Stream.value([])),
          operationalChatTranslationsProvider((owner, activeSocialGroup.id))
              .overrideWith((_) => Stream.value([])),
          operationalChatSourceProvider(owner)
              .overrideWith((_) => Stream.value('vi')),
          operationalChatStoreProvider(owner).overrideWith((_) async => null),
          operationalChatProfileRefreshProvider(owner)
              .overrideWith((_) async {}),
          operationalSocialChatMembersProvider((owner, activeSocialGroup.id))
              .overrideWith((_) async => membersList),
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

      await tester.tap(find.text('Nhóm học từ vựng'));
      await tester.pumpAndSettle();

      // Tapping the group header area opens the social group sheet
      final groupHeaderTap =
          find.byKey(const Key('chat-mailbox-header-group-tap'));
      expect(groupHeaderTap, findsOneWidget);
      await tester.tap(groupHeaderTap);
      await tester.pumpAndSettle();

      // Group sheet is open!
      expect(find.text('Thành viên nhóm'), findsOneWidget);
    });

    testWidgets(
        'Nhóm đã đóng: composer bị khóa kèm banner giải thích và giữ nguyên lịch sử',
        (tester) async {
      final oldMessage = OperationalChatMessage(
        id: '40000000-0000-0000-0000-000000000001',
        conversationId: closedSocialGroup.id,
        senderId: _memberUser,
        clientGeneratedId: '50000000-0000-0000-0000-000000000001',
        sourceLanguageCode: 'vi',
        clientCreatedAt: DateTime.utc(2026, 11, 1),
        sentAt: DateTime.utc(2026, 11, 1),
        rawText: 'Tin nhắn cũ trong nhóm đã đóng',
        sendStatus: ChatSendStatus.sent,
      );

      await tester.pumpWidget(ProviderScope(
        overrides: [
          operationalChatEnabledProvider.overrideWithValue(true),
          operationalChatOwnerProvider.overrideWithValue(owner),
          operationalChatInboxProvider(owner)
              .overrideWith((_) => Stream.value([closedSocialGroup])),
          operationalChatFriendsProvider(owner)
              .overrideWith((_) async => [_memberUser]),
          operationalChatPeerProfilesProvider(owner)
              .overrideWith((_) => Stream.value([ownerProfile, memberProfile])),
          operationalChatMessagesProvider((owner, closedSocialGroup.id))
              .overrideWith((_) => Stream.value([oldMessage])),
          operationalChatTranslationsProvider((owner, closedSocialGroup.id))
              .overrideWith((_) => Stream.value([])),
          operationalChatSourceProvider(owner)
              .overrideWith((_) => Stream.value('vi')),
          operationalChatStoreProvider(owner).overrideWith((_) async => null),
          operationalChatProfileRefreshProvider(owner)
              .overrideWith((_) async {}),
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

      await tester.tap(find.text('Nhóm học từ vựng (Đã đóng)'));
      await tester.pumpAndSettle();

      // Old message history preserved
      expect(find.text('Tin nhắn cũ trong nhóm đã đóng'), findsOneWidget);

      // Explanatory read-only banner visible with lock
      expect(find.byKey(const Key('chat-mailbox-group-read-only')),
          findsOneWidget);
      expect(find.text('Nhóm đã đóng · lịch sử chỉ đọc.'), findsOneWidget);

      // Composer is locked
      final composerInput =
          tester.widget<TextField>(find.byKey(const Key('chat-compose')));
      expect(composerInput.enabled, isFalse);
    });
  });
}
