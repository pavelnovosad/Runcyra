import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/performance/graphics_quality_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    GraphicsQualityService.instance.resetForTesting();
    await GraphicsQualityService.instance.init();
  });

  group('GraphicsQualityService Unit Tests', () {
    test('Default quality is balanced 60 FPS', () {
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.balanced,
      );
      expect(GraphicsQualityService.instance.targetFps, 60);
      expect(GraphicsQualityService.instance.isInitialized, isTrue);
    });

    test('Concurrent init calls resolve safely with memoization', () async {
      GraphicsQualityService.instance.resetForTesting();
      await Future.wait([
        GraphicsQualityService.instance.init(),
        GraphicsQualityService.instance.init(),
        GraphicsQualityService.instance.init(),
      ]);
      expect(GraphicsQualityService.instance.isInitialized, isTrue);
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.balanced,
      );
    });

    test('Switching presets persists index and updates notifier', () async {
      final service = GraphicsQualityService.instance;
      GraphicsQualityPreset? notifiedPreset;
      service.presetNotifier.addListener(() {
        notifiedPreset = service.presetNotifier.value;
      });

      // Switch to Battery Saver
      await service.setPreset(GraphicsQualityPreset.batterySaver);
      expect(service.currentPreset, GraphicsQualityPreset.batterySaver);
      expect(service.targetFps, 30);
      expect(notifiedPreset, GraphicsQualityPreset.batterySaver);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('app_graphics_preset'), 0);

      // Switch to Ultra Pro
      await service.setPreset(GraphicsQualityPreset.ultra);
      expect(service.currentPreset, GraphicsQualityPreset.ultra);
      expect(service.targetFps, 120);
      expect(notifiedPreset, GraphicsQualityPreset.ultra);
      expect(prefs.getInt('app_graphics_preset'), 2);

      // Switch back to Balanced
      await service.setPreset(GraphicsQualityPreset.balanced);
      expect(service.currentPreset, GraphicsQualityPreset.balanced);
      expect(service.targetFps, 60);
      expect(notifiedPreset, GraphicsQualityPreset.balanced);
      expect(prefs.getInt('app_graphics_preset'), 1);
    });

    test('Restores preset from SharedPreferences on init', () async {
      SharedPreferences.setMockInitialValues({
        'app_graphics_preset': 2,
      }); // Ultra
      GraphicsQualityService.instance.resetForTesting();
      await GraphicsQualityService.instance.init();

      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.ultra,
      );
      expect(GraphicsQualityService.instance.targetFps, 120);
    });

    test('Handles out-of-range persisted values gracefully', () async {
      SharedPreferences.setMockInitialValues({'app_graphics_preset': 999});
      GraphicsQualityService.instance.resetForTesting();
      await GraphicsQualityService.instance.init();

      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.balanced,
      );
    });

    test('Extension properties are valid for all presets', () {
      for (final preset in GraphicsQualityPreset.values) {
        expect(preset.qualityIndex, inInclusiveRange(0, 2));
        expect(preset.targetFps, anyOf(30, 60, 120));
        expect(preset.label, isNotEmpty);
        expect(preset.description, isNotEmpty);
      }
    });

    test('syncToUnity executes without throwing error', () {
      // Must not throw even when Unity is not loaded
      GraphicsQualityService.instance.syncToUnity();
    });
  });
}
