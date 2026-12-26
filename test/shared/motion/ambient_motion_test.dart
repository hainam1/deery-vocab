import 'package:capy_vocab/shared/motion/ambient_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Flame extends StatefulWidget {
  const _Flame();

  @override
  State<_Flame> createState() => _FlameState();
}

class _FlameState extends State<_Flame> with AmbientMotion {
  int ticks = 0;

  @override
  void onAmbientTick(double seconds) => ticks++;

  @override
  void onAmbientStop() => ticks = 0;

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

Widget _page({
  double above = 0,
  bool reducedMotion = false,
  bool covered = false,
}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reducedMotion),
        child: TickerMode(
          enabled: !covered,
          child: AmbientMotionScope(
            child: ListView(
              // Keeps the decoration alive while it is out of view.
              scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
              children: [
                SizedBox(height: above),
                const _Flame(),
                const SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  const second = Duration(seconds: 1);
  _FlameState flame(WidgetTester tester) =>
      tester.state<_FlameState>(find.byType(_Flame, skipOffstage: false));

  testWidgets('moves at the slow shared rhythm', (tester) async {
    await tester.pumpWidget(_page());
    await tester.pump(second);
    expect(
      flame(tester).ticks,
      closeTo(AmbientClock.framesPerSecond, 1),
    );
  });

  testWidgets('stands still with reduced motion', (tester) async {
    await tester.pumpWidget(_page(reducedMotion: true));
    await tester.pump(second);
    expect(flame(tester).ticks, 0);

    await tester.pumpWidget(_page());
    await tester.pump(second);
    expect(flame(tester).ticks, isPositive);
    await tester.pumpWidget(_page(reducedMotion: true));
    await tester.pump(second);
    expect(flame(tester).ticks, 0);
  });

  testWidgets('stands still under another page', (tester) async {
    await tester.pumpWidget(_page(covered: true));
    await tester.pump(second);
    expect(flame(tester).isAmbientMoving, isFalse);
  });

  testWidgets('stands still while out of view', (tester) async {
    await tester.pumpWidget(_page(above: 1500));
    await tester.pump(second);
    expect(flame(tester).isAmbientMoving, isTrue);
    expect(flame(tester).ticks, 0);
  });

  testWidgets('rests during a scroll and goes on after it', (tester) async {
    await tester.pumpWidget(_page(above: 300));
    final finger = await tester.startGesture(const Offset(200, 500));
    await finger.moveBy(const Offset(0, -40));
    await tester.pump();
    final before = flame(tester).ticks;
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -5));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(flame(tester).ticks, before);
    await finger.up();
    await tester.pump(second);
    await tester.pump(second);
    expect(flame(tester).ticks, greaterThan(before));
  });

  testWidgets('no timer is left behind', (tester) async {
    await tester.pumpWidget(_page());
    await tester.pump(second);
    // The test itself fails when the clock still runs after this.
    await tester.pumpWidget(const SizedBox());
  });
}
