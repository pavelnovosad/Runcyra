import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Batch 613 promotes 30 screens to declare headingLevel: 1', () {
    const promotedScreens = <String>[
      'lib/screens/profile/adaptive_alert_command_screen.dart',
      'lib/screens/profile/adaptive_alert_routing_command_screen.dart',
      'lib/screens/profile/adaptive_setup_command_screen.dart',
      'lib/screens/profile/challenge_control_center_screen.dart',
      'lib/screens/profile/client_plan_export_screen.dart',
      'lib/screens/profile/coach_weekly_orchestration_screen.dart',
      'lib/screens/profile/community_command_center_screen.dart',
      'lib/screens/profile/cycle_command_center_screen.dart',
      'lib/screens/profile/day_planner_command_screen.dart',
      'lib/screens/profile/device_signal_command_screen.dart',
      'lib/screens/profile/forecast_command_center_screen.dart',
      'lib/screens/profile/habits_command_screen.dart',
      'lib/screens/profile/health_records_vault_screen.dart',
      'lib/screens/profile/performance_lab_screen.dart',
      'lib/screens/profile/plan_acknowledgment_command_screen.dart',
      'lib/screens/profile/protocol_command_center_screen.dart',
      'lib/screens/profile/recovery_center_screen.dart',
      'lib/screens/profile/resource_vault_command_screen.dart',
      'lib/screens/profile/review_inbox_command_screen.dart',
      'lib/screens/profile/scenario_command_center_screen.dart',
      'lib/screens/profile/sleep_command_center_screen.dart',
      'lib/screens/profile/weekly_autopilot_command_screen.dart',
      'lib/screens/profile/weekly_operating_system_screen.dart',
      'lib/screens/command_deck_screen.dart',
      'lib/screens/game_mode/decathlon_hub_screen.dart',
      'lib/screens/game_mode/diamond_league_screen.dart',
      'lib/screens/nutrition/nutrition_tips_screen.dart',
      'lib/screens/nutrition/barcode_scanner_screen.dart',
      'lib/screens/profile/data_privacy_screen.dart',
      'lib/screens/training/workout_comparison_screen.dart',
    ];

    final missing = <String>[];
    for (final path in promotedScreens) {
      final text = File(path).readAsStringSync();
      if (!text.contains('headingLevel: 1')) {
        missing.add(path);
      }
    }

    expect(
      missing,
      isEmpty,
      reason: 'Screens missing headingLevel: 1:\n${missing.join('\n')}',
    );
  });
}
