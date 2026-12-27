import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../safety/chat_safety.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/web_update/web_update.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../../shared/widgets/app_user_avatar.dart';
import '../../../shared/widgets/sticker_button.dart';
import '../../ai_scan/presentation/widgets/scan_paper_background.dart';
import '../../groups/domain/group_models.dart' show GroupOwner;
import '../../groups/presentation/group_management_sheet.dart';
import '../../groups/presentation/class_notice_card.dart';
import '../../groups/presentation/photo_homework_banner.dart';
import '../../language_profile/presentation/language_profile_provider.dart';
import '../../pet_shop/presentation/art/pet_avatar.dart';
import '../domain/operational_chat.dart';
import 'operational_chat_message_body.dart';
import 'chat_message_actions.dart';
import 'operational_chat_correction_panel.dart';
import 'operational_chat_album_image_message.dart';
import 'operational_chat_album_image_picker.dart';
import 'operational_chat_provider.dart';
import 'operational_social_group_sheet.dart';
import 'operational_social_group_creator.dart';
import '../../../core/i18n/tr.dart';

const _bubbleSize = 54.0;

/// Next to the side menu the bubble is larger. It rests in the edge, beside the
/// page, and comes out for the mouse and for unread messages.
const _desktopBubbleSize = 64.0;
const _desktopBubbleInset = 20.0;

/// What stays in sight of a bubble tucked into the edge.
const _peekWidth = 30.0;
const _edgeInset = 8.0;
const _idleDelay = Duration(seconds: 5);
// AppColors.cream blended 30% toward white.
const _conversationPaperColor = Color(0xFFFCF9F0);
const _messageStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 14,
  fontWeight: FontWeight.w600,
);

/// Global AssistiveTouch-style entry point for operational chat.
class OperationalChatOverlay extends ConsumerStatefulWidget {
  const OperationalChatOverlay({
    required this.child,
    this.openConversation,
    this.showBubble = true,
    super.key,
  });

  final Widget child;

  /// False where the bubble would cover the buttons of a page.
  final bool showBubble;
  final ValueChanged<String>? openConversation;

  @override
  ConsumerState<OperationalChatOverlay> createState() =>
      _OperationalChatOverlayState();
}

