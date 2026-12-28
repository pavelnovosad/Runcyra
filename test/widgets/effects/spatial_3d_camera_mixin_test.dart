import 'package:athletics_app/widgets/common/single_pointer_orbit_controls.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_camera_mixin.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_cardio_matrix.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_discus_vortex.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_exploded_shoe.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_foot_strike_map.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_hurdle_kinematics.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_javelin_aero.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_jump_trajectory.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_pole_vault_mechanics.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_relay_exchange.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_stadium_track.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_start_block_rig.dart';
import 'package:athletics_app/widgets/effects/spatial_3d_trophy_showcase.dart';
import 'package:athletics_app/widgets/effects/vector_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestCameraHost extends StatefulWidget {
  const _TestCameraHost({super.key});

  @override
  State<_TestCameraHost> createState() => _TestCameraHostState();
}

class _TestCameraHostState extends State<_TestCameraHost>
    with Spatial3DCameraMixin {
  @override
  Widget build(BuildContext context) {
    return buildSpatialOrbitControls();
  }
}

void main() {
  group('Spatial3DProjector', () {
    test('projects Y-down and Y-up points accurately', () {
      const origin = Vector3D(0, 0, 0);
      const upPoint = Vector3D(0, 1, 0);
      const center = Offset(200, 150);

      const yDown = Spatial3DProjector(
        pitch: 0,
        yaw: 0,
        zoom: 1.0,
        center: center,
        focalLength: 300,
        cameraDistance: 5.0,
        yUp: false,
      );
      const yUp = Spatial3DProjector(
        pitch: 0,
        yaw: 0,
        zoom: 1.0,
        center: center,
        focalLength: 300,
        cameraDistance: 5.0,
        yUp: true,
      );

      expect(yDown.project(origin), center);
      expect(yUp.project(origin), center);
      expect(yDown.project(upPoint).dy, greaterThan(center.dy));
      expect(yUp.project(upPoint).dy, lessThan(center.dy));
      expect(
        (yDown.project(upPoint).dy - center.dy).abs(),
        closeTo((yUp.project(upPoint).dy - center.dy).abs(), 1e-6),
      );
    });

    test('projects Z-up and pitch-first coordinates consistently', () {
      const origin = Vector3D(0, 0, 0);
      const center = Offset(160, 120);

      const zUp = Spatial3DProjector(
        pitch: 0.4,
        yaw: 0.2,
        zoom: 1.2,
        center: center,
        focalLength: 460,
        cameraDistance: 500,
        minDepth: 10.0,
      );
      expect(zUp.projectZUp(origin), center);
      final elevated = zUp.projectZUp(const Vector3D(0, 0, 50));
      expect(elevated.dy, lessThan(center.dy));

      const pitchFirst = Spatial3DProjector(
        pitch: 0.25,
        yaw: -0.55,
        zoom: 1.0,
        center: center,
        focalLength: 600,
        cameraDistance: 720,
        minDepth: 100.0,
      );
      final originRes = pitchFirst.projectPitchFirst(origin);
      expect(originRes.offset, center);
      expect(originRes.depth, closeTo(0.0, 1e-6));
      final liftedRes = pitchFirst.projectPitchFirst(const Vector3D(0, 50, 0));
      expect(liftedRes.offset.dy, lessThan(center.dy));
    });
  });

  group('Spatial3DTextCache', () {
    test('evicts least-recently-used entry when maxEntries exceeded', () {
      final cache = Spatial3DTextCache(maxEntries: 2);
      const style = TextStyle(fontSize: 12);

      cache.getOrCreate(key: 'a', text: 'A', style: style);
      cache.getOrCreate(key: 'b', text: 'B', style: style);
      // Touch 'a' so 'b' becomes LRU
      cache.getOrCreate(key: 'a', text: 'A', style: style);
      cache.getOrCreate(key: 'c', text: 'C', style: style);

      expect(cache.length, 2);
      cache.clear();
      expect(cache.length, 0);
    });
  });

  group('Spatial3DCameraMixin', () {
    testWidgets('clamps pitch/zoom and decays inertia', (tester) async {
      final key = GlobalKey<_TestCameraHostState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: _TestCameraHost(key: key)),
        ),
      );
      final state = key.currentState!;
      state.applyCameraPreset(pitch: 99, yaw: 1.0, zoom: 99);
      expect(state.cameraPitch, state.maxCameraPitch);
      expect(state.cameraZoom, state.maxCameraZoom);

      state.cameraYawVelocity = 0.05;
      final moved = state.stepCameraInertia();
      expect(moved, isTrue);
      expect(state.cameraYawVelocity, lessThan(0.05));

      state.resetCamera();
      expect(state.cameraPitch, state.defaultCameraPitch);
      expect(state.cameraYaw, state.defaultCameraYaw);
      expect(state.cameraZoom, state.defaultCameraZoom);
      expect(state.stepCameraInertia(), isFalse);
    });

    testWidgets(
      'all 12 migrated studios wire SinglePointerOrbitControls with onTogglePause',
      (tester) async {
        for (final widget in const <Widget>[
          Spatial3DDiscusThrowVortex(autoPlay: false),
          Spatial3DPoleVaultMechanics(autoPlay: false),
          Spatial3DHurdleKinematics(autoPlay: false),
          Spatial3DRelayExchange(autoPlay: false),
          Spatial3DCardioMatrix(),
          Spatial3DExplodedShoe(),
          Spatial3DFootStrikeMap(isAnimated: false),
          Spatial3DJavelinAero(),
          Spatial3DJumpTrajectory(),
          Spatial3DStadiumTrack(),
          Spatial3DStartBlockRig(),
          Spatial3DTrophyShowcase(autoRotate: false),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: SingleChildScrollView(child: widget)),
            ),
          );
          final controls = tester.widget<SinglePointerOrbitControls>(
            find.byType(SinglePointerOrbitControls),
          );
          expect(
            controls.onTogglePause,
            isNotNull,
            reason: '${widget.runtimeType} must wire onTogglePause',
          );
        }
      },
    );
  });
}
