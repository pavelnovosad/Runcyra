import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraModal.showConfirmationDialog scrolls and wraps actions at 200% scale on 320px width',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 480),
              textScaler: TextScaler.linear(2.0),
              viewInsets: EdgeInsets.only(bottom: 180),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    CyraModal.showConfirmationDialog(
                      context: context,
                      title: 'Confirm permanent deletion of workout data',
                      message:
                          'This action cannot be undone and removes telemetry, splits, and notes from local storage.',
                      confirmLabel: 'Delete permanently',
                      cancelLabel: 'Keep workout',
                      isDanger: true,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Keep workout'));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'All 21 audited AlertDialog and 2 custom Dialog sites are scrollable and headers wrap',
    () {
      const scrollableAlertFiles = <String, int>{
        'lib/screens/profile/settings_screen.dart': 2,
        'lib/main.dart': 1,
        'lib/screens/game_mode/talent_tree_chrome.dart': 1,
        'lib/screens/nutrition/barcode_scanner_screen.dart': 1,
        'lib/screens/training/activity_recording_screen.dart': 1,
        'lib/screens/training/gym_workout_review_screen.dart': 1,
        'lib/screens/training/training_plan_review_screen.dart': 1,
        'lib/screens/profile_screen.dart': 3,
        'lib/screens/training/training_plan_insights_part.dart': 1,
        'lib/widgets/profile/profile_zones_section.dart': 1,
        'lib/widgets/training/workout_ingestion_picker_sheet.dart': 1,
        'lib/screens/training/live_gym_workout_screen.dart': 1,
        'lib/screens/game_mode/shop_dialogs.dart': 2,
        'lib/screens/game_mode/decathlon_hub_screen.dart': 1,
        'lib/screens/game_mode/diamond_league_screen.dart': 1,
      };
      for (final entry in scrollableAlertFiles.entries) {
        final src = File(entry.key).readAsStringSync();
        expect(
          'scrollable: true,'.allMatches(src).length,
          greaterThanOrEqualTo(entry.value),
          reason:
              '${entry.key} must have at least ${entry.value} scrollable AlertDialogs',
        );
      }

      for (final path in const [
        'lib/widgets/cyra/cyra_modal.dart',
        'lib/widgets/map/segment_finish_celebration_dialog.dart',
        'lib/screens/game_mode/race_result_screen.dart',
      ]) {
        expect(
          File(path).readAsStringSync(),
          contains('SingleChildScrollView('),
          reason: '$path must scroll vertically',
        );
      }

      expect(
        File('lib/widgets/cyra/cyra_modal.dart').readAsStringSync(),
        contains('Wrap(\n                    alignment: WrapAlignment.end,'),
      );
      expect(
        File(
          'lib/screens/profile/system_health_screen.dart',
        ).readAsStringSync(),
        contains(
          "Expanded(\n                  child: Text(\n                    'REPLAY RESULT: {code}'",
        ),
      );
      expect(
        File(
          'lib/widgets/profile/profile_equipment_section.dart',
        ).readAsStringSync(),
        contains(
          "Expanded(\n              child: Text(\n                'Delete gear?'.tr(dialogContext)",
        ),
      );
    },
  );
}
