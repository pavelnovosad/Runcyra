import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/performance/graphics_quality_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

/// Test widget exercising HapticService interactions.
class HapticSettingsTestWidget extends StatefulWidget {
  const HapticSettingsTestWidget({super.key});

  @override
  State<HapticSettingsTestWidget> createState() =>
      _HapticSettingsTestWidgetState();
}

class _HapticSettingsTestWidgetState extends State<HapticSettingsTestWidget> {
  bool _enabled = HapticService.isEnabled;
  int _tapCount = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            SwitchListTile(
              key: const Key('haptics_switch'),
              title: const Text('Haptics Feedback'),
              value: _enabled,
              onChanged: (val) async {
                await HapticService.setEnabled(val);
                setState(() {
                  _enabled = val;
                });
              },
            ),
            ElevatedButton(
              key: const Key('haptic_btn_light'),
              onPressed: () {
                HapticService.light();
                setState(() => _tapCount++);
              },
              child: const Text('Light Impact'),
            ),
            ElevatedButton(
              key: const Key('haptic_btn_success'),
              onPressed: () {
                HapticService.success();
                setState(() => _tapCount++);
              },
              child: const Text('Success Impact'),
            ),
            Text('Taps: $_tapCount', key: const Key('haptic_tap_count')),
          ],
        ),
      ),
    );
  }
}

