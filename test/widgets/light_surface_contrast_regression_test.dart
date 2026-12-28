import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 735 light-surface contrast regression (bbc3983b)', () {
    test(
      'AppTheme accessibleCyan and accessibleAmber pass WCAG 2.2 AA on light & tinted surfaces',
      () {
        final white = AppTheme.shellSurface;
        final bg = AppTheme.shellBackground;
        final cyanTint12 = Color.alphaBlend(
          AppTheme.cyanAccent.withValues(alpha: 0.12),
          white,
        );
        final cyanTint15 = Color.alphaBlend(
          AppTheme.cyanAccent.withValues(alpha: 0.15),
          white,
        );
        final amberTint15 = Color.alphaBlend(
          const Color(0xFFFF9F0A).withValues(alpha: 0.15),
          white,
        );

        expect(
          AppTheme.contrastRatio(AppTheme.accessibleCyan, white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleCyan, bg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleCyan, cyanTint12),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleCyan, cyanTint15),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleAmber, white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleAmber, bg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleAmber, amberTint15),
          greaterThanOrEqualTo(4.5),
        );
        // ProPaywallSheet light-surface tier accents & white foreground
        const proAccent = Color(0xFFC93B1A);
        expect(
          AppTheme.contrastRatio(proAccent, bg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(Colors.white, proAccent),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, bg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, bg),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test(
      'SpotlightCommandBar, ProPaywallSheet, and 9 light-surface files contain no regressed white/low-contrast foregrounds',
      () {
        final spotlight = File(
          'lib/widgets/spotlight_command_bar.dart',
        ).readAsStringSync();
        expect(spotlight, isNot(contains('color: Colors.white,')));
        expect(spotlight, isNot(contains('color: Colors.white70')));
        expect(spotlight, isNot(contains('color: Colors.white54')));
        expect(spotlight, isNot(contains('color: Colors.white38')));
        expect(spotlight, isNot(contains('AppTheme.cyanAccent')));

        final paywall = File(
          'lib/widgets/premium/pro_paywall_sheet.dart',
        ).readAsStringSync();
        expect(paywall, isNot(contains('color: Colors.white60')));
        expect(paywall, isNot(contains('color: Colors.white54')));
        expect(paywall, isNot(contains('color: Colors.white38')));
        expect(paywall, isNot(contains('color: Colors.white24')));
        expect(paywall, isNot(contains('_darkBgColor.withValues(')));

        final trainingReview = File(
          'lib/screens/training/training_plan_review_screen.dart',
        ).readAsStringSync();
        expect(trainingReview, isNot(contains('AppTheme.cyanAccent')));

        final gymReview = File(
          'lib/screens/training/gym_workout_review_screen.dart',
        ).readAsStringSync();
        expect(
          gymReview,
          isNot(
            contains('TextStyle(color: AppTheme.cyanAccent, fontSize: 11)'),
          ),
        );
        expect(gymReview, contains('AppTheme.accessibleCyan'));

        final leaderboardCard = File(
          'lib/widgets/leaderboard/athletics_leaderboard_card.dart',
        ).readAsStringSync();
        expect(
          leaderboardCard,
          isNot(contains('AppType.metricSmall(color: AppTheme.cyanAccent)')),
        );
        expect(leaderboardCard, contains('AppTheme.accessibleCyan'));

        final eventHub = File(
          'lib/screens/event_hub_screen.dart',
        ).readAsStringSync();
        expect(eventHub, contains('AppTheme.accessibleCyan'));

        final careerHub = File(
          'lib/screens/game_mode/career_hub_screen.dart',
        ).readAsStringSync();
        expect(careerHub, contains('AppTheme.accessibleCyan'));

        final raceFueling = File(
          'lib/screens/nutrition/race_fueling_strategy_screen.dart',
        ).readAsStringSync();
        expect(raceFueling, isNot(contains('color: Color(0xFFFF9F0A),')));
        expect(raceFueling, isNot(contains('color: Color(0xFF38BDF8),')));
        expect(raceFueling, contains('AppTheme.accessibleAmber'));
        expect(raceFueling, contains('AppTheme.accessibleBlue'));

        final recipeHub = File(
          'lib/screens/nutrition/recipe_hub_screen.dart',
        ).readAsStringSync();
        expect(
          recipeHub,
          isNot(contains('style: const TextStyle(color: Color(0xFFFF9F0A))')),
        );
        expect(recipeHub, contains('AppTheme.accessibleAmber'));
        final nutritionTips = File(
          'lib/screens/nutrition/nutrition_tips_screen.dart',
        ).readAsStringSync();
        expect(nutritionTips, isNot(contains('color: Color(0xFF38BDF8)')));
        expect(nutritionTips, contains('AppTheme.accessibleBlue'));

        final activityRecording = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          activityRecording,
          isNot(
            contains(
              'style: const TextStyle(\n                    color: Color(0xFF38BDF8),',
            ),
          ),
        );
        expect(activityRecording, contains('AppTheme.accessibleBlue'));
      },
    );

    test(
      'Batch 750 fixes all 15 follow-up light-surface contrast sites (bbc3983b)',
      () {
        final white = AppTheme.shellSurface;
        final amberTint16 = Color.alphaBlend(
          const Color(0xFFFF9F0A).withValues(alpha: 0.16),
          white,
        );
        final cyanTint12 = Color.alphaBlend(
          AppTheme.cyanAccent.withValues(alpha: 0.12),
          white,
        );

        expect(
          AppTheme.contrastRatio(Colors.white, AppTheme.accessibleCyan),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleGreen, white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleAmber, amberTint16),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleCyan, cyanTint12),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(Colors.white, AppTheme.accessibleBlue),
          greaterThanOrEqualTo(4.5),
        );

        final trainingReview = File(
          'lib/screens/training/training_plan_review_screen.dart',
        ).readAsStringSync();
        expect(
          trainingReview,
          isNot(
            contains(
              RegExp(
                r'backgroundColor:\s*AppTheme\.accessibleCyan,\s*foregroundColor:\s*Colors\.black',
              ),
            ),
          ),
        );
        expect(
          trainingReview,
          isNot(contains('color: isSelected ? Colors.black')),
        );
        expect(
          trainingReview,
          isNot(
            contains(
              "semanticsLabel: 'Loading'.tr(),\n                            color: Colors.black,",
            ),
          ),
        );

        final gymReview = File(
          'lib/screens/training/gym_workout_review_screen.dart',
        ).readAsStringSync();
        expect(
          gymReview,
          isNot(contains('foregroundColor: AppTheme.cyanAccent')),
        );
        expect(gymReview, isNot(contains('color: AppTheme.orangeAccent')));
        expect(gymReview, isNot(contains('color: AppTheme.greenAccent')));
        expect(
          gymReview,
          isNot(contains('BorderSide(color: AppTheme.cyanAccent)')),
        );
        expect(gymReview, contains('AppTheme.accessibleAmber'));
        expect(gymReview, contains('AppTheme.accessibleGreen'));

        final recipeHub = File(
          'lib/screens/nutrition/recipe_hub_screen.dart',
        ).readAsStringSync();
        expect(
          recipeHub,
          isNot(contains('checkmarkColor: const Color(0xFFFF9F0A)')),
        );
        expect(recipeHub, contains('checkmarkColor: AppTheme.accessibleAmber'));

        final ingestion = File(
          'lib/widgets/training/workout_ingestion_picker_sheet.dart',
        ).readAsStringSync();
        expect(
          ingestion,
          contains(
            'Icons.document_scanner_rounded,\n                    color: AppTheme.accessibleCyan,',
          ),
        );
      },
    );
  });
}
