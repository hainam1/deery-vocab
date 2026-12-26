import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../core/services/server_error_message.dart';
import '../../../shared/navigation/popup_box.dart';
import '../../../shared/widgets/ink_card.dart';
import '../../../shared/widgets/popup_page.dart';
import '../../../shared/widgets/sticker_button.dart';
import '../../../shared/widgets/top_notification.dart';
import '../../language_profile/domain/entities/language_profile.dart';
import '../../solo_arena/presentation/providers/arena_provider.dart';
import '../../solo_arena/presentation/widgets/arena_setup.dart';
import '../domain/link_challenge.dart';
import 'link_challenge_provider.dart';

/// Makes a new challenge link and lists the recent ones.
class MyChallengesScreen extends ConsumerStatefulWidget {
  const MyChallengesScreen({super.key});

  @override
  ConsumerState<MyChallengesScreen> createState() => _MyChallengesScreenState();
}

class _MyChallengesScreenState extends ConsumerState<MyChallengesScreen> {
  bool _busy = false;

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final link = await ref
          .read(linkChallengeGatewayProvider)
          .create(setup: ref.read(arenaSetupProvider));
      if (mounted) await openFromPopupBox(context, challengeRoute(link.code));
    } catch (error) {
      if (mounted) {
        showTopNotification(
            context, SnackBar(content: Text(serverErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final links = ref.watch(myLinkChallengesProvider);
    return PopupPage(
      title: tr('Thách đấu bằng link'),
      children: [
        InkCard(
          color: AppColors.paleGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Chơi 60 giây, gửi link qua Zalo hay Messenger. Bạn bè mở link là chơi luôn, không cần tài khoản.'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr('Mỗi bạn mới đăng ký từ link của bạn: bạn nhận 50 xu, bạn ấy nhận một thú cưng. Ai có link cũng thấy tên hiển thị và thú cưng của bạn.'),
                style: const TextStyle(
                  color: AppColors.mutedInk,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              ArenaSetupPicker(
                value: ref.watch(arenaSetupProvider),
                onChanged: _busy
                    ? null
                    : (setup) =>
                        ref.read(arenaSetupProvider.notifier).state = setup,
              ),
              const SizedBox(height: 16),
              StickerButton(
                key: const Key('challenge-create'),
                label: _busy ? tr('Đang chuẩn bị…') : tr('Tạo thử thách mới'),
                icon: const Icon(Icons.add_link_rounded, size: 22),
                surfaceColor: AppColors.duoGreen,
                minHeight: 54,
                fontSize: 17,
                expand: true,
                onPressed: _busy ? null : _create,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ...links.when(
          skipLoadingOnRefresh: true,
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [
            InkMessage(
              icon: Icons.cloud_off_rounded,
              title: serverErrorMessage(error),
              action: StickerButton(
                label: tr('Thử lại'),
                surfaceColor: AppColors.yellow,
                minHeight: 48,
                fontSize: 15,
                onPressed: () => ref.invalidate(myLinkChallengesProvider),
              ),
            ),
          ],
          data: (items) => [
            if (items.isNotEmpty)
              Text(
                tr('Link gần đây'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            for (final link in items) _row(link),
          ],
        ),
      ],
    );
  }

  Widget _row(LinkChallenge link) {
    final score = link.hostScore;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        button: true,
        child: InkWell(
          key: Key('challenge-link-${link.code}'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => openFromPopupBox(context, challengeRoute(link.code)),
          child: InkCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        score == null
                            ? tr('Bạn chưa chơi link này')
                            : tr('{0} điểm', [
                                MaterialLocalizations.of(context)
                                    .formatDecimal(score),
                              ]),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${languageLabel(link.setup.language)} · ${tr(link.setup.level.label)}',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        link.expired
                            ? tr('{0} lượt chơi · đã hết hạn', [link.players])
                            : tr('{0} lượt chơi', [link.players]),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
