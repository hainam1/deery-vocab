import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';

/// Counts down the time the server reported for one question.
///
/// It is driven by a frame clock rather than the wall clock, so changing the
/// device time has no effect. The server still decides what counts as late.
class CountdownBar extends StatefulWidget {
  const CountdownBar({
    super.key,
    required this.remaining,
    required this.full,
    required this.running,
    required this.onExpired,
  });

  final Duration remaining;
  final Duration full;
  final bool running;
  final VoidCallback onExpired;

  @override
  State<CountdownBar> createState() => _CountdownBarState();
}

class _CountdownBarState extends State<CountdownBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: widget.remaining,
      // The countdown is information, not decoration.
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && widget.running) {
          widget.onExpired();
        }
      });
    if (widget.running) _start();
  }

  void _start() {
    if (_clock.duration == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.running) widget.onExpired();
      });
    } else {
      _clock.forward();
    }
  }

  @override
  void didUpdateWidget(CountdownBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.running && !oldWidget.running) {
      _start();
    } else if (!widget.running && oldWidget.running) {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _clock,
        builder: (context, _) {
          final left = widget.remaining * (1 - _clock.value);
          final seconds = (left.inMilliseconds / 1000).ceil();
          final urgent = seconds <= 5;
          final fraction = widget.full == Duration.zero
              ? 0.0
              : (left.inMilliseconds / widget.full.inMilliseconds)
                  .clamp(0.0, 1.0);
          return Semantics(
            label: tr('Còn {0} giây', [seconds]),
            excludeSemantics: true,
            child: Row(
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 20,
                  color: urgent ? const Color(0xFFB42318) : AppColors.ink,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 16,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: fraction,
                      heightFactor: 1,
                      child: ColoredBox(
                        color: urgent ? AppColors.coral : AppColors.mint,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Text(
                    '$seconds',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: urgent ? const Color(0xFFB42318) : AppColors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
}
