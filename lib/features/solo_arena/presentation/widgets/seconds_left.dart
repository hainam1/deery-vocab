import 'package:flutter/material.dart';

/// Counts whole seconds down from [duration], a time the server reported.
///
/// Later reports of the same time only correct it when they differ by more
/// than the network can explain.
class SecondsLeft extends StatefulWidget {
  const SecondsLeft({super.key, required this.duration, required this.builder});

  final Duration duration;
  final Widget Function(BuildContext context, int seconds) builder;

  @override
  State<SecondsLeft> createState() => _SecondsLeftState();
}

class _SecondsLeftState extends State<SecondsLeft>
    with SingleTickerProviderStateMixin {
  // The countdown is information, not decoration.
  late final _clock = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve);
  late Duration _from;

  Duration get _left => _from * (1 - _clock.value);

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _from = widget.duration;
    _clock.value = 0;
    if (_from > Duration.zero) {
      _clock
        ..duration = _from
        ..forward();
    }
  }

  @override
  void didUpdateWidget(SecondsLeft oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.duration - _left).abs() > const Duration(milliseconds: 1500)) {
      _start();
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
        builder: (context, _) =>
            widget.builder(context, (_left.inMilliseconds / 1000).ceil()),
      );
}

/// 125 seconds as "2:05".
String clockLabel(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