class _OperationalChatOverlayState
    extends ConsumerState<OperationalChatOverlay> {
  Offset? _position;
  Timer? _idleTimer;
  bool _panelOpen = false;
  bool _peeking = false;
  bool _hovered = false;
  bool _dockRight = true;
  bool _isDraggingBubble = false;
  Offset _mailboxDragOffset = Offset.zero;

  @override
  void dispose() {
    _idleTimer?.cancel();
    super.dispose();
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    if (_panelOpen || _isDraggingBubble) return;
    _idleTimer = Timer(_idleDelay, () {
      // A desktop has room for it; there only a scroll tucks it away.
      if (!mounted ||
          MediaQuery.sizeOf(context).width >= ResponsiveBreakpoints.tabletMax) {
        return;
      }
      setState(() => _peeking = true);
    });
  }

  Offset _clamp(Offset value, Size size, EdgeInsets safe) => Offset(
        value.dx.clamp(
          safe.left + _edgeInset,
          math.max(safe.left + _edgeInset,
              size.width - safe.right - _bubbleSize - _edgeInset),
        ),
        value.dy.clamp(
          safe.top + _edgeInset,
          math.max(safe.top + _edgeInset,
              size.height - safe.bottom - _bubbleSize - 88),
        ),
      );

  /// The bubble makes way for a page that is being read, until it is used.
  bool _tuckAway(ScrollUpdateNotification notification) {
    if (!_peeking &&
        !_panelOpen &&
        !_isDraggingBubble &&
        notification.metrics.axis == Axis.vertical &&
        (notification.scrollDelta ?? 0) != 0) {
      _idleTimer?.cancel();
      setState(() => _peeking = true);
    }
    return false;
  }

  void _openPanel() {
    _idleTimer?.cancel();
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _isDraggingBubble = false;
      _peeking = false;
      _panelOpen = true;
    });
  }

  void _closePanel() {
    ref.read(operationalChatMailboxControllerProvider.notifier).clear();
    setState(() {
      _panelOpen = false;
      _hovered = false;
      _isDraggingBubble = false;
      _mailboxDragOffset = Offset.zero;
    });
    _restartIdleTimer();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(operationalChatLibraryDeletionBridgeProvider);
    final enabled = ref.watch(operationalChatEnabledProvider);
    final owner = enabled ? ref.watch(operationalChatOwnerProvider) : null;
    ref.listen<OperationalChatMailboxRequest?>(
      operationalChatMailboxControllerProvider,
      (_, request) {
        if (request == null || request.owner != owner) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              request.owner != ref.read(operationalChatOwnerProvider)) {
            return;
          }
          _idleTimer?.cancel();
          setState(() {
            _isDraggingBubble = false;
            _peeking = false;
            _panelOpen = true;
          });
        });
      },
    );
    if (owner == null) {
      _idleTimer?.cancel();
      return widget.child;
    }
    final inbox = ref.watch(operationalChatInboxProvider(owner));
    final mailboxRequest = ref.watch(operationalChatMailboxControllerProvider);
    final unread = inbox.asData?.value.fold<int>(
            0, (total, conversation) => total + conversation.unreadCount) ??
        0;
    if (!_panelOpen && !_peeking && !_isDraggingBubble && _idleTimer == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _idleTimer == null &&
            !_panelOpen &&
            !_peeking &&
            !_isDraggingBubble) {
          _restartIdleTimer();
        }
      });
    }

    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      final safe = MediaQuery.paddingOf(context);
      final viewInsets = MediaQuery.viewInsetsOf(context);
      final desktop = size.width >= ResponsiveBreakpoints.tabletMax;
      final initial = Offset(
        size.width - safe.right - _bubbleSize - _edgeInset,
        size.height - safe.bottom - _bubbleSize - 116,
      );
      final position = _clamp(_position ?? initial, size, safe);
      final hiddenOffset = _peeking
          ? Offset(
              (_bubbleSize + _edgeInset - _peekWidth) * (_dockRight ? 1 : -1),
              0)
          : Offset.zero;

      return Stack(clipBehavior: Clip.none, children: [
        NotificationListener<ScrollUpdateNotification>(
          onNotification: _tuckAway,
          child: widget.child,
        ),
        if (_panelOpen) ...[
          Positioned.fill(
            child: Semantics(
              button: true,
              label: tr('Đóng hộp thư chat'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closePanel,
                child: const ColoredBox(color: Color(0x33000000)),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(bottom: viewInsets.bottom),
              child: SafeArea(
                minimum: const EdgeInsets.all(12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        math.min(desktop ? 460.0 : 410.0, constraints.maxWidth);
                    final height = math.min(
                        desktop ? 720.0 : 620.0, constraints.maxHeight);
                    final initialLeft = constraints.maxWidth - width;
                    final spareHeight = constraints.maxHeight - height;
                    // On a desktop the box opens where the bubble was.
                    final initialTop = desktop ? spareHeight : spareHeight / 2;

                    final left = (initialLeft + _mailboxDragOffset.dx)
                        .clamp(0.0, initialLeft)
                        .toDouble();
                    final top = (initialTop + _mailboxDragOffset.dy)
                        .clamp(0.0, math.max(0.0, constraints.maxHeight - 70.0))
                        .toDouble();

                    return Stack(
                      children: [
                        Positioned(
                          left: left,
                          top: top,
                          width: width,
                          height: height,
                          child: HoldWebUpdate(
                            child: _ChatMailbox(
                              key: ValueKey(owner.scope),
                              owner: owner,
                              request: mailboxRequest?.owner == owner
                                  ? mailboxRequest
                                  : null,
                              onClose: _closePanel,
                              onOpenConversation: widget.openConversation,
                              onDragUpdate: (details) {
                                setState(() {
                                  _mailboxDragOffset += details.delta;
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ] else if (!widget.showBubble)
          const SizedBox.shrink()
        else if (desktop)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            right: safe.right +
                (!_peeking && unread > 0
                    ? _desktopBubbleInset
                    // Up to the edge, so it stays under the mouse.
                    : _hovered
                        ? 0
                        : _peekWidth - _desktopBubbleSize),
            bottom: safe.bottom + _desktopBubbleInset,
            width: _desktopBubbleSize,
            height: _desktopBubbleSize,
            child: _bubbleSemantics(
              unread,
              Tooltip(
                message: tr('Mở hộp thư chat'),
                excludeFromSemantics: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: _openPanel,
                    onHover: (over) => setState(() => _hovered = over),
                    customBorder: const CircleBorder(),
                    child: _ChatBubble(unread: unread),
                  ),
                ),
              ),
            ),
          )
        else
          AnimatedPositioned(
            duration: _isDraggingBubble
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            left: position.dx + (_isDraggingBubble ? 0 : hiddenOffset.dx),
            top: position.dy + (_isDraggingBubble ? 0 : hiddenOffset.dy),
            width: _bubbleSize,
            height: _bubbleSize,
            child: _bubbleSemantics(
              unread,
              MouseRegion(
                cursor: _isDraggingBubble
                    ? SystemMouseCursors.grabbing
                    : SystemMouseCursors.grab,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openPanel,
                  onPanStart: (_) {
                    _idleTimer?.cancel();
                    setState(() {
                      _isDraggingBubble = true;
                      _peeking = false;
                      _position = position;
                    });
                  },
                  onPanUpdate: (details) {
                    final current = _position ?? position;
                    setState(() {
                      _position = _clamp(current + details.delta, size, safe);
                    });
                  },
                  onPanEnd: (_) {
                    final current = _clamp(_position ?? position, size, safe);
                    final center = current.dx + _bubbleSize / 2;
                    _dockRight = center >= size.width / 2;
                    setState(() {
                      _isDraggingBubble = false;
                      _position = Offset(
                        _dockRight
                            ? size.width - safe.right - _bubbleSize - _edgeInset
                            : safe.left + _edgeInset,
                        current.dy,
                      );
                    });
                    _restartIdleTimer();
                  },
                  onPanCancel: () {
                    if (_isDraggingBubble) {
                      setState(() => _isDraggingBubble = false);
                      _restartIdleTimer();
                    }
                  },
                  child: _ChatBubble(
                    unread: unread,
                    isDragging: _isDraggingBubble,
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _bubbleSemantics(int unread, Widget child) => Semantics(
        key: const Key('operational-chat-bubble'),
        button: true,
        label: unread == 0
            ? tr('Mở hộp thư chat')
            : tr('Mở hộp thư chat, {0} tin nhắn chưa đọc', [unread]),
        child: child,
      );
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.unread,
    this.isDragging = false,
  });
  final int unread;
  final bool isDragging;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: isDragging ? 1.08 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Stack(clipBehavior: Clip.none, children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 3),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink,
                  offset: isDragging ? const Offset(4, 6) : const Offset(3, 4),
                  blurRadius: isDragging ? 4 : 0,
                )
              ],
            ),
            child: const Padding(
              padding: EdgeInsets.all(3),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _DeeryChatPainter(),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
          if (unread > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.redText,
                  border: Border.all(color: AppColors.softWhite, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900),
                ),
              ),
            ),
        ]),
      );
}

class _DeeryChatPainter extends CustomPainter {
  const _DeeryChatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.shortestSide / 100)
      ..save()
      ..clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)));
    paintPetPortrait(canvas, 'pet_deery', const Rect.fromLTWH(0, 5, 92, 96));
    canvas.restore();

    // Keep the speech balloon opposite the unread count, across the rim.
    canvas.translate(2, 14);
    final balloon = Path()
      ..moveTo(64, 57)
      ..lineTo(92, 57)
      ..arcToPoint(const Offset(92, 95), radius: const Radius.circular(19))
      ..lineTo(80, 95)
      ..quadraticBezierTo(73, 104, 59, 105)
      ..quadraticBezierTo(64, 100, 64, 95)
      ..arcToPoint(const Offset(64, 57), radius: const Radius.circular(19))
      ..close();
    final ink = Paint()..color = AppColors.ink;
    canvas
      ..drawPath(balloon, Paint()..color = AppColors.softWhite)
      ..drawPath(
        balloon,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round,
      );
    for (final x in const [63.0, 78.0, 93.0]) {
      canvas.drawCircle(Offset(x, 76), 4.5, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DeeryChatPainter oldDelegate) => false;
}

class _ChatMailbox extends ConsumerStatefulWidget {
  const _ChatMailbox({
    required this.owner,
    required this.onClose,
    required this.request,
    this.onOpenConversation,
    this.onDragUpdate,
    super.key,
  });

  final ChatOwner owner;
  final OperationalChatMailboxRequest? request;
  final VoidCallback onClose;
  final ValueChanged<String>? onOpenConversation;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  ConsumerState<_ChatMailbox> createState() => _ChatMailboxState();
}

class _ChatMailboxState extends ConsumerState<_ChatMailbox> {
  final _search = TextEditingController();
  String? _activeConversationId;
  String? _openingPeer;

  @override
  void initState() {
    super.initState();
    _applyRequest(widget.request);
  }

  @override
  void didUpdateWidget(covariant _ChatMailbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request?.revision != oldWidget.request?.revision) {
      _applyRequest(widget.request);
    }
  }

  void _applyRequest(OperationalChatMailboxRequest? request) {
    if (request == null || request.owner != widget.owner) return;
    _activeConversationId = request.conversationId;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The box is not a route, so without this the system Back button would act
  /// on the screen underneath it.
  Future<bool> _onSystemBack() async {
    // A sheet or dialog above the box handles its own Back.
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    if (_activeConversationId == null) {
      widget.onClose();
    } else {
      setState(() => _activeConversationId = null);
    }
    return true;
  }

  Future<void> _createGroup() async {
    final conversation =
        await showOperationalSocialGroupCreator(context, owner: widget.owner);
    if (!mounted ||
        ref.read(operationalChatOwnerProvider) != widget.owner ||
        conversation == null) {
      return;
    }
    await _open('', conversation);
  }

  Future<void> _open(String peerId, ChatConversation? conversation) async {
    if (_openingPeer != null) return;
    unawaited(HapticFeedback.selectionClick());
    if (conversation != null) {
      widget.onOpenConversation?.call(conversation.id);
      setState(() {
        _activeConversationId = conversation.id;
      });
      return;
    }
    setState(() => _openingPeer = peerId);
    var problem = tr('Chưa kết nối được. Kiểm tra mạng rồi thử lại.');
    try {
      final profiles = ref.read(languageProfileStoreProvider);
      if (profiles.profileFor(widget.owner.userId) == null) {
        // It may have failed to load, or have been created since.
        await ref.read(languageProfileProvider.notifier).refresh();
        if (!mounted) return;
        final state = ref.read(languageProfileProvider);
        if (state.profile == null && state.errorMessage == null) {
          problem = tr('Cần cấu hình ngôn ngữ trong Cài đặt.');
        }
      }
      final coordinator =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (coordinator == null) throw StateError('Chat unavailable.');
      final opened = await coordinator.openDirectChat(peerId);
      if (mounted && ref.read(operationalChatOwnerProvider) == widget.owner) {
        widget.onOpenConversation?.call(opened.id);
        setState(() {
          _activeConversationId = opened.id;
        });
      }
    } catch (error) {
      if (error is ChatRelayException &&
          error.kind == ChatRelayFailureKind.denied) {
        problem = tr(
            'Chưa nhắn được: hai bạn cần đang là bạn bè và bạn ấy đã chọn ngôn ngữ học.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(problem)));
      }
    } finally {
      if (mounted) setState(() => _openingPeer = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(operationalChatProfileRefreshProvider(widget.owner));
    final inbox = ref.watch(operationalChatInboxProvider(widget.owner));
    final friends = ref.watch(operationalChatFriendsProvider(widget.owner));
    final profiles = ref
            .watch(operationalChatPeerProfilesProvider(widget.owner))
            .asData
            ?.value ??
        const <ChatPeerProfile>[];
    final profileById = {for (final profile in profiles) profile.id: profile};
    final conversations = inbox.asData?.value ?? const <ChatConversation>[];
    final conversationByPeer = {
      for (final conversation in conversations.where((row) => row.isDirect))
        conversation.peerId: conversation
    };
    final groupConversations = conversations
        .where((row) => row.isGroup)
        .where((row) =>
            _search.text.trim().isEmpty ||
            row.title!.toLowerCase().contains(
                  _search.text.trim().toLowerCase(),
                ))
        .toList()
      ..sort(_conversationOrder);
    final peerIds = <String>{
      ...conversationByPeer.keys,
      ...?friends.asData?.value,
    };
    final query = _search.text.trim().toLowerCase();
    final entries = peerIds.where((id) {
      if (query.isEmpty) return true;
      final profile = profileById[id];
      return id.toLowerCase().contains(query) ||
          (profile?.label.toLowerCase().contains(query) ?? false) ||
          (profile?.username.toLowerCase().contains(query) ?? false);
    }).toList()
      ..sort((a, b) {
        final left = conversationByPeer[a];
        final right = conversationByPeer[b];
        final unread =
            (right?.unreadCount ?? 0).compareTo(left?.unreadCount ?? 0);
        if (unread != 0) return unread;
        final leftAt = left?.lastMessageAt;
        final rightAt = right?.lastMessageAt;
        if (leftAt != null || rightAt != null) {
          if (leftAt == null) return 1;
          if (rightAt == null) return -1;
          final recent = rightAt.compareTo(leftAt);
          if (recent != 0) return recent;
        }
        return (profileById[a]?.label ?? a)
            .compareTo(profileById[b]?.label ?? b);
      });
    final totalUnread = conversations.fold<int>(
        0, (total, conversation) => total + conversation.unreadCount);
    ChatConversation? activeConversation;
    for (final row in conversations) {
      if (row.id == _activeConversationId) activeConversation = row;
    }

    Widget content;
    if (activeConversation != null) {
      final activeProfile = activeConversation.isDirect
          ? profileById[activeConversation.peerId]
          : null;
      content = _MailboxConversationView(
        key: ValueKey('mailbox-conv-$_activeConversationId'),
        owner: widget.owner,
        conversation: activeConversation,
        profile: activeProfile,
        profileById: profileById,
        onBack: () => setState(() {
          _activeConversationId = null;
        }),
        onClose: widget.onClose,
        onDragUpdate: widget.onDragUpdate,
      );
    } else {
      content = Column(children: [
        _MailboxHeader(
          activeCount: peerIds.length + groupConversations.length,
          unreadCount: totalUnread,
          onClose: widget.onClose,
          onDragUpdate: widget.onDragUpdate,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Column(children: [
              TextField(
                key: const Key('chat-mailbox-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Tìm nhóm hoặc bạn bè...'),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.blueText),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : Padding(
                          padding: const EdgeInsets.all(4),
                          child: _StickerIconButton(
                            semanticLabel: tr('Xóa tìm kiếm'),
                            icon: Icons.close_rounded,
                            flat: true,
                            showShadow: false,
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Wraps onto two lines when the text is enlarged.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(right: 6),
                child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        tr('NHÓM VÀ BẠN BÈ'),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .5,
                        ),
                      ),
                      StickerButton(
                        key: const Key('chat-mailbox-create-group'),
                        onPressed: _createGroup,
                        icon: const Icon(Icons.group_add_rounded, size: 18),
                        label: tr('Tạo nhóm chat'),
                        surfaceColor: AppColors.yellow,
                        edgeColor: AppColors.duoOrange,
                        fontSize: 13,
                        minHeight: 48,
                      ),
                    ]),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: _MailboxList(
                  loading: inbox.isLoading && friends.isLoading,
                  hasError: inbox.hasError && friends.hasError,
                  peerIds: entries,
                  groupConversations: groupConversations,
                  profileById: profileById,
                  conversationByPeer: conversationByPeer,
                  openingPeer: _openingPeer,
                  onOpen: _open,
                  onRetry: () {
                    ref.invalidate(
                        operationalChatFriendsProvider(widget.owner));
                    ref.invalidate(
                        operationalChatProfileRefreshProvider(widget.owner));
                  },
                ),
              ),
            ]),
          ),
        ),
      ]);
    }

    final frame = Material(
      color: Colors.transparent,
      child: Container(
        key: const Key('chat-mailbox-frame'),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(color: AppColors.ink, offset: Offset(0, 10))
          ],
        ),
        padding: const EdgeInsets.all(3),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: ScanPaperBackground(
                    key: const Key('chat-paper-background'),
                    backgroundColor: _activeConversationId == null
                        ? AppColors.cream
                        : _conversationPaperColor,
                  ),
                ),
              ),
              content,
            ],
          ),
        ),
      ),
    );
    if (Router.maybeOf(context)?.backButtonDispatcher == null) return frame;
    return BackButtonListener(
      onBackButtonPressed: _onSystemBack,
      child: frame,
    );
  }
}

