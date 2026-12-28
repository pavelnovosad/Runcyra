import 'dart:ui' show Tristate;

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/theme/app_motion.dart';
import 'package:athletics_app/widgets/common/accessible_adaptive_slider.dart';
import 'package:athletics_app/widgets/common/accessible_timing_gauge.dart';
import 'package:athletics_app/widgets/common/minigame_timing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestGaugePainter extends CustomPainter {
  final double pointerValue;
  _TestGaugePainter(this.pointerValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.blue;
    canvas.drawCircle(
      Offset(size.width * pointerValue, size.height / 2),
      6,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TestGaugePainter oldDelegate) =>
      oldDelegate.pointerValue != pointerValue;
}

class _ControllerHarness extends StatefulWidget {
  final Duration baseDuration;
  final double slowMultiplier;
  final Duration announcementThrottle;
  final MinigameStatusAnnouncer? announcer;
  final DateTime Function()? clock;
  final void Function(MinigameTimingController controller) onCreated;
  final String feedbackText;

  const _ControllerHarness({
    required this.onCreated,
    this.baseDuration = const Duration(milliseconds: 900),
    this.slowMultiplier = 10.0,
    this.announcementThrottle = const Duration(milliseconds: 250),
    this.announcer,
    this.clock,
    this.feedbackText = '',
  });

  @override
  State<_ControllerHarness> createState() => _ControllerHarnessState();
}

