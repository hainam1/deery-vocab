import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../core/services/web_update/web_update.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_duel_provider.dart';
import 'arena_games.dart';
import 'seconds_left.dart';

/// Shows an invitation to a match in the middle of the screen, over whatever
/// page is open: the friend is waiting in the room right now.
class ArenaInviteHost extends ConsumerStatefulWidget {
  const ArenaInviteHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ArenaInviteHost> createState() => _ArenaInviteHostState();
}

class _ArenaInviteHostState extends ConsumerState<ArenaInviteHost> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(arenaInvitesProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invite = ref.watch(arenaInvitesProvider).firstOrNull;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: invite != null,
          child: ExcludeSemantics(
            excluding: invite != null,
            child: widget.child,
          ),
        ),
        if (invite != null) ...[
          const ModalBarrier(dismissible: false, color: Color(0x992B2118)),
          HoldWebUpdate(
            child: _InviteCard(
              key: ValueKey(invite.match.id),
              invite: invite,
              onAccepted: () =>
                  widget.router.push('/solo-arena/${invite.match.id}'),
            ),
          ),
        ],
      ],
    );
  }
}

class _InviteCard extends ConsumerStatefulWidget {
  const _InviteCard({
    super.key,
    required this.invite,
    required this.onAccepted,
  });

  final ArenaInvite invite;
  final VoidCallback onAccepted;

  @override
  ConsumerState<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends ConsumerState<_InviteCard> {
  bool _busy = false;
  String? _error;

  Future<void> _respond({required bool accept}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(arenaInvitesProvider.notifier)
          .respond(widget.invite, accept: accept);
      if (accept) widget.onAccepted();
    } catch (error) {
      if (mounted) setState(() => _error = serverErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.invite.match;
    final still = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      child: Padding(
        padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(20),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: still ? 1 : .8, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  explicitChildNodes: true,
                  label: tr('Lời thách đấu mới'),
                  child: InkCard(
                    key: const Key('arena-invite'),
                    color: AppColors.cream,
                    radius: 24,
                    borderWidth: 2.5,
                    padding: const EdgeInsets.all(20),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _content(match),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(ArenaMatch match) => [
        Center(
          child: AppUserAvatar(avatarUrl: match.opponentAvatarUrl, size: 76),
        ),
        const SizedBox(height: 12),
        Text(
          tr('{0} mời bạn đấu', [match.opponentName]),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            InkTag(
              label: tr(match.game.label),
              icon: arenaGameIcon(match.game),
            ),
            InkTag(
              label:
                  '${languageLabel(match.setup.language)} · ${tr(match.setup.level.label)}',
            ),
          ],
        ),
        if (match.bet > 0) ...[
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                tr('Mỗi người cược'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              CoinAmount(amount: match.bet, size: 17),
            ],
          ),
        ],
        const SizedBox(height: 10),
        SecondsLeft(
          duration: widget.invite.expiresIn,
          builder: (_, seconds) => Text(
            tr('Bạn ấy đang chờ trong phòng · {0}', [clockLabel(seconds)]),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFB42318),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        StickerButton(
          key: const Key('arena-invite-accept'),
          label: tr('Vào đấu'),
          minHeight: 54,
          fontSize: 18,
          expand: true,
          surfaceColor: AppColors.duoGreen,
          onPressed: _busy ? null : () => _respond(accept: true),
        ),
        const SizedBox(height: 10),
        StickerButton(
          key: const Key('arena-invite-decline'),
          label: tr('Từ chối'),
          minHeight: 48,
          fontSize: 15,
          expand: true,
          onPressed: _busy ? null : () => _respond(accept: false),
        ),
      ];
}
