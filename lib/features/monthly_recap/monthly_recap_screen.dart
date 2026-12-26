import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/server_error_message.dart';
import '../../shared/share/share_picture.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/popup_page.dart';
import '../../shared/widgets/sticker_button.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import 'monthly_recap.dart';
import 'recap_slides.dart';

/// A month as a handful of story pictures. Nothing leaves the device until
/// the share button is pressed.
class MonthlyRecapScreen extends ConsumerStatefulWidget {
  const MonthlyRecapScreen({super.key, this.now});

  /// Replaces the clock in tests.
  final DateTime? now;

  @override
  ConsumerState<MonthlyRecapScreen> createState() => _MonthlyRecapScreenState();
}

class _MonthlyRecapScreenState extends ConsumerState<MonthlyRecapScreen> {
  final _picture = GlobalKey();
  late final DateTime _now = widget.now ?? DateTime.now();
  late DateTime _month = recapMonth(_now);
  int _slide = 0;

  void _changeMonth(int by) => setState(() {
        _month = DateTime(_month.year, _month.month + by);
        _slide = 0;
      });

  @override
  Widget build(BuildContext context) {
    final recap = ref.watch(monthlyRecapProvider(_month));
    final thing = ref.watch(recapThingProvider(_month));
    final last = DateTime(_now.year, _now.month);
    final first = DateTime(_now.year, _now.month - 11);
    return PopupPage(
      title: tr('Tổng kết tháng'),
      onRefresh: () async => ref.refresh(monthlyRecapProvider(_month).future),
      children: [
        Row(
          children: [
            _arrow(
              const Key('recap-previous-month'),
              Icons.chevron_left_rounded,
              tr('Tháng trước'),
              _month.isAfter(first) ? () => _changeMonth(-1) : null,
            ),
            Expanded(
              child: Text(
                tr('Tháng {0}/{1}', [_month.month, _month.year]),
                key: const Key('recap-month'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            _arrow(
              const Key('recap-next-month'),
              Icons.chevron_right_rounded,
              tr('Tháng sau'),
              _month.isBefore(last) ? () => _changeMonth(1) : null,
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (recap.hasError && !recap.isLoading)
          InkMessage(
            icon: Icons.cloud_off_rounded,
            title: serverErrorMessage(recap.error!),
            action: StickerButton(
              label: tr('Thử lại'),
              surfaceColor: AppColors.yellow,
              minHeight: 48,
              fontSize: 15,
              onPressed: () => ref.invalidate(monthlyRecapProvider(_month)),
            ),
          )
        // Waiting for the album too, so slides do not shift under the finger.
        else if (!recap.hasValue || (thing.isLoading && !thing.hasValue))
          const Padding(
            padding: EdgeInsets.all(60),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ..._slides(recap.requireValue, thing.valueOrNull),
      ],
    );
  }

  Widget _arrow(
    Key key,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed,
  ) =>
      IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: 32,
        color: AppColors.ink,
        icon: Icon(icon),
      );

  List<Widget> _slides(MonthlyRecap recap, RecapThing? thing) {
    final slides = recapSlides(
      recap: recap,
      thing: thing,
      month: _month,
      loadout: ref.watch(petLoadoutProvider),
    );
    if (slides.isEmpty) {
      return [
        InkMessage(
          icon: Icons.calendar_month_rounded,
          title: tr('Tháng này còn trống. Học một bài để có chuyện kể nhé!'),
          action: StickerButton(
            label: tr('Vào học một bài'),
            surfaceColor: AppColors.duoGreen,
            minHeight: 48,
            fontSize: 15,
            onPressed: () => context.go('/home'),
          ),
        ),
      ];
    }
    final index = _slide.clamp(0, slides.length - 1);
    return [
      GestureDetector(
        onHorizontalDragEnd: (drag) {
          final speed = drag.primaryVelocity ?? 0;
          if (speed < -200 && index < slides.length - 1) {
            setState(() => _slide = index + 1);
          } else if (speed > 200 && index > 0) {
            setState(() => _slide = index - 1);
          }
        },
        child: Center(
          child: SizedBox(
            width: 300,
            child: InkCard(
              radius: 22,
              padding: EdgeInsets.zero,
              clip: true,
              elevation: 5,
              child: SharePicture(boundary: _picture, child: slides[index]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _arrow(
            const Key('recap-previous'),
            Icons.arrow_back_rounded,
            tr('Hình trước'),
            index > 0 ? () => setState(() => _slide = index - 1) : null,
          ),
          Text(
            '${index + 1}/${slides.length}',
            key: const Key('recap-position'),
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          _arrow(
            const Key('recap-next'),
            Icons.arrow_forward_rounded,
            tr('Hình sau'),
            index < slides.length - 1
                ? () => setState(() => _slide = index + 1)
                : null,
          ),
        ],
      ),
      const SizedBox(height: 10),
      ShareButtons(
        boundary: _picture,
        fileName: 'deery-${_month.year}-${_month.month}-${index + 1}.png',
        text: tr('Tháng {0} của tớ trên Deery Vocab', [_month.month]),
      ),
    ];
  }
}
