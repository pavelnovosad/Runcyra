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

  group('Spatial3DEngineView Tests', () {
    testWidgets('renders all 3D model types and handles camera controls', (
      tester,
    ) async {
      final key = GlobalKey<Spatial3DEngineViewState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Spatial3DEngineView(
              key: key,
              modelType: Spatial3DModelType.athleticsStadium,
              height: 300,
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DEngineView), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));

      // Test camera manipulation methods
      key.currentState?.setIsometricView();
      await tester.pump();

      key.currentState?.setTopView();
      await tester.pump();

      key.currentState?.resetCamera();
      await tester.pump();

      // Drag to rotate in 3D
      await tester.drag(
        find.byType(Spatial3DEngineView),
        const Offset(50, -30),
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('renders DNA helix, particle vortex, and wind tunnel models', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Spatial3DEngineView(
                  modelType: Spatial3DModelType.dnaHelix,
                  height: 100,
                ),
                Spatial3DEngineView(
                  modelType: Spatial3DModelType.particleVortex,
                  height: 100,
                ),
                Spatial3DEngineView(
                  modelType: Spatial3DModelType.aerodynamicWindTunnel,
                  height: 100,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DEngineView), findsNWidgets(3));
      await tester.pump(const Duration(milliseconds: 60));
    });
  });

  group('Spatial3DPodium Tests', () {
    testWidgets('renders 3D winner podium pedestals and triggers celebration', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Spatial3DPodium(
              height: 300,
              first: PodiumPlace(
                rank: 1,
                athleteName: 'Alpha Runner',
                performanceTime: '9.98s',
                avatarInitials: 'AR',
              ),
              second: PodiumPlace(
                rank: 2,
                athleteName: 'Beta Runner',
                performanceTime: '10.05s',
                avatarInitials: 'BR',
              ),
              third: PodiumPlace(
                rank: 3,
                athleteName: 'Gamma Runner',
                performanceTime: '10.12s',
                avatarInitials: 'GR',
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DPodium), findsOneWidget);
      expect(find.text('PODIUM CEREMONY'), findsOneWidget);

      // Tap to trigger confetti burst
      await tester.tap(find.byType(Spatial3DPodium));
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