class _MailboxHeader extends StatelessWidget {
  const _MailboxHeader({
    required this.activeCount,
    required this.unreadCount,
    required this.onClose,
    this.onDragUpdate,
  });
  final int activeCount;
  final int unreadCount;
  final VoidCallback onClose;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.move,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: onDragUpdate,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF1C7),
              border:
                  Border(bottom: BorderSide(color: AppColors.ink, width: 3)),
            ),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: const Icon(Icons.forum_rounded,
                    color: AppColors.ink, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              tr('Hộp Thư Chat'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.drag_indicator_rounded,
                              size: 14, color: AppColors.mutedInk),
                        ],
                      ),
                      Text(
                        unreadCount > 0
                            ? tr('{0} chưa đọc · {1} bạn',
                                [unreadCount, activeCount])
                            : tr('{0} bạn bè', [activeCount]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                    ]),
              ),
              IconButton(
                key: const Key('chat-mailbox-close'),
                tooltip: tr('Đóng hộp thư'),
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: AppColors.ink),
              ),
            ]),
          ),
        ),
      );
}

class _MailboxList extends StatelessWidget {
  const _MailboxList({
    required this.loading,
    required this.hasError,
    required this.peerIds,
    required this.groupConversations,
    required this.profileById,
    required this.conversationByPeer,
    required this.openingPeer,
    required this.onOpen,
    required this.onRetry,
  });

