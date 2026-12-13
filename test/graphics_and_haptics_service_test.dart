import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/performance/graphics_quality_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HapticService.init();
    await GraphicsQualityService.instance.init();
  });

  group('HapticService', () {
    test('defaults to enabled', () {
      expect(HapticService.isEnabled, isTrue);
    });

    test('updates and persists toggle', () async {
      await HapticService.setEnabled(false);
      expect(HapticService.isEnabled, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('app_haptics_enabled'), isFalse);

      await HapticService.setEnabled(true);
      expect(HapticService.isEnabled, isTrue);
      expect(prefs.getBool('app_haptics_enabled'), isTrue);
    });

    test('safe triggers for all styles', () async {
      await HapticService.trigger('light');
      await HapticService.trigger('medium');
      await HapticService.trigger('heavy');
      await HapticService.trigger('success');
      await HapticService.trigger('warning');
      await HapticService.trigger('error');
      await HapticService.trigger('selection');
      await HapticService.trigger('unknown_fallback');
    });
  });

  group('GraphicsQualityService', () {
    test('defaults to balanced 60 FPS', () {
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.balanced,
      );
      expect(GraphicsQualityService.instance.targetFps, 60);
    });

    test('switches to batterySaver 30 FPS and persists', () async {
      await GraphicsQualityService.instance.setPreset(
        GraphicsQualityPreset.batterySaver,
      );
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.batterySaver,
      );
      expect(GraphicsQualityService.instance.targetFps, 30);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('app_graphics_preset'), 0);
    });

    test('switches to ultra 120 FPS and updates notifier', () async {
      GraphicsQualityPreset? notifiedPreset;
      GraphicsQualityService.instance.presetNotifier.addListener(() {
        notifiedPreset = GraphicsQualityService.instance.presetNotifier.value;
      });

      await GraphicsQualityService.instance.setPreset(
        GraphicsQualityPreset.ultra,
      );
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.ultra,
      );
      expect(GraphicsQualityService.instance.targetFps, 120);
      expect(notifiedPreset, GraphicsQualityPreset.ultra);
    });

    test('preset extensions provide valid metadata', () {
      for (final preset in GraphicsQualityPreset.values) {
        expect(preset.targetFps, greaterThanOrEqualTo(30));
        expect(preset.label.isNotEmpty, isTrue);
        expect(preset.description.isNotEmpty, isTrue);
      }
    });
  });
}
