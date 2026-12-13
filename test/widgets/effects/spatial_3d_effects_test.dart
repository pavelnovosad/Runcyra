import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/effects/effects.dart';
import 'package:athletics_app/screens/wellness/special_3d_effects_showcase_screen.dart';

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

  group('Spatial3DRunnerRig Tests', () {
    testWidgets(
      'renders articulated runner rig and responds to scrub and presets',
      (tester) async {
        final key = GlobalKey<Spatial3DRunnerRigState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Spatial3DRunnerRig(key: key, height: 300, cadence: 180),
            ),
          ),
        );

        expect(find.byType(Spatial3DRunnerRig), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 100));

        // Test camera presets
        key.currentState?.resetCameraSide();
        await tester.pump(const Duration(milliseconds: 50));

        key.currentState?.resetCameraFront();
        await tester.pump(const Duration(milliseconds: 50));

        key.currentState?.resetCameraIsometric();
        await tester.pump(const Duration(milliseconds: 50));

        // Test manual stride scrubbing
        key.currentState?.setManualScrub(0.35);
        await tester.pump(const Duration(milliseconds: 50));

        key.currentState?.resumeAutoRun();
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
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

  group('Spatial3DAudioOrb Tests', () {
    testWidgets('renders 3D audio-reactive pulsating orb', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DAudioOrb(
                bpm: 175.0,
                audioAmplitude: 0.8,
                height: 200,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DAudioOrb), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 120));
    });
  });

  group('Spatial3DCoverflow Tests', () {
    testWidgets('renders items and responds to swipe', (tester) async {
      int? changedIndex;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Spatial3DCoverflow(
              itemCount: 4,
              onIndexChanged: (idx) => changedIndex = idx,
              itemBuilder: (context, index, isCurrent) {
                return Container(
                  color: Colors.blue,
                  child: Center(child: Text('Card $index')),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Card 0'), findsWidgets);

      // Drag horizontally to scroll coverflow
      await tester.drag(find.byType(Spatial3DCoverflow), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(changedIndex, isNotNull);
    });
  });

  group('Hologram3DBeam Tests', () {
    testWidgets('renders volumetric beam with levitating child', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Hologram3DBeam(
                width: 200,
                height: 260,
                child: Icon(Icons.star, size: 40),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Hologram3DBeam), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
    });
  });

  group('FlipCard3D Tests', () {
    testWidgets('flips between front and back on tap', (tester) async {
      bool? isFrontState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 120,
                child: FlipCard3D(
                  onFlipChanged: (front) => isFrontState = front,
                  front: const Text('FRONT_SIDE'),
                  back: const Text('BACK_SIDE'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('FRONT_SIDE'), findsOneWidget);

      // Tap to flip
      await tester.tap(find.byType(FlipCard3D));
      await tester.pumpAndSettle();

      expect(isFrontState, isFalse);
      expect(find.text('BACK_SIDE'), findsOneWidget);

      // Tap again to flip back
      await tester.tap(find.byType(FlipCard3D));
      await tester.pumpAndSettle();

      expect(isFrontState, isTrue);
      expect(find.text('FRONT_SIDE'), findsOneWidget);
    });
  });

  group('Matrix3DPortal Tests', () {
    testWidgets('renders 3D perspective tunnel with child', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Matrix3DPortal(
              height: 200,
              speed: 1.5,
              child: Center(child: Text('SPEED TUNNEL')),
            ),
          ),
        ),
      );

      expect(find.byType(Matrix3DPortal), findsOneWidget);
      expect(find.text('SPEED TUNNEL'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 150));
    });
  });

  group('Special3DEffectsShowcaseScreen Tests', () {
    testWidgets('renders showcase screen and switches tabs', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Special3DEffectsShowcaseScreen()),
      );

      expect(find.text('3D SPATIAL STUDIO'), findsOneWidget);
      expect(find.text('3D Engine'), findsOneWidget);

      // Switch to 3D Runner Rig tab
      await tester.ensureVisible(find.text('3D Runner Rig'));
      await tester.tap(find.text('3D Runner Rig'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Spatial3DRunnerRig), findsOneWidget);

      // Switch to 3D Podium tab
      await tester.ensureVisible(find.text('3D Podium'));
      await tester.tap(find.text('3D Podium'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Spatial3DPodium), findsOneWidget);

      // Switch to 3D Tilt Cards tab
      await tester.ensureVisible(find.text('3D Tilt Cards'));
      await tester.tap(find.text('3D Tilt Cards'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Spatial3DTiltCard), findsOneWidget);
      expect(find.byType(Spatial3DAudioOrb), findsOneWidget);

      // Switch to 3D Coverflow tab
      await tester.ensureVisible(find.text('3D Coverflow'));
      await tester.tap(find.text('3D Coverflow'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Spatial3DCoverflow), findsOneWidget);

      // Switch to 3D Hologram tab
      await tester.ensureVisible(find.text('3D Hologram'));
      await tester.tap(find.text('3D Hologram'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Hologram3DBeam), findsOneWidget);

      // Switch to 3D Portal & Flips tab
      await tester.ensureVisible(find.text('3D Portal & Flips'));
      await tester.tap(find.text('3D Portal & Flips'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Matrix3DPortal), findsOneWidget);
      expect(find.byType(FlipCard3D), findsOneWidget);
    });
  });
}
