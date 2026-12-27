import 'dart:io';

import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/effects/matrix_3d_portal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestPausableWidget extends StatefulWidget {
  const _TestPausableWidget({
    super.key,
    required this.onControllerReady,
    this.mode = PausableAnimationMode.repeat,
    this.duration = const Duration(seconds: 2),
  });

  final void Function(
    AnimationController controller,
    _TestPausableWidgetState state,
  )
  onControllerReady;
  final PausableAnimationMode mode;
  final Duration duration;

  @override
  State<_TestPausableWidget> createState() => _TestPausableWidgetState();
}

class _TestPausableWidgetState extends State<_TestPausableWidget>
    with SingleTickerProviderStateMixin, PausableAnimationMixin {
  late final AnimationController controller;
  bool runPredicate = true;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(vsync: this, duration: widget.duration);
    registerPausableAnimation(
      controller,
      mode: widget.mode,
      shouldRun: () => runPredicate,
    );
    widget.onControllerReady(controller, this);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  tearDown(() {
    AppMotion.pauseLiveUpdates.value = false;
    AppMotion.reduceMotionOverride.value = false;
  });

  testWidgets(
    'PausableAnimationMixin honors pauseLiveUpdates, reduceMotionOverride, shouldRun, and 5s cap',
    (tester) async {
      late AnimationController ctrl;
      late _TestPausableWidgetState state;
      await tester.pumpWidget(
        MaterialApp(
          home: _TestPausableWidget(
            onControllerReady: (c, s) {
              ctrl = c;
              state = s;
            },
          ),
        ),
      );
      expect(ctrl.isAnimating, isTrue);

      AppMotion.pauseLiveUpdates.value = true;
      expect(ctrl.isAnimating, isFalse);

      AppMotion.pauseLiveUpdates.value = false;
      expect(ctrl.isAnimating, isTrue);

      AppMotion.reduceMotionOverride.value = true;
      expect(ctrl.isAnimating, isFalse);

      AppMotion.reduceMotionOverride.value = false;
      expect(ctrl.isAnimating, isTrue);

      state.runPredicate = false;
      state.syncPausableAnimations();
      expect(ctrl.isAnimating, isFalse);

      // Decorative oneShotCapped caps duration > 5s down to 4500ms.
      late AnimationController capped;
      await tester.pumpWidget(
        MaterialApp(
          home: _TestPausableWidget(
            key: const ValueKey('capped'),
            mode: PausableAnimationMode.oneShotCapped,
            duration: const Duration(seconds: 8),
            onControllerReady: (c, _) => capped = c,
          ),
        ),
      );
      expect(capped.duration, const Duration(milliseconds: 4500));
    },
  );

  testWidgets('Matrix3DPortal settles cleanly within 5 seconds (WCAG G11)', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Matrix3DPortal(height: 180))),
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
    expect(find.byType(Matrix3DPortal), findsOneWidget);
  });

  test('all 4 remaining c3f24ea5 files adopt PausableAnimationMixin', () {
    for (final path in const <String>[
      'lib/widgets/effects/matrix_3d_portal.dart',
      'lib/widgets/training/gps_route_recording_card.dart',
      'lib/widgets/social/cinematic_reel_story_modal.dart',
      'lib/screens/wellness/cognitive_reflex_screen.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(
        src,
        contains('PausableAnimationMixin'),
        reason: '$path must mix in PausableAnimationMixin',
      );
    }
  });
}