/// Test widget exercising GraphicsQualityService interactions.
class GraphicsQualitySettingsWidget extends StatelessWidget {
  const GraphicsQualitySettingsWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<GraphicsQualityPreset>(
          valueListenable: GraphicsQualityService.instance.presetNotifier,
          builder: (context, preset, _) {
            return Column(
              children: [
                Text(
                  'Active Preset: ${preset.name}',
                  key: const Key('active_preset_text'),
                ),
                Text(
                  'Target FPS: ${preset.targetFps}',
                  key: const Key('target_fps_text'),
                ),
                ElevatedButton(
                  key: const Key('btn_battery_saver'),
                  onPressed: () => GraphicsQualityService.instance.setPreset(
                    GraphicsQualityPreset.batterySaver,
                  ),
                  child: const Text('Battery Saver'),
                ),
                ElevatedButton(
                  key: const Key('btn_balanced'),
                  onPressed: () => GraphicsQualityService.instance.setPreset(
                    GraphicsQualityPreset.balanced,
                  ),
                  child: const Text('Balanced'),
                ),
                ElevatedButton(
                  key: const Key('btn_ultra'),
                  onPressed: () => GraphicsQualityService.instance.setPreset(
                    GraphicsQualityPreset.ultra,
                  ),
                  child: const Text('Ultra Pro'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Test widget exercising OfflineModeService interactions.
class OfflineModeBannerWidget extends StatelessWidget {
  const OfflineModeBannerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: OfflineModeService.instance.offlineModeNotifier,
          builder: (context, isOffline, _) {
            return Column(
              children: [
                Text(
                  isOffline ? 'OFFLINE_ACTIVE' : 'ONLINE_ACTIVE',
                  key: const Key('offline_status_badge'),
                ),
                Text(
                  OfflineModeService.instance.statusTitle,
                  key: const Key('offline_title_text'),
                ),
                Switch(
                  key: const Key('offline_toggle_switch'),
                  value: isOffline,
                  onChanged: (val) =>
                      OfflineModeService.instance.setOfflineMode(val),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Test widget exercising SecureStorageService interactions.
class SecureProfileTestWidget extends StatefulWidget {
  const SecureProfileTestWidget({super.key});

  @override
  State<SecureProfileTestWidget> createState() =>
      _SecureProfileTestWidgetState();
}

class _SecureProfileTestWidgetState extends State<SecureProfileTestWidget> {
  String _athleteName = 'Loading...';
  String _personalBest = '--';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  void _loadProfile() {
    setState(() {
      _athleteName =
          SecureStorageService.instance.getString('athlete_name') ??
          'Guest Athlete';
      _personalBest =
          SecureStorageService.instance.getString('personal_best_100m') ??
          '10.20s';
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            Text('Athlete: $_athleteName', key: const Key('profile_name')),
            Text('PB: $_personalBest', key: const Key('profile_pb')),
            ElevatedButton(
              key: const Key('save_pb_btn'),
              onPressed: () async {
                await SecureStorageService.instance.put(
                  'athlete_name',
                  'Pavel Novosad',
                );
                await SecureStorageService.instance.put(
                  'personal_best_100m',
                  '9.85s',
                );
                _loadProfile();
              },
              child: const Text('Save New Record'),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HapticService.resetForTesting();
    GraphicsQualityService.instance.resetForTesting();
    OfflineModeService.instance.resetForTesting();
    SecureStorageService.instance.setMockInitialized();

    await HapticService.init();
    await GraphicsQualityService.instance.init();
    await OfflineModeService.instance.init();
  });

  group('Critical Services Widget Tests', () {
    testWidgets(
      'HapticSettingsTestWidget renders and handles tap interactions',
      (tester) async {
        await tester.pumpWidget(const HapticSettingsTestWidget());

        expect(find.text('Haptics Feedback'), findsOneWidget);
        expect(find.text('Taps: 0'), findsOneWidget);

        // Tap light impact
        await tester.tap(find.byKey(const Key('haptic_btn_light')));
        await tester.pumpAndSettle();
        expect(find.text('Taps: 1'), findsOneWidget);

        // Tap success impact
        await tester.tap(find.byKey(const Key('haptic_btn_success')));
        await tester.pumpAndSettle();
        expect(find.text('Taps: 2'), findsOneWidget);

        // Toggle switch to false
        await tester.tap(find.byKey(const Key('haptics_switch')));
        await tester.pumpAndSettle();
        expect(HapticService.isEnabled, isFalse);
      },
    );

    testWidgets('GraphicsQualitySettingsWidget reacts to preset changes', (
      tester,
    ) async {
      await tester.pumpWidget(const GraphicsQualitySettingsWidget());

      expect(find.text('Active Preset: balanced'), findsOneWidget);
      expect(find.text('Target FPS: 60'), findsOneWidget);

      // Select Battery Saver
      await tester.tap(find.byKey(const Key('btn_battery_saver')));
      await tester.pumpAndSettle();

      expect(find.text('Active Preset: batterySaver'), findsOneWidget);
      expect(find.text('Target FPS: 30'), findsOneWidget);
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.batterySaver,
      );

      // Select Ultra Pro
      await tester.tap(find.byKey(const Key('btn_ultra')));
      await tester.pumpAndSettle();

      expect(find.text('Active Preset: ultra'), findsOneWidget);
      expect(find.text('Target FPS: 120'), findsOneWidget);
      expect(
        GraphicsQualityService.instance.currentPreset,
        GraphicsQualityPreset.ultra,
      );
    });

    testWidgets('OfflineModeBannerWidget reflects real-time offline status', (
      tester,
    ) async {
      await tester.pumpWidget(const OfflineModeBannerWidget());

      expect(find.text('OFFLINE_ACTIVE'), findsOneWidget);
      expect(find.byKey(const Key('offline_title_text')), findsOneWidget);

      // Toggle to Online Mode
      await tester.tap(find.byKey(const Key('offline_toggle_switch')));
      await tester.pumpAndSettle();

      expect(find.text('ONLINE_ACTIVE'), findsOneWidget);
      expect(OfflineModeService.instance.isOnline, isTrue);

      // Toggle back to Offline Mode
      await tester.tap(find.byKey(const Key('offline_toggle_switch')));
      await tester.pumpAndSettle();

      expect(find.text('OFFLINE_ACTIVE'), findsOneWidget);
      expect(OfflineModeService.instance.isOffline, isTrue);
    });

    testWidgets(
      'SecureProfileTestWidget stores and displays encrypted records',
      (tester) async {
        await tester.pumpWidget(const SecureProfileTestWidget());

        expect(find.text('Athlete: Guest Athlete'), findsOneWidget);
        expect(find.text('PB: 10.20s'), findsOneWidget);

        // Tap save new record
        await tester.tap(find.byKey(const Key('save_pb_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Athlete: Pavel Novosad'), findsOneWidget);
        expect(find.text('PB: 9.85s'), findsOneWidget);
        expect(
          SecureStorageService.instance.getString('athlete_name'),
          'Pavel Novosad',
        );
        expect(
          SecureStorageService.instance.getString('personal_best_100m'),
          '9.85s',
        );
      },
    );
  });
}
