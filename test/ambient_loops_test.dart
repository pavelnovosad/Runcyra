import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/widgets/effects/ambient_loops.dart';

class _Host extends StatefulWidget {
  const _Host({required this.loops});

  final AmbientLoops loops;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = widget.loops.add(
      AnimationController(vsync: this, duration: const Duration(seconds: 4)),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('a registered loop starts running', (WidgetTester tester) async {
    final AmbientLoops loops = AmbientLoops();
    await tester.pumpWidget(_Host(loops: loops));

    final _HostState state = tester.state(find.byType(_Host));
    expect(state.controller.isAnimating, isTrue);

    loops.dispose();
  });

  testWidgets('loops stop while the app is backgrounded and resume after', (
    WidgetTester tester,
  ) async {
    final AmbientLoops loops = AmbientLoops();
    await tester.pumpWidget(_Host(loops: loops));
    final _HostState state = tester.state(find.byType(_Host));

    loops.handleLifecycle(AppLifecycleState.paused);
    expect(
      state.controller.isAnimating,
      isFalse,
      reason: 'a backgrounded screen must not keep burning frames',
    );

    loops.handleLifecycle(AppLifecycleState.resumed);
    expect(state.controller.isAnimating, isTrue);

    loops.dispose();
  });

  testWidgets('reduced motion parks the loops at a fixed frame', (
    WidgetTester tester,
  ) async {
    final AmbientLoops loops = AmbientLoops();
    await tester.pumpWidget(_Host(loops: loops));
    final _HostState state = tester.state(find.byType(_Host));

    loops.applyReducedMotion(true);
    expect(state.controller.isAnimating, isFalse);
    expect(state.controller.value, AmbientLoops.restingValue);
    expect(loops.isReduced, isTrue);

    // Painters keep reading an ordinary value, so nothing renders blank.
    expect(loops.oneShot(const Duration(seconds: 1)), Duration.zero);

    loops.applyReducedMotion(false);
    expect(state.controller.isAnimating, isTrue);
    expect(
      loops.oneShot(const Duration(seconds: 1)),
      const Duration(seconds: 1),
    );

    loops.dispose();
  });

  testWidgets('reduced motion wins over a resume', (WidgetTester tester) async {
    final AmbientLoops loops = AmbientLoops();
    await tester.pumpWidget(_Host(loops: loops));
    final _HostState state = tester.state(find.byType(_Host));

    loops.applyReducedMotion(true);
    loops.handleLifecycle(AppLifecycleState.paused);
    loops.handleLifecycle(AppLifecycleState.resumed);

    expect(
      state.controller.isAnimating,
      isFalse,
      reason: 'coming back to the foreground must not override the preference',
    );

    loops.dispose();
  });
}