  final bool loading;
  final bool hasError;
  final List<String> peerIds;
  final List<ChatConversation> groupConversations;
  final Map<String, ChatPeerProfile> profileById;
  final Map<String, ChatConversation> conversationByPeer;
  final String? openingPeer;
  final void Function(String, ChatConversation?) onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading && peerIds.isEmpty && groupConversations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (hasError && peerIds.isEmpty && groupConversations.isEmpty) {
      return Center(
        child: StickerButton(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: tr('Không tải được danh sách. Thử lại'),
          surfaceColor: AppColors.yellow,
          edgeColor: AppColors.duoOrange,
          minHeight: 48,
        ),
      );
    }
    if (peerIds.isEmpty && groupConversations.isEmpty) {
      return Center(
        child: Text(tr('Không tìm thấy bạn bè hoặc cuộc trò chuyện.'),
            textAlign: TextAlign.center),
      );
    }
    return ListView.builder(
      key: const Key('chat-mailbox-friends'),
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: groupConversations.length + peerIds.length,
      itemBuilder: (context, index) {
        if (index < groupConversations.length) {
          final conversation = groupConversations[index];
          return _GroupRow(
            key: ValueKey('chat-mailbox-group-${conversation.groupId}'),
            conversation: conversation,
            onTap: () => onOpen('', conversation),
          );
        }
        final peerId = peerIds[index - groupConversations.length];
        final profile = profileById[peerId];
        final conversation = conversationByPeer[peerId];
        return _FriendRow(
          key: ValueKey('chat-mailbox-peer-$peerId'),
          profile: profile,
          fallbackId: peerId,
          conversation: conversation,
          opening: openingPeer == peerId,
          onTap: () => onOpen(peerId, conversation),
        );
      },
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.conversation,
    required this.onTap,
    super.key,
  });

  final ChatConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = conversation.lastMessageText?.trim();
    final access = conversation.groupArchived
        ? tr('Đã lưu trữ')
        : conversation.groupMuted
            ? tr('Chỉ đọc')
            : tr('{0} thành viên', [conversation.memberCount]);
    final subtitle = text?.isNotEmpty == true ? text! : access;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          minVerticalPadding: 10,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: const CircleAvatar(
            backgroundColor: AppColors.mint,
            child: Icon(Icons.groups_outlined, color: AppColors.ink),
          ),
          title: Text(
            conversation.title!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.mutedInk, fontSize: 12),
          ),
          trailing: conversation.unreadCount == 0
              ? const Icon(Icons.chevron_right)
              : Badge(label: Text('${conversation.unreadCount}')),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _FriendRow extends StatelessWidget {
  const _FriendRow({
    required this.profile,
    required this.fallbackId,
    required this.conversation,
    required this.opening,
    required this.onTap,
    super.key,
  });
  final ChatPeerProfile? profile;
  final String fallbackId;
  final ChatConversation? conversation;
  final bool opening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = profile?.label ??
        tr('Bạn · {0}', [fallbackId.substring(fallbackId.length - 8)]);
    final text = conversation?.lastMessageText?.trim();
    final subtitle = text?.isNotEmpty == true
        ? text!
        : conversation == null
            ? tr('Bắt đầu cuộc trò chuyện')
            : tr('Chưa có tin nhắn');
    final unread = conversation?.unreadCount ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          minVerticalPadding: 10,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: _PeerAvatar(profile: profile),
          title: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900)),
          subtitle: Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.mutedInk, fontSize: 12)),
          trailing: opening
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  if (conversation?.lastMessageAt != null)
                    Text(_relativeTime(conversation!.lastMessageAt!),
                        style: const TextStyle(
                            color: AppColors.mutedInk, fontSize: 12)),
                  if (unread > 0) ...[
                    const SizedBox(width: 7),
                    Container(
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: AppColors.redText,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(unread > 99 ? '99+' : '$unread',
                            key: ValueKey('chat-unread-${conversation!.id}'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ]),
          onTap: opening ? null : onTap,
        ),
      ),
    );
  }
}

