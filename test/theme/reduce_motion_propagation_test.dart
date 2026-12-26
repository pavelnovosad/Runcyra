import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/effects/ambient_loops.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_coverflow.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_tilt_card.dart';
import 'package:athletics_app/widgets/nutrition/macro_ring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _LiveLoopProbe extends StatefulWidget {
  const _LiveLoopProbe();

  @override
  State<_LiveLoopProbe> createState() => _LiveLoopProbeState();
}

class _LiveLoopProbeState extends State<_LiveLoopProbe>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  final AmbientLoops loops = AmbientLoops();
  int dependencyChanges = 0;

  @override
  void initState() {
    super.initState();
    controller = loops.add(
      AnimationController(vsync: this, duration: const Duration(seconds: 2)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    dependencyChanges++;
    loops.applyReducedMotion(AppMotion.reduced(context));
  }

  @override
  void dispose() {
    loops.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      'animating:${controller.isAnimating}',
      textDirection: TextDirection.ltr,
    );
  }
}

void main() {
  tearDown(() {
    AppMotion.reduceMotionOverride.value = false;
  });

  testWidgets(
    'AppMotion.reduceMotionOverride propagated via MediaQuery stops live repeat()',
    (tester) async {
      AppMotion.reduceMotionOverride.value = false;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) {
            return ValueListenableBuilder<bool>(
              valueListenable: AppMotion.reduceMotionOverride,
              child: child,
              builder: (context, reduced, innerChild) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(
                    disableAnimations: mq.disableAnimations || reduced,
                  ),
                  child: innerChild ?? const SizedBox.shrink(),
                );
              },
            );
          },
          home: const _LiveLoopProbe(),
        ),
      );
      await tester.pump();

      final state = tester.state<_LiveLoopProbeState>(
        find.byType(_LiveLoopProbe),
      );
      expect(state.controller.isAnimating, isTrue);
      final beforeDeps = state.dependencyChanges;

      AppMotion.reduceMotionOverride.value = true;
      await tester.pump();

      expect(state.dependencyChanges, greaterThan(beforeDeps));
      expect(state.controller.isAnimating, isFalse);
      expect(state.controller.value, AmbientLoops.restingValue);
    },
  );

  testWidgets(
    'AmbientLoops starts reduced when reduceMotionOverride is already true',
    (tester) async {
      AppMotion.reduceMotionOverride.value = true;
      await tester.pumpWidget(const MaterialApp(home: _LiveLoopProbe()));
      await tester.pump();

      final state = tester.state<_LiveLoopProbeState>(
        find.byType(_LiveLoopProbe),
      );
      expect(state.loops.isReduced, isTrue);
      expect(state.controller.isAnimating, isFalse);
      expect(state.controller.value, AmbientLoops.restingValue);
    },
  );

  testWidgets(
    'MacroRing honors OS MediaQuery.disableAnimations on initial mount',
    (tester) async {
      AppMotion.reduceMotionOverride.value = false;
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: MacroRing(
                progress: 0.75,
                size: 80,
                color: Colors.blue,
                label: 'Carbs',
                value: '75g',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final customPaints = tester.widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(MacroRing),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(customPaints, isNotEmpty);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    'Spatial3DTiltCard and Spatial3DCoverflow stay flat under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Spatial3DTiltCard(
                    width: 200,
                    height: 120,
                    child: SizedBox(
                      key: ValueKey('tilt_child'),
                      width: 200,
                      height: 120,
                    ),
                  ),
                  SizedBox(
                    height: 360,
                    child: Spatial3DCoverflow(
                      itemCount: 3,
                      itemWidth: 120,
                      itemHeight: 160,
                      itemBuilder: (context, index, isCurrent) =>
                          SizedBox(key: ValueKey('cover_$index')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final cardCenter = tester.getCenter(find.byType(Spatial3DTiltCard));
      final gesture = await tester.startGesture(cardCenter);
      await gesture.moveBy(const Offset(60, -40));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      final tiltTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(Spatial3DTiltCard),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(tiltTransform.transform, Matrix4.identity());

      final coverTransforms = tester.widgetList<Transform>(
        find.descendant(
          of: find.byType(Spatial3DCoverflow),
          matching: find.byType(Transform),
        ),
      );
      expect(coverTransforms, isNotEmpty);
      for (final t in coverTransforms) {
        // Static floor reflection uses rotateX(pi) with zero perspective.
        expect(t.transform.entry(3, 2), 0.0);
        expect(t.transform.entry(0, 2), 0.0);
        expect(t.transform.entry(2, 0), 0.0);
      }
    },
  );
}
