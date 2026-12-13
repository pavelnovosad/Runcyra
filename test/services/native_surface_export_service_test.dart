import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/native_surface_export_service.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/widget_studio_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late NativeSurfaceExportService service;
  late UserProfile testProfile;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    service = NativeSurfaceExportService();
    testProfile = UserProfile(name: 'Filip Běžecký', createdAt: DateTime.now());
  });

  group('NativeSurfaceExportService Tests', () {
    test(
      'Initial readStatus returns safe ready state without throwing',
      () async {
        final status = await service.readStatus();
        expect(status.isAvailable, isTrue);
        expect(status.exportedSurfaceCount, 0);
        expect(status.storageMode, 'ReadyToExport');
      },
    );

    test('export stores surfaces payload and updates export status', () async {
      final presets = [
        WidgetSurfacePreset(
          id: 'preset_lock_1',
          title: 'Recovery edge',
          family: SurfaceFamily.lockMini,
          primaryMetric: '88% Ready',
          secondaryMetric: 'Strain 12.4',
          summary: 'Morning recovery signal',
          priorityLabel: 'Wake first',
          accent: const Color(0xFF30D158),
        ),
        WidgetSurfacePreset(
          id: 'preset_home_1',
          title: 'Cockpit stack',
          family: SurfaceFamily.homeStack,
          primaryMetric: '5:12 /km',
          secondaryMetric: '42.2 km Goal',
          summary: 'Pacing and fuel balance',
          priorityLabel: 'Daily cockpit',
          accent: const Color(0xFFFF5E3A),
        ),
      ];

      final result = await service.export(
        profile: testProfile,
        presets: presets,
      );

      expect(result.isAvailable, isTrue);
      expect(result.exportedSurfaceCount, 2);
      expect(result.storageMode, 'AppGroup_SharedBridge');

      // Druhé čtení statusu načte uložený stav z AppGroup úložiště
      final updatedStatus = await service.readStatus();
      expect(updatedStatus.exportedSurfaceCount, 2);
      expect(updatedStatus.lastExportedAt, isNotNull);
    });
  });
}