class _PeerAvatar extends StatelessWidget {
  const _PeerAvatar({required this.profile});
  final ChatPeerProfile? profile;

  @override
  Widget build(BuildContext context) => AppUserAvatar(
        avatarUrl: profile?.avatarUrl,
        size: 38,
        backgroundColor: AppColors.paleGold,
      );
}

class _GroupSenderAvatar extends StatelessWidget {
  const _GroupSenderAvatar({required this.profile});
  final ChatPeerProfile? profile;

  @override
  Widget build(BuildContext context) => AppUserAvatar(
        avatarUrl: profile?.avatarUrl,
        size: 28,
        backgroundColor: AppColors.paleGold,
      );
}

String _relativeTime(DateTime value) {
  final difference = DateTime.now().difference(value.toLocal());
  if (difference.isNegative || difference.inMinutes < 1) return tr('vừa xong');
  if (difference.inMinutes < 60) return '${difference.inMinutes}p';
  if (difference.inHours < 24) return '${difference.inHours}g';
  if (difference.inDays < 7) return '${difference.inDays}n';
  final local = value.toLocal();
  return '${local.day}/${local.month}';
}

int _conversationOrder(ChatConversation left, ChatConversation right) {
  final unread = right.unreadCount.compareTo(left.unreadCount);
  if (unread != 0) return unread;
  final leftAt = left.lastMessageAt;
  final rightAt = right.lastMessageAt;
  if (leftAt != null || rightAt != null) {
    if (leftAt == null) return 1;
    if (rightAt == null) return -1;
    final recent = rightAt.compareTo(leftAt);
    if (recent != 0) return recent;
  }
  return (left.title ?? '').compareTo(right.title ?? '');
}

class _MailboxConversationView extends ConsumerStatefulWidget {
  const _MailboxConversationView({
    super.key,
    required this.owner,
    required this.conversation,
    required this.profile,
    required this.profileById,
    required this.onBack,
    required this.onClose,
    this.onDragUpdate,
  });

  final ChatOwner owner;
  final ChatConversation conversation;
  final ChatPeerProfile? profile;
  final Map<String, ChatPeerProfile> profileById;
  final VoidCallback onBack;
  final VoidCallback onClose;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  ConsumerState<_MailboxConversationView> createState() =>
      _MailboxConversationViewState();
}

