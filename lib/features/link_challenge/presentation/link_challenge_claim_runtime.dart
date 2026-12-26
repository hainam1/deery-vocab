import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/services/server_error_message.dart';
import '../../../shared/widgets/top_notification.dart';
import '../../pet_shop/presentation/providers/shop_provider.dart';
import 'link_challenge_provider.dart';

/// After signing up, moves the score someone played as a visitor to the new
/// account and announces the gift.
class LinkChallengeClaimRuntime extends ConsumerStatefulWidget {
  const LinkChallengeClaimRuntime({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LinkChallengeClaimRuntime> createState() =>
      _LinkChallengeClaimRuntimeState();
}

class _LinkChallengeClaimRuntimeState
    extends ConsumerState<LinkChallengeClaimRuntime> {
  bool _busy = false;

  Future<void> _claim() async {
    if (_busy) return;
    _busy = true;
    final attempts = ref.read(visitorAttemptsProvider);
    try {
      final attemptId = await attempts.pending();
      if (attemptId == null || ref.read(shopOwnerProvider) == null) return;
      final link =
          await ref.read(linkChallengeGatewayProvider).claim(attemptId);
      await attempts.clearPending();
      if (!mounted) return;
      if (link.gift != null) {
        unawaited(ref.read(shopProvider.notifier).refresh());
      }
      showTopNotification(
        context,
        SnackBar(
          content: Text(
            link.gift == null
                ? tr('Đã giữ điểm thách đấu cho tài khoản của bạn.')
                : tr(
                    'Chào bạn mới! Điểm đã được giữ, Hamster Má Phính đang đợi trong tủ thú cưng.'),
          ),
        ),
      );
    } catch (error) {
      // A refused claim can never succeed; a lost connection is retried at the
      // next start.
      if (isServerRejection(error)) await attempts.clearPending();
      debugPrint('Claiming a challenge failed (${error.runtimeType}).');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(shopOwnerProvider, (previous, owner) {
      if (owner != null && owner != previous) unawaited(_claim());
    }, onError: (_, __) {});
    return widget.child;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(shopOwnerProvider) != null) unawaited(_claim());
    });
  }
}
