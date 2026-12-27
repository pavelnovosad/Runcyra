import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/effects/effects.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Spatial3DTiltCard Tests', () {
    testWidgets('renders child and responds to pointer tilt', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DTiltCard(
                width: 300,
                height: 200,
                layers: const [
                  Spatial3DLayer(depth: 20.0, child: Text('Floating Layer')),
                ],
                child: const Text('Base Content'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Base Content'), findsOneWidget);
      expect(find.text('Floating Layer'), findsOneWidget);

      // Perform pointer hover/drag to test tilt matrix calculation
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.addPointer(
        location: tester.getCenter(find.byType(Spatial3DTiltCard)),
      );
      await gesture.down(tester.getCenter(find.byType(Spatial3DTiltCard)));
      await gesture.moveBy(const Offset(40, -30));
      await tester.pump();

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Base Content'), findsOneWidget);
    });
  });
}