class _MailboxConversationViewState
    extends ConsumerState<_MailboxConversationView> {
  final _text = TextEditingController();
  late final _textFocus = FocusNode(onKeyEvent: _onComposeKey);
  bool _saving = false;
  bool _canSend = false;
  bool _markingRead = false;
  String? _zoomedImageMessageId;
  OperationalChatAlbumImageSelection? _selectedImage;
  final _retryingMessageIds = <String>{};

  @override
  void dispose() {
    _text.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  /// With a real keyboard Enter sends and Shift+Enter starts a new line. The
  /// Enter of a phone keyboard always starts a new line.
  KeyEventResult _onComposeKey(FocusNode node, KeyEvent event) {
    final desktop = switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux =>
        true,
      _ => false,
    };
    final enter = event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    final composing = _text.value.composing;
    if (!desktop ||
        !enter ||
        event is KeyUpEvent ||
        HardwareKeyboard.instance.isShiftPressed ||
        // This Enter only accepts the word an input method is building.
        composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && _canSend) unawaited(_send());
    return KeyEventResult.handled;
  }

  /// The server refuses filtered words; this only says why the message failed.
  Future<void> _explainRefusal(String text) async {
    if (await ref.read(chatSafetyProvider).textAllowed(text) || !mounted)
      return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(tr('Tin nhắn có từ không phù hợp nên không gửi được.'))));
  }

  Future<void> _send() async {
    if (_saving || ref.read(operationalChatOwnerProvider) != widget.owner) {
      return;
    }
    final raw = _text.text.trim();
    if (_selectedImage == null && (raw.isEmpty || raw.runes.length > 4000)) {
      return;
    }
    final coordinator =
        ref.read(operationalChatCoordinatorProvider).asData?.value;
    if (coordinator == null) return;
    final selected = _selectedImage;
    if (selected == null) unawaited(_explainRefusal(raw));
    if (selected == null) {
      // Cleared at once and never locked: what is typed next is a new message,
      // even while this one still waits for the database.
      _text.clear();
      setState(() {});
    } else {
      setState(() => _saving = true);
    }
    try {
      if (selected == null) {
        await coordinator.enqueue(
            conversationId: widget.conversation.id, rawText: raw);
      } else {
        await coordinator.enqueueAlbumImage(
          conversationId: widget.conversation.id,
          sourcePhotoNoteId: selected.photoNoteId,
          localRelativePath: selected.localRelativePath,
          mimeType: selected.mimeType,
          byteSize: selected.byteSize,
          labels: selected.labels,
        );
      }
      if (!mounted || ref.read(operationalChatOwnerProvider) != widget.owner) {
        return;
      }
      if (selected != null) setState(() => _selectedImage = null);
    } catch (_) {
      if (mounted && ref.read(operationalChatOwnerProvider) == widget.owner) {
        if (selected == null) _text.text = '$raw${_text.text}';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                tr('Chưa lưu được tin nhắn. Nội dung nhập vẫn được giữ.'))));
      }
    } finally {
      if (mounted && selected != null) setState(() => _saving = false);
    }
  }

  Future<void> _sendFromButton() async {
    // With a screen reader on, the browser moves its focus to the button and the
    // field no longer receives what is typed. Focus it anew.
    final refocus = kIsWeb &&
        WidgetsBinding.instance.semanticsEnabled &&
        _textFocus.hasFocus;
    if (refocus) _textFocus.unfocus();
    await _send();
    if (refocus && mounted) _textFocus.requestFocus();
  }

  Future<void> _pickAlbumImage() async {
    if (_saving) return;
    final selected = await showChatAlbumImagePicker(context);
    if (selected != null && mounted) setState(() => _selectedImage = selected);
  }

  Future<void> _retryBlockedMessage(String messageId) async {
    if (_retryingMessageIds.contains(messageId) ||
        ref.read(operationalChatOwnerProvider) != widget.owner) {
      return;
    }
    final coordinator =
        ref.read(operationalChatCoordinatorProvider).asData?.value;
    if (coordinator == null) return;
    setState(() => _retryingMessageIds.add(messageId));
    try {
      await coordinator.retryBlockedMessage(messageId);
    } catch (_) {
      if (mounted && ref.read(operationalChatOwnerProvider) == widget.owner) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Chưa thể gửi lại tin nhắn.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _retryingMessageIds.remove(messageId));
    }
  }

  Future<void> _markRead() async {
    if (_markingRead ||
        ref.read(operationalChatOwnerProvider) != widget.owner) {
      return;
    }
    _markingRead = true;
    try {
      final coordinator =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (coordinator != null) {
        await coordinator.markRead(widget.conversation.id);
        return;
      }
      final store =
          await ref.read(operationalChatStoreProvider(widget.owner).future);
      await store?.markConversationRead(widget.conversation.id);
    } finally {
      _markingRead = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(operationalChatInboxProvider(widget.owner));
    final rows = inbox.asData?.value;
    ChatConversation? conversation;
    for (final row in rows ?? <ChatConversation>[]) {
      if (row.id == widget.conversation.id) conversation = row;
    }
    final current = conversation;

    if (current == null) {
      return Center(
        child: Text(tr('Bạn không còn quyền truy cập cuộc trò chuyện này.')),
      );
    }

    if (current.unreadCount > 0 && !_markingRead) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
    }

    final source =
        ref.watch(operationalChatSourceProvider(widget.owner)).asData?.value;
    final runtime = ref.watch(operationalChatCoordinatorProvider);
    final ready = source != null &&
        runtime.asData?.value != null &&
        current.canSend &&
        !_saving;
    _canSend = ready;
    final messages =
        ref.watch(operationalChatMessagesProvider((widget.owner, current.id)));
    final pinState = ref.watch(chatPinsProvider((widget.owner, current.id)));
    // A failed refresh keeps the last known pins; the server decides anyway.
    final pins = pinState.valueOrNull;
    final classKey = current.isLearningGroup
        ? (
            owner: GroupOwner(
              projectRef: widget.owner.projectRef,
              userId: widget.owner.userId,
            ),
            groupId: current.groupId!,
          )
        : null;
    final notices = classKey == null
        ? const <ClassNotice>[]
        : classNotices(
            ref.watch(classAnnouncementsProvider(classKey)).valueOrNull ??
                const [],
            ref.watch(classTasksProvider(classKey)).valueOrNull ?? const [],
          );
    final canPin = !current.groupArchived && pins?.canPin == true;
    final pinnedIds = {
      for (final pin in pins?.pins ?? const <ChatPin>[]) pin.message.id
    };
    void actions(OperationalChatMessage message, {bool preview = false}) {
      showChatMessageActions(context, ref, widget.owner, message,
          allowPin: canPin, preview: preview);
    }

    final translations = ref.watch(operationalChatTranslationEnabledProvider)
        ? ref.watch(
            operationalChatTranslationsProvider((widget.owner, current.id)))
        : null;
    final translationsByMessage = {
      for (final row
          in translations?.asData?.value ?? <OperationalChatTranslation>[])
        row.messageId: row,
    };

    final peerId = current.directPeerId;
    final peerName = current.isGroup
        ? current.title!
        : widget.profile?.label ??
            tr('Bạn · {0}', [peerId!.substring(peerId.length - 8)]);

    return Column(
      children: [
        _ConversationHeader(
          profile: widget.profile,
          peerName: peerName,
          isGroup: current.isGroup,
          memberCount: current.memberCount,
          translated: translations != null,
          onGroupInfo: current.isSocialGroup
              ? () => showOperationalSocialGroupSheet(
                    context,
                    owner: widget.owner,
                    conversation: current,
                  )
              : current.isLearningGroup
                  ? () => showGroupManagementSheetById(
                        context,
                        owner: GroupOwner(
                          projectRef: widget.owner.projectRef,
                          userId: widget.owner.userId,
                        ),
                        groupId: current.groupId!,
                      )
                  : null,
          onBack: widget.onBack,
          onClose: widget.onClose,
          onDragUpdate: widget.onDragUpdate,
        ),
        if (!current.groupArchived &&
            (current.isLearningGroup || pins?.pins.isNotEmpty == true))
          PhotoHomeworkBanner(
            key: ValueKey((widget.owner, current.id)),
            messages: pins?.pins ?? const [],
            onMessage: (message) => actions(message, preview: true),
            owner: GroupOwner(
              projectRef: widget.owner.projectRef,
              userId: widget.owner.userId,
            ),
            groupId: current.isLearningGroup ? current.groupId : null,
            photoCount: [
              for (final message
                  in messages.valueOrNull ?? const <OperationalChatMessage>[])
                if (message.albumImage != null &&
                    message.sendStatus == ChatSendStatus.sent)
                  message,
            ].length,
          ),
        Expanded(
          child: messages.when(
            skipLoadingOnRefresh: false,
            skipLoadingOnReload: false,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) =>
                Center(child: Text(tr('Không đọc được tin nhắn trên máy.'))),
            data: (msgList) {
              // What the teacher said stands between the messages at its time.
              final entries = <Object>[];
              var next = 0;
              for (final message in msgList) {
                final at = message.sentAt ?? message.clientCreatedAt;
                while (next < notices.length &&
                    notices[next].createdAt.isBefore(at)) {
                  entries.add(notices[next++]);
                }
                entries.add(message);
              }
              entries.addAll(notices.skip(next));
              if (entries.isEmpty) {
                return Center(
                  child: Text(
                    current.isGroup
                        ? tr('Chưa có tin nhắn trong nhóm.')
                        : tr('Bắt đầu trò chuyện với bạn.'),
                    style: const TextStyle(
                      color: AppColors.mutedInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }
              OperationalChatMessage? zoomedMessage;
              for (final message in msgList) {
                if (message.id == _zoomedImageMessageId &&
                    message.albumImage?.available == true) {
                  zoomedMessage = message;
                  break;
                }
              }
              return Stack(
                children: [
                  Positioned.fill(
                    child: ListView.builder(
                      key: const Key('chat-mailbox-messages-list'),
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final chronologicalIndex = entries.length - index - 1;
                        final entry = entries[chronologicalIndex];
                        if (entry is ClassNotice) {
                          return ClassNoticeCard(
                            notice: entry,
                            onOpenTask: (task) async {
                              await openClassTask(context,
                                  owner: classKey!.owner,
                                  groupId: classKey.groupId,
                                  task: task);
                              if (mounted) {
                                ref.invalidate(classTasksProvider(classKey));
                              }
                            },
                          );
                        }
                        final message = entry as OperationalChatMessage;
                        // A notice in between also starts a new block.
                        String? senderAt(int position) =>
                            switch (entries[position]) {
                              OperationalChatMessage(:final senderId) =>
                                senderId,
                              _ => null,
                            };
                        final mine = message.senderId == widget.owner.userId;
                        final statusText =
                            mine ? _status(message.sendStatus) : null;

                        final isFirstInCluster = chronologicalIndex == 0 ||
                            senderAt(chronologicalIndex - 1) !=
                                message.senderId;
                        final isLastInCluster =
                            chronologicalIndex == entries.length - 1 ||
                                senderAt(chronologicalIndex + 1) !=
                                    message.senderId;

                        final senderProfile =
                            widget.profileById[message.senderId];
                        final senderName = senderProfile?.label ??
                            tr('Thành viên · {0}', [
                              message.senderId
                                  .substring(message.senderId.length - 8)
                            ]);

                        final bubble = Container(
                          key: ValueKey(message.id),
                          constraints: BoxConstraints(
                              maxWidth: current.isGroup && !mine ? 220 : 280),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: mine ? AppColors.mint : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.ink, width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: AppColors.ink,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: message.albumImage != null
                              ? OperationalChatAlbumImageMessage(
                                  owner: widget.owner,
                                  message: message,
                                  onZoom: () => setState(
                                      () => _zoomedImageMessageId = message.id),
                                )
                              : translations == null
                                  ? SelectableText(
                                      message.rawText.trim(),
                                      key: ValueKey('chat-text-${message.id}'),
                                      style: _messageStyle,
                                    )
                                  : OperationalChatMessageBody(
                                      message: message,
                                      viewerNativeLanguageCode: source,
                                      translation:
                                          translationsByMessage[message.id],
                                      translationCacheLoading:
                                          translations.isLoading,
                                      translationCacheError:
                                          translations.hasError,
                                      primaryStyle: _messageStyle,
                                    ),
                        );

                        final hasActions = message.sendStatus ==
                                ChatSendStatus.sent &&
                            (message.albumImage?.available ?? true) &&
                            (canPin || canSaveChatPhoto(widget.owner, message));
                        // Claim the hold before SelectableText starts its own selection.
                        final bubbleWidget = hasActions
                            ? RawGestureDetector(
                                gestures: {
                                  LongPressGestureRecognizer:
                                      GestureRecognizerFactoryWithHandlers<
                                          LongPressGestureRecognizer>(
                                    () => LongPressGestureRecognizer(
                                        duration:
                                            const Duration(milliseconds: 420)),
                                    (recognizer) => recognizer.onLongPress =
                                        () => actions(message),
                                  ),
                                },
                                child: bubble,
                              )
                            : bubble;

                        return Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(
                                bottom: isLastInCluster ? 8 : 3),
                            child: Column(
                              crossAxisAlignment: mine
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (current.isGroup &&
                                    !mine &&
                                    isFirstInCluster)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        left: 36, bottom: 3),
                                    child: Text(
                                      senderName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.darkGreen,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                if (current.isGroup && !mine)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isFirstInCluster)
                                        _GroupSenderAvatar(
                                            profile: senderProfile)
                                      else
                                        const SizedBox(width: 28),
                                      const SizedBox(width: 8),
                                      bubbleWidget,
                                    ],
                                  )
                                else
                                  bubbleWidget,
                                if (current.isDirect &&
                                    message.albumImage == null)
                                  SizedBox(
                                    width: 280,
                                    child: OperationalChatCorrectionPanel(
                                      owner: widget.owner,
                                      conversationId: widget.conversation.id,
                                      message: message,
                                      viewerNativeLanguageCode: source,
                                    ),
                                  ),
                                const SizedBox(height: 3),
                                Padding(
                                  padding: EdgeInsets.only(
                                      left: (current.isGroup && !mine) ? 40 : 4,
                                      right: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (pinnedIds.contains(message.id))
                                        const Padding(
                                          padding: EdgeInsets.only(right: 4),
                                          child: Icon(Icons.push_pin_outlined,
                                              size: 13,
                                              color: AppColors.mutedInk),
                                        ),
                                      Text(
                                        '${_time(message.sentAt ?? message.clientCreatedAt)}${statusText != null ? ' · $statusText' : ''}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.mutedInk,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (mine &&
                                          message.sendStatus ==
                                              ChatSendStatus.blocked) ...[
                                        const SizedBox(width: 6),
                                        StickerButton(
                                          key: ValueKey(
                                              'chat-retry-${message.id}'),
                                          label: _retryingMessageIds
                                                  .contains(message.id)
                                              ? tr('Đang gửi')
                                              : tr('Gửi lại'),
                                          semanticLabel: tr('Gửi lại tin nhắn'),
                                          onPressed: ready &&
                                                  !_retryingMessageIds
                                                      .contains(message.id)
                                              ? () => _retryBlockedMessage(
                                                  message.id)
                                              : null,
                                          surfaceColor: AppColors.yellow,
                                          edgeColor: AppColors.duoOrange,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          fontSize: 11,
                                          radius: 9,
                                          minHeight: 28,
                                          flat: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (zoomedMessage != null)
                    Positioned.fill(
                      child: GestureDetector(
                        onLongPress: () => actions(zoomedMessage!),
                        child: OperationalChatAlbumImageViewer(
                          owner: widget.owner,
                          message: zoomedMessage,
                          onClose: () =>
                              setState(() => _zoomedImageMessageId = null),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (source == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              tr('Cần cấu hình ngôn ngữ trong Cài đặt trước khi gửi.'),
              style: const TextStyle(fontSize: 12, color: AppColors.redText),
            ),
          ),
        if (!current.canSend)
          Container(
            key: const Key('chat-mailbox-group-read-only'),
            margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE6DE),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.redText, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_rounded,
                    color: AppColors.redText, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    current.groupArchived
                        ? current.isSocialGroup
                            ? tr('Nhóm đã đóng · lịch sử chỉ đọc.')
                            : tr('Lớp đã lưu trữ · lịch sử chỉ đọc.')
                        : tr('Bạn đang bị tắt quyền gửi trong nhóm này.'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.redText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        _ConversationInput(
          controller: _text,
          focusNode: _textFocus,
          saving: _saving,
          ready: ready,
          enabled: current.canSend,
          canPickImage: current.isDirect || current.isLearningGroup,
          onSend: _sendFromButton,
          onChanged: () => setState(() {}),
          selectedImage: _selectedImage,
          onPickImage: _pickAlbumImage,
          onRemoveImage: () => setState(() => _selectedImage = null),
        ),
      ],
    );
  }
}

class _ConversationHeader extends StatelessWidget {
  const _ConversationHeader({
    required this.profile,
    required this.peerName,
    required this.isGroup,
    required this.memberCount,
    required this.translated,
    this.onGroupInfo,
    required this.onBack,
    required this.onClose,
    this.onDragUpdate,
  });

  final ChatPeerProfile? profile;
  final String peerName;
  final bool isGroup;
  final int memberCount;
  final bool translated;
  final VoidCallback? onGroupInfo;
  final VoidCallback onBack;
  final VoidCallback onClose;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.move,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: onDragUpdate,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF1C7),
              border:
                  Border(bottom: BorderSide(color: AppColors.ink, width: 3)),
            ),
            child: Row(
              children: [
                IconButton(
                  key: const Key('chat-mailbox-back'),
                  tooltip: tr('Quay lại danh sách'),
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: AppColors.ink),
                  onPressed: onBack,
                ),
                if (isGroup)
                  GestureDetector(
                    key: onGroupInfo != null
                        ? const Key('chat-mailbox-header-group-avatar-tap')
                        : null,
                    onTap: onGroupInfo,
                    child: const CircleAvatar(
                      backgroundColor: AppColors.mint,
                      child: Icon(Icons.groups_outlined, color: AppColors.ink),
                    ),
                  )
                else
                  _PeerAvatar(profile: profile),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    key: isGroup && onGroupInfo != null
                        ? const Key('chat-mailbox-header-group-tap')
                        : null,
                    behavior: HitTestBehavior.opaque,
                    onTap: isGroup ? onGroupInfo : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                peerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.drag_indicator_rounded,
                                size: 14, color: AppColors.mutedInk),
                          ],
                        ),
                        if (isGroup)
                          Text(
                            translated
                                ? tr('{0} thành viên · bản dịch theo hồ sơ',
                                    [memberCount])
                                : tr('{0} thành viên', [memberCount]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.mutedInk,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (onGroupInfo != null)
                  IconButton(
                    key: const Key('chat-mailbox-social-group-manage'),
                    tooltip: tr('Thông tin và quản lý nhóm'),
                    onPressed: onGroupInfo,
                    icon: const Icon(Icons.info_outline, color: AppColors.ink),
                  ),
                IconButton(
                  key: const Key('chat-mailbox-close-conv'),
                  tooltip: tr('Đóng hộp thư'),
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, color: AppColors.ink),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ConversationInput extends StatelessWidget {
  const _ConversationInput({
    required this.controller,
    required this.focusNode,
    required this.saving,
    required this.ready,
    required this.enabled,
    required this.canPickImage,
    required this.onSend,
    required this.onChanged,
    required this.selectedImage,
    required this.onPickImage,
    required this.onRemoveImage,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool saving;
  final bool ready;
  final bool enabled;
  final bool canPickImage;
  final VoidCallback onSend;
  final VoidCallback onChanged;
  final OperationalChatAlbumImageSelection? selectedImage;
  final VoidCallback onPickImage;
  final VoidCallback onRemoveImage;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.trim().isNotEmpty &&
        controller.text.runes.length <= 4000;
    final canSend = ready && (hasText || selectedImage != null);

    // The send button counts as part of the field: pressing it must not close the
    // keyboard.
    return TextFieldTapRegion(
        child: Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: enabled ? AppColors.cream : const Color(0xFFEFE9DF),
        border: const Border(
          top: BorderSide(color: AppColors.ink, width: 2),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selectedImage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(selectedImage!.previewBytes,
                        width: 56, height: 56, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(selectedImage!.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                  _StickerIconButton(
                    key: const Key('chat-remove-album-image'),
                    semanticLabel: tr('Bỏ ảnh đã chọn'),
                    onPressed: saving ? null : onRemoveImage,
                    icon: Icons.close_rounded,
                    surfaceColor: const Color(0xFFFFE6DE),
                    flat: true,
                  ),
                ],
              ),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (canPickImage) ...[
              _StickerIconButton(
                key: const Key('chat-pick-album-image'),
                semanticLabel: tr('Chọn một ảnh từ Album'),
                onPressed: !enabled || saving ? null : onPickImage,
                icon: Icons.photo_library_outlined,
                surfaceColor: AppColors.yellow,
                edgeColor: AppColors.duoOrange,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: TextField(
                  key: const Key('chat-compose'),
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 4,
                  enabled: enabled && selectedImage == null,
                  onChanged: (_) => onChanged(),
                  style: const TextStyle(fontSize: 14, color: AppColors.ink),
                  decoration: InputDecoration(
                    hintText: enabled
                        ? tr('Nhập tin nhắn...')
                        : tr('Nhóm đã đóng · chỉ đọc'),
                    hintStyle: const TextStyle(
                        fontSize: 13, color: AppColors.mutedInk),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _StickerIconButton(
              key: const Key('chat-send'),
              semanticLabel: tr('Gửi tin nhắn'),
              onPressed: canSend ? onSend : null,
              icon: Icons.send_rounded,
              customIcon: saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.ink,
                      ),
                    )
                  : null,
              surfaceColor: canSend ? AppColors.mint : const Color(0xFFE0D8CE),
              edgeColor: canSend ? const Color(0xFF43A989) : null,
            ),
          ]),
        ],
      ),
    ));
  }
}

class _StickerIconButton extends StatelessWidget {
  const _StickerIconButton({
    required this.semanticLabel,
    required this.icon,
    required this.onPressed,
    this.customIcon,
    this.surfaceColor = AppColors.softWhite,
    this.edgeColor,
    this.flat = false,
    this.showShadow = true,
    super.key,
  });

  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final Widget? customIcon;
  final Color surfaceColor;
  final Color? edgeColor;
  final bool flat;
  final bool showShadow;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: semanticLabel,
        child: SizedBox.square(
          dimension: 48,
          child: StickerButton(
            semanticLabel: semanticLabel,
            icon: customIcon ?? Icon(icon, size: 18),
            onPressed: onPressed,
            surfaceColor: surfaceColor,
            edgeColor: edgeColor,
            padding: const EdgeInsets.all(10),
            minHeight: 44,
            radius: 14,
            flat: flat,
            showShadow: showShadow,
          ),
        ),
      );
}

String? _status(ChatSendStatus status) => switch (status) {
      ChatSendStatus.pending => tr('Đang gửi...'),
      ChatSendStatus.sent => null,
      ChatSendStatus.blocked => tr('Không gửi được'),
    };

String _time(DateTime value) {
  final local = value.toLocal();
  return '${local.day}/${local.month} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