class _ControllerHarnessState extends State<_ControllerHarness>
    with SingleTickerProviderStateMixin {
  late final MinigameTimingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MinigameTimingController(
      vsync: this,
      baseDuration: widget.baseDuration,
      slowMultiplier: widget.slowMultiplier,
      announcementThrottle: widget.announcementThrottle,
      announcer: widget.announcer,
      clock: widget.clock,
    );
    widget.onCreated(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.syncWithContext(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: AccessibleTimingGauge(
          controller: _controller,
          painterBuilder: (v) => _TestGaugePainter(v),
          semanticLabel: 'Test timing gauge',
          feedbackText: widget.feedbackText,
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();
    AppMotion.reduceMotionOverride.value = false;
  });

  tearDown(() {
    AppMotion.reduceMotionOverride.value = false;
  });

  testWidgets(
    'defaults to No Timer at 0.5 under MediaQuery disableAnimations',
    (tester) async {
      late MinigameTimingController controller;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: _ControllerHarness(onCreated: (c) => controller = c),
          ),
        ),
      );
      await tester.pump();

      expect(controller.isReducedMotion, isTrue);
      expect(controller.mode, MinigameTimingMode.noTimer);
      expect(controller.isRunning, isFalse);
      expect(controller.value, closeTo(0.5, 1e-6));
      expect(find.byType(AccessibleAdaptiveSlider), findsOneWidget);

      // Oscillating modes stay disabled under Reduce Motion.
      controller.setMode(MinigameTimingMode.standard);
      expect(controller.mode, MinigameTimingMode.noTimer);
      expect(controller.isRunning, isFalse);

      // resetForNextRound never leaves pointer at 0.0 under Reduce Motion.
      controller.setManualValue(0.0);
      controller.resetForNextRound();
      expect(controller.value, closeTo(0.5, 1e-6));
      expect(controller.isRunning, isFalse);
    },
  );

  testWidgets('scales duration by 10x in Slow mode and toggles No Timer', (
    tester,
  ) async {
    late MinigameTimingController controller;
    await tester.pumpWidget(
      MaterialApp(
        home: _ControllerHarness(
          baseDuration: const Duration(milliseconds: 900),
          slowMultiplier: 10.0,
          onCreated: (c) => controller = c,
        ),
      ),
    );
    await tester.pump();

    expect(controller.mode, MinigameTimingMode.standard);
    expect(controller.effectiveDuration, const Duration(milliseconds: 900));
    expect(controller.isRunning, isTrue);
    expect(find.byType(AccessibleAdaptiveSlider), findsNothing);

    await tester.tap(find.text('Slow'));
    await tester.pump();
    expect(controller.mode, MinigameTimingMode.slow);
    expect(controller.effectiveDuration, const Duration(milliseconds: 9000));
    expect(controller.isRunning, isTrue);

    await tester.tap(find.text('No Timer'));
    await tester.pump();
    expect(controller.mode, MinigameTimingMode.noTimer);
    expect(controller.isRunning, isFalse);
    expect(find.byType(AccessibleAdaptiveSlider), findsOneWidget);

    // Single-pointer + stepper increments by 0.05 (divisions: 20).
    final before = controller.value;
    await tester.tap(find.byTooltip('Increase Pointer Position'));
    await tester.pump();
    expect(controller.value, closeTo((before + 0.05).clamp(0.0, 1.0), 1e-6));
  });

  testWidgets('reacts to runtime AppMotion.reduceMotionOverride', (
    tester,
  ) async {
    late MinigameTimingController controller;
    await tester.pumpWidget(
      MaterialApp(home: _ControllerHarness(onCreated: (c) => controller = c)),
    );
    await tester.pump();
    expect(controller.isRunning, isTrue);

    AppMotion.reduceMotionOverride.value = true;
    await tester.pump();

    expect(controller.isReducedMotion, isTrue);
    expect(controller.mode, MinigameTimingMode.noTimer);
    expect(controller.isRunning, isFalse);
    expect(controller.value, closeTo(0.5, 1e-6));
    expect(find.byType(AccessibleAdaptiveSlider), findsOneWidget);
  });

  testWidgets('deduplicates and throttles status announcements', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 12, 0, 0);
    final calls = <(String, Assertiveness)>[];
    late MinigameTimingController controller;

    await tester.pumpWidget(
      MaterialApp(
        home: _ControllerHarness(
          announcementThrottle: const Duration(milliseconds: 300),
          clock: () => now,
          announcer: (ctx, msg, {assertiveness = Assertiveness.polite}) async {
            calls.add((msg, assertiveness));
          },
          feedbackText: 'Perfect Attempt!',
          onCreated: (c) => controller = c,
        ),
      ),
    );
    await tester.pump();

    final context = tester.element(find.byType(AccessibleTimingGauge));
    controller.announceStatus(context, '100 m — Current Event 1 / 10');
    // Exact duplicate suppressed.
    controller.announceStatus(context, '100 m — Current Event 1 / 10');
    // Different message inside throttle window suppressed.
    now = now.add(const Duration(milliseconds: 100));
    controller.announceStatus(context, '200 m — Current Event 2 / 10');
    expect(calls, hasLength(1));

    // After throttle window, distinct message announces.
    now = now.add(const Duration(milliseconds: 300));
    controller.announceStatus(context, '200 m — Current Event 2 / 10');
    expect(calls, hasLength(2));

    // Force bypasses both dedup and throttle for explicit player feedback.
    controller.announceStatus(context, 'Foul!', assertive: true, force: true);
    expect(calls, hasLength(3));
    expect(calls.last, ('Foul!', Assertiveness.assertive));

    // Live region exists on feedback text.
    final liveRegionFinder = find.ancestor(
      of: find.text('Perfect Attempt!'),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    expect(liveRegionFinder, findsOneWidget);
  });

  testWidgets(
    'AccessibleTimingModeSelector exposes SemanticsAction.tap, focus, and disabled Reduce Motion states (31968876)',
    (tester) async {
      final handle = tester.ensureSemantics();

      late MinigameTimingController controller;
      await tester.pumpWidget(
        MaterialApp(home: _ControllerHarness(onCreated: (c) => controller = c)),
      );
      await tester.pump();

      final slowNode = tester.getSemantics(find.bySemanticsLabel('Slow'));
      expect(
        slowNode.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(
        slowNode.getSemanticsData().hasAction(SemanticsAction.focus),
        isTrue,
      );

      slowNode.owner!.performAction(slowNode.id, SemanticsAction.tap);
      await tester.pump();
      expect(controller.mode, MinigameTimingMode.slow);

      final noTimerNode = tester.getSemantics(
        find.bySemanticsLabel('No Timer'),
      );
      noTimerNode.owner!.performAction(noTimerNode.id, SemanticsAction.tap);
      await tester.pump();
      expect(controller.mode, MinigameTimingMode.noTimer);
      expect(find.byType(AccessibleAdaptiveSlider), findsOneWidget);

      // Under Reduce Motion, Standard and Slow remain disabled with no tap action.
      AppMotion.reduceMotionOverride.value = true;
      await tester.pump();
      final standardDisabled = tester.getSemantics(
        find.bySemanticsLabel('Standard'),
      );
      expect(
        standardDisabled.getSemanticsData().flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      expect(
        standardDisabled.getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );

      handle.dispose();
    },
  );
}
