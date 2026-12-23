import 'package:athletics_app/widgets/cyra/cyra_focus_visibility_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('scrolls focused widget clear of bottom and top floating chrome', (
    tester,
  ) async {
    final controller = ScrollController();
    final topNode = FocusNode();
    final bottomNode = FocusNode();
    addTearDown(() {
      controller.dispose();
      topNode.dispose();
      bottomNode.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 400,
            child: CyraFocusVisibilityScope(
              topObscuredHeight: 80,
              bottomObscuredHeight: 100,
              child: ListView(
                controller: controller,
                children: [
                  const SizedBox(height: 20),
                  Focus(
                    focusNode: topNode,
                    child: const SizedBox(height: 40, child: Text('Top')),
                  ),
                  const SizedBox(height: 260),
                  Focus(
                    focusNode: bottomNode,
                    child: const SizedBox(height: 40, child: Text('Bottom')),
                  ),
                  const SizedBox(height: 400),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Bottom item starts at y=320..360, obscured by 100px bottom chrome (safeBottom=292).
    bottomNode.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(controller.offset, greaterThanOrEqualTo(60));

    // Scroll to 0 and focus top item at y=20..60, obscured by 80px top chrome (safeTop=88).
    controller.jumpTo(40);
    await tester.pump();
    topNode.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(controller.offset, lessThanOrEqualTo(10));
  });

  testWidgets('dynamic reportTopObscuredHeight clears pinned sliver bar', (
    tester,
  ) async {
    final controller = ScrollController();
    final topNode = FocusNode();
    addTearDown(() {
      controller.dispose();
      topNode.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 400,
            child: CyraFocusVisibilityScope(
              child: Builder(
                builder: (ctx) {
                  CyraFocusVisibilityScope.reportTopObscuredHeight(ctx, 90);
                  return ListView(
                    controller: controller,
                    children: [
                      const SizedBox(height: 120),
                      Focus(
                        focusNode: topNode,
                        child: const SizedBox(height: 40, child: Text('Item')),
                      ),
                      const SizedBox(height: 600),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    // Scroll so item sits at y=40..80 (behind 90px reported pinned header).
    controller.jumpTo(80);
    await tester.pump();
    topNode.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(controller.offset, lessThanOrEqualTo(25));
  });
}
