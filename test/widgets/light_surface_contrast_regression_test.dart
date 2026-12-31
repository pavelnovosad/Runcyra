import 'dart:io';

import 'package:athletics_app/models/nutrition/race_fueling_strategy.dart';
import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/calendar/activity_calendar.dart';
import 'package:athletics_app/widgets/common/light_surface_accents.dart';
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
        expect(careerHub, contains('tone: CyraCardTone.dark'));
        expect(careerHub, contains('color: _cyan'));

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

  group('Batch 775 shared light-surface contrast primitives (bbc3983b)', () {
    test(
      'resolveLightForeground memoizes and snaps near-white to shellText',
      () {
        final watchFg = AppTheme.resolveLightForeground(
          Colors.white,
          AppTheme.shellSurfaceAlt,
          tintAlpha: 0.12,
          minRatio: 3.0,
        );
        expect(watchFg, AppTheme.shellText);
        expect(
          AppTheme.contrastRatio(watchFg, AppTheme.shellSurfaceAlt),
          greaterThanOrEqualTo(10.0),
        );

        final first = AppTheme.resolveLightForeground(
          AppTheme.orangeAccent,
          AppTheme.shellSurface,
          minRatio: 4.5,
        );
        final second = AppTheme.resolveLightForeground(
          AppTheme.orangeAccent,
          AppTheme.shellSurface,
          minRatio: 4.5,
        );
        expect(identical(first, second), isTrue);
      },
    );

    test(
      'lightFocusedBorder meets SC 1.4.11 on white and grouped surfaces',
      () {
        final border = AppTheme.lightFocusedBorder(borderRadius: 12);
        expect(border.borderSide.color, AppTheme.focusRingColor);
        expect(
          AppTheme.contrastRatio(
            border.borderSide.color,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            border.borderSide.color,
            AppTheme.shellBackground,
          ),
          greaterThanOrEqualTo(3.0),
        );
      },
    );

    test('all 27 site pairings meet SC 1.4.3 (>=4.5) or SC 1.4.11 (>=3.0)', () {
      final white = AppTheme.shellSurface;
      final bg = AppTheme.shellBackground;
      final alt = AppTheme.shellSurfaceAlt;

      // Text pairings (SC 1.4.3 >= 4.5:1)
      final textPairings = <(String, Color, Color, double?)>[
        ('metric blue', AppTheme.blueAccent, white, null),
        ('metric orange', AppTheme.orangeAccent, white, null),
        ('metric green', AppTheme.greenAccent, white, null),
        ('pill rest', AppTheme.greenAccent, white, 0.12),
        ('pill strength', AppTheme.orangeAccent, white, 0.12),
        ('pill race', AppTheme.accessibleAmber, white, 0.12),
        ('pill cross', Colors.purpleAccent, white, 0.12),
        ('pill interval', AppTheme.magentaAccent, white, 0.12),
        ('recipe time label', AppTheme.shellMuted, bg, null),
        ('recipe active pill text', const Color(0xFFFF9F0A), bg, 0.16),
        ('food kcal pill', AppTheme.accessibleAmber, white, 0.12),
        ('food macro P', const Color(0xFFFF6B6B), white, 0.10),
        ('food macro S', const Color(0xFF38BDF8), white, 0.10),
        ('food macro T', AppTheme.accessibleAmber, white, 0.10),
      ];
      for (final (name, accent, surface, alpha) in textPairings) {
        final fg = AppTheme.resolveLightForeground(
          accent,
          surface,
          tintAlpha: alpha,
          minRatio: 4.5,
        );
        final effectiveBg = alpha == null
            ? surface
            : Color.alphaBlend(accent.withValues(alpha: alpha), surface);
        expect(
          AppTheme.contrastRatio(fg, effectiveBg),
          greaterThanOrEqualTo(4.5),
          reason: '$name failed 4.5:1',
        );
      }

      // Non-text pairings (SC 1.4.11 >= 3.0:1)
      final nonTextPairings = <(String, Color, Color, double?)>[
        ('watch apple', Colors.white, alt, 0.12),
        ('watch coros', AppTheme.orangeAccent, alt, 0.12),
        ('reps stepper', AppTheme.accessibleAmber, bg, null),
        ('recipe active border', const Color(0xFFFF9F0A), bg, null),
        ('recipe course icon', const Color(0xFFFF9F0A), white, null),
        ('ingestion focusedBorder', AppTheme.focusRingColor, bg, null),
        ('ingestion tips bulb', AppTheme.cyanAccent, white, 0.08),
        ('ingestion spinner', AppTheme.cyanAccent, white, null),
        ('ingestion mode icon', AppTheme.cyanAccent, alt, null),
        ('ingestion camera', AppTheme.cyanAccent, alt, 0.12),
        ('ingestion manual text', AppTheme.greenAccent, alt, 0.12),
        ('session focusedBorder', AppTheme.focusRingColor, white, null),
      ];
      for (final (name, accent, surface, alpha) in nonTextPairings) {
        final fg = AppTheme.resolveLightForeground(
          accent,
          surface,
          tintAlpha: alpha,
          minRatio: 3.0,
        );
        final effectiveBg = alpha == null
            ? surface
            : Color.alphaBlend(accent.withValues(alpha: alpha), surface);
        expect(
          AppTheme.contrastRatio(fg, effectiveBg),
          greaterThanOrEqualTo(3.0),
          reason: '$name failed 3.0:1',
        );
      }
    });

    testWidgets(
      'LightSurfaceAccentPill and LightSurfaceTintedIconBox enforce contrast',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  LightSurfaceAccentPill(
                    label: 'Intervaly',
                    accent: AppTheme.greenAccent,
                    icon: Icons.bolt_rounded,
                  ),
                  LightSurfaceTintedIconBox(
                    icon: Icons.apple_rounded,
                    accent: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        );

        final text = tester.widget<Text>(find.text('Intervaly'));
        final pillBg = Color.alphaBlend(
          AppTheme.greenAccent.withValues(alpha: 0.12),
          AppTheme.shellSurface,
        );
        expect(
          AppTheme.contrastRatio(text.style!.color!, pillBg),
          greaterThanOrEqualTo(4.5),
        );

        final watchIcon = tester.widget<Icon>(find.byIcon(Icons.apple_rounded));
        expect(watchIcon.color, AppTheme.shellText);
        expect(
          AppTheme.contrastRatio(watchIcon.color!, AppTheme.shellSurfaceAlt),
          greaterThanOrEqualTo(10.0),
        );
      },
    );

    test('all 6 target files delegate to contrast-enforcing helpers', () {
      final trainingReview = File(
        'lib/screens/training/training_plan_review_screen.dart',
      ).readAsStringSync();
      expect(trainingReview, contains('AppTheme.resolveLightForeground'));
      expect(trainingReview, contains('LightSurfaceAccentPill('));
      expect(trainingReview, contains('LightSurfaceTintedIconBox('));

      final gymReview = File(
        'lib/screens/training/gym_workout_review_screen.dart',
      ).readAsStringSync();
      expect(gymReview, contains('AppTheme.accessibleAmber'));

      final recipeHub = File(
        'lib/screens/nutrition/recipe_hub_screen.dart',
      ).readAsStringSync();
      expect(recipeHub, contains('color: AppTheme.shellMuted'));
      expect(recipeHub, contains('AppTheme.resolveLightForeground'));

      final ingestion = File(
        'lib/widgets/training/workout_ingestion_picker_sheet.dart',
      ).readAsStringSync();
      expect(ingestion, contains('AppTheme.lightFocusedBorder'));
      expect(ingestion, contains('AppTheme.resolveLightForeground'));
      expect(ingestion, contains('LightSurfaceTintedIconBox('));

      final addFood = File(
        'lib/screens/nutrition/add_food_screen.dart',
      ).readAsStringSync();
      expect(addFood, contains('LightSurfaceAccentPill('));
      expect(addFood, isNot(contains('color: AppTheme.goldAccent')));

      final addEditSession = File(
        'lib/screens/training/add_edit_training_session_screen.dart',
      ).readAsStringSync();
      expect(addEditSession, contains('AppTheme.lightFocusedBorder'));
    });
  });

  group('Batch 806 remaining 21 light-surface contrast sites (bbc3983b)', () {
    test(
      'all 21 remediated pairings meet SC 1.4.3 (>=4.5) or SC 1.4.11 (>=3.0)',
      () {
        final white = AppTheme.shellSurface;
        final bg = AppTheme.shellBackground;

        final textPairings = <(String, Color, Color, double?)>[
          ('AddFood NLP hint', AppTheme.shellMuted, white, null),
          ('AddFood Recognize CTA', AppTheme.accessibleGreen, white, null),
          ('AddEdit Activity Type heading', AppTheme.shellMuted, white, null),
          (
            'AddEdit selected activity label',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              white,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            white,
            0.14,
          ),
          ('AddEdit Equipment heading', AppTheme.shellMuted, white, null),
          ('AddEdit No equipment label', AppTheme.shellMuted, white, null),
          (
            'CustomFood live kcal pill',
            AppTheme.resolveLightForeground(
              AppTheme.goldAccent,
              white,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            white,
            0.12,
          ),
          ('Nutrition race eyebrow', AppTheme.accessibleAmber, white, null),
          (
            'Nutrition SGLT1+GLUT5 pill',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF9500),
              white,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            white,
            0.14,
          ),
          ('TrainingLog time label', AppTheme.shellMuted, white, null),
          ('TrainingLog date label', AppTheme.shellMuted, white, null),
          (
            'TrainingLog PB pill',
            AppTheme.resolveLightForeground(
              const Color(0xFFFFD60A),
              white,
              tintAlpha: 0.16,
              minRatio: 4.5,
            ),
            white,
            0.16,
          ),
          (
            'TrainingLog Zone pill Z3',
            AppTheme.resolveLightForeground(
              const Color(0xFFFFD60A),
              white,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            white,
            0.14,
          ),
          (
            'Today Active pill',
            AppTheme.resolveLightForeground(
              const Color(0xFF34C759),
              bg,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            bg,
            0.14,
          ),
          (
            'Today Start free run CTA',
            Colors.white,
            AppTheme.accessibleGreen,
            null,
          ),
        ];
        for (final (name, fg, surface, alpha) in textPairings) {
          final effectiveBg = alpha == null
              ? surface
              : Color.alphaBlend(
                  (name == 'CustomFood live kcal pill'
                          ? AppTheme.goldAccent
                          : name == 'Nutrition SGLT1+GLUT5 pill'
                          ? const Color(0xFFFF9500)
                          : name == 'AddEdit selected activity label'
                          ? const Color(0xFFFF5E3A)
                          : name == 'Today Active pill'
                          ? const Color(0xFF34C759)
                          : const Color(0xFFFFD60A))
                      .withValues(alpha: alpha),
                  surface,
                );
          expect(
            AppTheme.contrastRatio(fg, effectiveBg),
            greaterThanOrEqualTo(4.5),
            reason: '$name failed 4.5:1',
          );
        }

        final nonTextPairings = <(String, Color, Color)>[
          ('AddFood bookmark icon', AppTheme.accessibleAmber, white),
          ('AddFood camera icon', AppTheme.accessibleCyan, white),
          ('AddFood mic icon', AppTheme.accessibleGreen, white),
          ('RecipeHub card bookmark', AppTheme.accessibleAmber, white),
          ('RecipeHub detail bookmark', AppTheme.accessibleAmber, bg),
          (
            'AddEdit selected activity icon',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFFFF5E3A).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'TrainingLog Z3 icon box',
            AppTheme.resolveLightForeground(
              const Color(0xFFFFD60A),
              white,
              tintAlpha: 0.15,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFFFFD60A).withValues(alpha: 0.15),
              white,
            ),
          ),
        ];
        for (final (name, fg, bgSurface) in nonTextPairings) {
          expect(
            AppTheme.contrastRatio(fg, bgSurface),
            greaterThanOrEqualTo(3.0),
            reason: '$name failed 3.0:1',
          );
        }
      },
    );

    test(
      'all 7 Batch 806 screens use accessible tokens or contrast primitives',
      () {
        final addFood = File(
          'lib/screens/nutrition/add_food_screen.dart',
        ).readAsStringSync();
        expect(addFood, contains('AppTheme.accessibleAmber'));
        expect(addFood, contains('color: AppTheme.accessibleCyan'));
        expect(addFood, contains('AppTheme.accessibleGreen'));
        expect(addFood, isNot(contains('color: Color(0xFF38BDF8)')));
        expect(addFood, isNot(contains('color: Color(0xFF34D399)')));

        final recipeHub = File(
          'lib/screens/nutrition/recipe_hub_screen.dart',
        ).readAsStringSync();
        expect(recipeHub, isNot(contains('color: Color(0xFFF59E0B)')));
        expect(
          'color: AppTheme.accessibleAmber'.allMatches(recipeHub).length,
          greaterThanOrEqualTo(2),
        );

        final customFood = File(
          'lib/screens/nutrition/custom_food_screen.dart',
        ).readAsStringSync();
        expect(customFood, contains('LightSurfaceAccentPill('));
        expect(customFood, isNot(contains('color: AppTheme.goldAccent')));

        final nutrition = File(
          'lib/screens/nutrition/nutrition_screen.dart',
        ).readAsStringSync();
        expect(nutrition, contains('color: AppTheme.accessibleAmber'));
        expect(nutrition, contains("label: 'SGLT1+GLUT5'"));
        expect(nutrition, contains('LightSurfaceAccentPill('));

        final addEdit = File(
          'lib/screens/training/add_edit_training_session_screen.dart',
        ).readAsStringSync();
        expect(addEdit, contains('AppTheme.resolveLightForeground('));
        expect(addEdit, contains('color: AppTheme.shellMuted'));

        final trainingLog = File(
          'lib/screens/training/training_log_screen.dart',
        ).readAsStringSync();
        expect(trainingLog, contains('LightSurfaceTintedIconBox('));
        expect(trainingLog, contains("label: 'PB'"));
        expect(trainingLog, isNot(contains('color: Color(0xFFFFD60A)')));

        final today = File(
          'lib/screens/today/apple_today_screen.dart',
        ).readAsStringSync();
        expect(today, contains("label: 'Active'.tr(ctx)"));
        expect(today, contains('color: AppTheme.accessibleGreen'));
        expect(today, isNot(contains('color: const Color(0xFF34C759)')));
      },
    );
  });

  group('Batch 816b remaining 17 light-surface sites (bbc3983b)', () {
    test('all 17 remediated pairings meet WCAG 2.2 AA', () {
      const white = AppTheme.shellSurface;
      const bg = AppTheme.shellBackground;
      final orangeTint14 = Color.alphaBlend(
        AppTheme.trackOrange.withValues(alpha: 0.14),
        white,
      );
      final orangeTint12 = Color.alphaBlend(
        AppTheme.trackOrange.withValues(alpha: 0.12),
        white,
      );
      final greenTint12 = Color.alphaBlend(
        const Color(0xFF30D158).withValues(alpha: 0.12),
        white,
      );
      final greenTint14 = Color.alphaBlend(
        const Color(0xFF30D158).withValues(alpha: 0.14),
        white,
      );

      final textPairings = <(String, Color, Color)>[
        (
          'Today GPS ready pill text',
          AppTheme.resolveLightForeground(
            const Color(0xFF30D158),
            white,
            tintAlpha: 0.12,
            minRatio: 4.5,
          ),
          greenTint12,
        ),
        (
          'Today workout type pill text',
          AppTheme.resolveLightForeground(
            AppTheme.trackOrange,
            white,
            tintAlpha: 0.14,
            minRatio: 4.5,
          ),
          orangeTint14,
        ),
        ('Today on schedule label', AppTheme.shellMuted, white),
        (
          'Today Start workout CTA',
          AppTheme.onSurfaceForBackground(AppTheme.trackOrange),
          AppTheme.trackOrange,
        ),
        (
          'Today RECOVERY SHIELD pill text',
          AppTheme.resolveLightForeground(
            const Color(0xFF30D158),
            white,
            tintAlpha: 0.14,
            minRatio: 4.5,
          ),
          greenTint14,
        ),
        ('Nutrition SPORTS FUEL eyebrow', AppTheme.accessibleGreen, white),
        ('Nutrition Apply targets button', AppTheme.accessibleGreen, white),
        ('TrainingLog bento subValue', AppTheme.shellMuted, bg),
        ('AddEdit equipment distance', AppTheme.shellMuted, white),
        ('AddEdit picker Default badge', AppTheme.shellMuted, white),
        ('AddEdit picker subtitle', AppTheme.shellMuted, bg),
      ];
      for (final (name, fg, bgSurface) in textPairings) {
        expect(
          AppTheme.contrastRatio(fg, bgSurface),
          greaterThanOrEqualTo(4.5),
          reason: '$name failed 4.5:1',
        );
      }

      final nonTextPairings = <(String, Color, Color)>[
        (
          'Today pre-run bolt icon',
          AppTheme.resolveLightForeground(
            AppTheme.trackOrange,
            white,
            tintAlpha: 0.14,
            minRatio: 3.0,
          ),
          orangeTint14,
        ),
        ('Nutrition SPORTS FUEL bolt', AppTheme.accessibleGreen, white),
        ('TrainingLog streak fire', AppTheme.accessibleAmber, white),
        (
          'AddEdit equipment card selected icon',
          AppTheme.resolveLightForeground(
            AppTheme.trackOrange,
            bg,
            minRatio: 3.0,
          ),
          bg,
        ),
        ('AddEdit equipment card unselected icon', AppTheme.shellMuted, bg),
        (
          'AddEdit picker selected icon & check',
          AppTheme.resolveLightForeground(
            AppTheme.trackOrange,
            white,
            tintAlpha: 0.12,
            minRatio: 3.0,
          ),
          orangeTint12,
        ),
      ];
      for (final (name, fg, bgSurface) in nonTextPairings) {
        expect(
          AppTheme.contrastRatio(fg, bgSurface),
          greaterThanOrEqualTo(3.0),
          reason: '$name failed 3.0:1',
        );
      }
    });

    test('source files drop the 17 remediated low-contrast literals', () {
      final today = File(
        'lib/screens/today/apple_today_screen.dart',
      ).readAsStringSync();
      expect(today, contains('LightSurfaceTintedIconBox('));
      expect(today, contains("label: 'GPS ready'.tr(ctx)"));
      expect(today, contains("label: 'RECOVERY SHIELD'.tr(context)"));
      expect(today, contains('AppTheme.onSurfaceForBackground('));
      expect(
        today,
        contains(
          'AppTheme.resolveLightForeground(\n'
          '                    AppTheme.trackOrange,\n'
          '                    AppTheme.shellSurface,\n'
          '                    tintAlpha: 0.14,\n'
          '                    minRatio: 4.5,',
        ),
      );
      expect(
        today,
        contains(
          "'On today\\'s schedule'.tr(context),\n"
          '                style: const TextStyle(\n'
          '                  color: AppTheme.shellMuted,',
        ),
      );

      final nutrition = File(
        'lib/screens/nutrition/nutrition_screen.dart',
      ).readAsStringSync();
      expect(nutrition, isNot(contains('color: Color(0xFF34D399)')));
      expect(
        nutrition,
        isNot(contains('foregroundColor: const Color(0xFF34C759)')),
      );

      final trainingLog = File(
        'lib/screens/training/training_log_screen.dart',
      ).readAsStringSync();
      expect(trainingLog, contains('color: AppTheme.accessibleAmber'));
      expect(trainingLog, isNot(contains('color: Color(0xFFFF9F0A)')));

      final addEdit = File(
        'lib/screens/training/add_edit_training_session_screen.dart',
      ).readAsStringSync();
      expect(
        addEdit,
        contains(
          'AppTheme.resolveLightForeground(\n'
          '                            AppTheme.trackOrange,\n'
          '                            AppTheme.shellBackground,\n'
          '                            minRatio: 3.0,',
        ),
      );
      expect(
        addEdit,
        contains(
          'AppTheme.resolveLightForeground(\n'
          '                      AppTheme.trackOrange,\n'
          '                      AppTheme.shellSurface,\n'
          '                      tintAlpha: 0.12,\n'
          '                      minRatio: 3.0,',
        ),
      );
      expect(
        addEdit,
        isNot(
          contains(
            'color: const Color(0xFFFF5E3A),\n                        : const Color(0xFF8E8E93)',
          ),
        ),
      );
      expect(
        addEdit,
        isNot(
          contains(
            'Icons.check_circle_rounded,\n                color: Color(0xFFFF5E3A)',
          ),
        ),
      );
    });
  });

  group('Batch 821 calendar, food, route, and list contrast (dd46b848)', () {
    test('all remediated token pairings pass WCAG 2.2 AA', () {
      const white = AppTheme.shellSurface;
      const bg = AppTheme.shellBackground;
      const lodging = Color(0xFFF4F6F9);
      const tileBg = Color(0xFFF9FAFB);
      const runOrange = Color(0xFFFC4C02);

      final textPairings = <(String, Color, Color)>[
        ('Calendar inactive mode/metric tab', AppTheme.shellMuted, bg),
        (
          'Calendar Today pill on bg',
          AppTheme.resolveLightForeground(
            runOrange,
            bg,
            tintAlpha: 0.16,
            minRatio: 4.5,
          ),
          Color.alphaBlend(runOrange.withValues(alpha: 0.16), bg),
        ),
        (
          'Calendar weekly rollup distance',
          AppTheme.resolveLightForeground(runOrange, bg, minRatio: 4.5),
          bg,
        ),
        (
          'Calendar today badge text',
          AppTheme.onSurfaceForBackground(runOrange),
          runOrange,
        ),
        (
          'Calendar Today pill on white',
          AppTheme.resolveLightForeground(
            runOrange,
            white,
            tintAlpha: 0.16,
            minRatio: 4.5,
          ),
          Color.alphaBlend(runOrange.withValues(alpha: 0.16), white),
        ),
        (
          'Calendar month grid today day',
          AppTheme.resolveLightForeground(
            runOrange,
            white,
            tintAlpha: 0.10,
            minRatio: 4.5,
          ),
          Color.alphaBlend(runOrange.withValues(alpha: 0.10), white),
        ),
        ('Calendar rest day on white', AppTheme.shellMuted, white),
        ('Calendar empty guidance on bg', AppTheme.shellMuted, bg),
        (
          'FoodEntryTile P macro pill',
          AppTheme.resolveLightForeground(
            const Color(0xFFFF6B6B),
            bg,
            tintAlpha: 0.10,
            minRatio: 4.5,
          ),
          Color.alphaBlend(const Color(0xFFFF6B6B).withValues(alpha: 0.10), bg),
        ),
        (
          'FoodEntryTile S macro pill',
          AppTheme.resolveLightForeground(
            const Color(0xFF38BDF8),
            bg,
            tintAlpha: 0.10,
            minRatio: 4.5,
          ),
          Color.alphaBlend(const Color(0xFF38BDF8).withValues(alpha: 0.10), bg),
        ),
        (
          'FoodEntryTile T macro pill',
          AppTheme.resolveLightForeground(
            const Color(0xFFFBBF24),
            bg,
            tintAlpha: 0.10,
            minRatio: 4.5,
          ),
          Color.alphaBlend(const Color(0xFFFBBF24).withValues(alpha: 0.10), bg),
        ),
        ('Route planner hint/empty text', AppTheme.shellMuted, white),
        ('Elevation profile axis ticks', AppTheme.shellMuted, white),
        ('Equipment inactive lifespan pill', AppTheme.shellMuted, bg),
      ];
      for (final (name, fg, surface) in textPairings) {
        expect(
          AppTheme.contrastRatio(fg, surface),
          greaterThanOrEqualTo(4.5),
          reason: '$name failed 4.5:1',
        );
      }

      final nonTextPairings = <(String, Color, Color)>[
        ('Calendar card chevron', AppTheme.shellMuted, white),
        ('FoodEntryTile delete icon', AppTheme.shellMuted, bg),
        ('Route planner chevron & delete', AppTheme.shellMuted, white),
        ('Itinerary lodging chevron', AppTheme.shellMuted, lodging),
        ('Itinerary action tile chevrons', AppTheme.shellMuted, tileBg),
        ('CyraListRow chevrons', AppTheme.shellMuted, white),
      ];
      for (final (name, fg, surface) in nonTextPairings) {
        expect(
          AppTheme.contrastRatio(fg, surface),
          greaterThanOrEqualTo(3.0),
          reason: '$name failed 3.0:1',
        );
      }
    });

    test('all 8 Batch 821 files drop remediated low-contrast literals', () {
      final itinerary = File(
        'lib/screens/map/widgets/route_itinerary_sheet.dart',
      ).readAsStringSync();
      expect(itinerary, isNot(contains('color: Colors.black38')));

      final elevation = File(
        'lib/screens/map/widgets/route_elevation_profile_sheet.dart',
      ).readAsStringSync();
      expect(elevation, isNot(contains('color: Colors.grey.shade500')));

      final listRow = File(
        'lib/widgets/cyra/cyra_grouped_list.dart',
      ).readAsStringSync();
      expect(listRow, isNot(contains('color: Color(0xFFAEAEB2)')));

      final foodTile = File(
        'lib/widgets/nutrition/food_entry_tile.dart',
      ).readAsStringSync();
      expect(foodTile, contains('AppTheme.resolveLightForeground('));
      expect(foodTile, isNot(contains('color: Color(0xFF8E8E93)')));

      final calendar = File(
        'lib/widgets/calendar/activity_calendar.dart',
      ).readAsStringSync();
      expect(calendar, contains('AppTheme.resolveLightForeground('));
      expect(calendar, contains('AppTheme.onSurfaceForBackground('));

      final calScreen = File(
        'lib/screens/training/training_calendar_screen.dart',
      ).readAsStringSync();
      expect(calScreen, contains('AppTheme.resolveLightForeground('));
      expect(calScreen, isNot(contains(': const Color(0xFF8E8E93)')));

      final planner = File(
        'lib/screens/map/mapy_route_planner_screen.dart',
      ).readAsStringSync();
      expect(
        planner,
        isNot(
          contains(
            'Icons.arrow_forward_ios_rounded,\n        size: 14,\n        color: Colors.black38,',
          ),
        ),
      );
      expect(
        planner,
        isNot(
          contains(
            'Icons.delete_outline_rounded,\n                            color: Colors.black38,',
          ),
        ),
      );
      expect(planner, isNot(contains('color: Colors.grey.shade500')));

      final equip = File(
        'lib/widgets/profile/profile_equipment_section.dart',
      ).readAsStringSync();
      expect(equip, contains(': AppTheme.shellMuted,'));
    });
  });

  group('Batch 833 training detail, recording, and plan contrast (f4884cf7)', () {
    test(
      'all 49 remediated pairings meet SC 1.4.3 (>=4.5) or SC 1.4.11 (>=3.0)',
      () {
        const white = AppTheme.shellSurface;
        const bg = AppTheme.shellBackground;

        final textPairings = <(String, Color, Color)>[
          ('Detail compare subtitle', AppTheme.shellMuted, white),
          ('Detail overlay count', AppTheme.shellMuted, white),
          (
            'Detail splits selected ChoiceChip',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              bg,
              tintAlpha: 0.16,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFFFF5E3A).withValues(alpha: 0.16),
              bg,
            ),
          ),
          ('Detail header date', AppTheme.shellMuted, white),
          ('Detail COMPLETED DISTANCE', AppTheme.shellMuted, white),
          (
            'Detail Zone badge',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              white,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.14),
              white,
            ),
          ),
          ('Detail Total duration', AppTheme.shellMuted, white),
          (
            'Detail PTE badge',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              bg,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFFFF5E3A).withValues(alpha: 0.14),
              bg,
            ),
          ),
          ('Detail bento subValue', AppTheme.shellMuted, white),
          ('Detail ROUTE header', AppTheme.shellMuted, white),
          ('Detail pace legend', AppTheme.shellMuted, white),
          ('Detail elevation Gain', AppTheme.accessibleGreen, white),
          ('Detail elevation Distance', AppTheme.accessibleBlue, white),
          ('Detail elevation Grade', AppTheme.accessibleAmber, white),
          ('Detail metabolic insufficient body', AppTheme.shellMuted, white),
          (
            'Detail metabolic CTA text',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              white,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail VT1/VT2 pill text',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              bg,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.12),
              bg,
            ),
          ),
          ('Recording guided route distance', AppTheme.accessibleBlue, white),
          ('Recording rename route hint', AppTheme.shellMuted, bg),
          (
            'Recording PAUSED pill',
            AppTheme.ensureContrastOnTint(
              const Color(0xFFFF9F0A),
              const Color(0xFFFF9500),
              white,
              alpha: 0.15,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFFFF9500).withValues(alpha: 0.15),
              white,
            ),
          ),
          (
            'Recording RECORDING RUN pill',
            AppTheme.ensureContrastOnTint(
              const Color(0xFF30D158),
              const Color(0xFF34C759),
              white,
              alpha: 0.15,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFF34C759).withValues(alpha: 0.15),
              white,
            ),
          ),
          ('Recording READY pill', AppTheme.shellMuted, white),
          ('Recording DISTANCE label', AppTheme.shellMuted, white),
          ('Recording PACE/SPEED label', AppTheme.shellMuted, white),
          (
            'Recording ghost ahead text',
            AppTheme.resolveLightForeground(
              const Color(0xFF30D158),
              white,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFF30D158).withValues(alpha: 0.12),
              white,
            ),
          ),
          (
            'Recording ghost behind text',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF9F0A),
              white,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              const Color(0xFFFF9F0A).withValues(alpha: 0.12),
              white,
            ),
          ),
          ('Recording HEART RATE label', AppTheme.shellMuted, white),
          ('Recording TARGET PACE label', AppTheme.shellMuted, white),
          ('Recording QuickAddGear hint', AppTheme.shellMuted, white),
          ('Plan inactive segmented tab', AppTheme.shellMuted, bg),
          (
            'Plan unselected today weekday',
            AppTheme.resolveLightForeground(
              AppTheme.trackOrange,
              white,
              minRatio: 4.5,
            ),
            white,
          ),
          ('Plan unselected weekday', AppTheme.shellMuted, white),
          ('Plan rest day dash', AppTheme.shellMuted, white),
          (
            'Plan coach phase eyebrow',
            AppTheme.resolveLightForeground(
              AppTheme.trackOrange,
              white,
              minRatio: 4.5,
            ),
            white,
          ),
          ('Plan horizon separator', AppTheme.shellMuted, white),
          (
            'Plan life-mode active status',
            AppTheme.resolveLightForeground(
              AppTheme.trackOrange,
              white,
              minRatio: 4.5,
            ),
            white,
          ),
        ];
        expect(textPairings.length, 36);
        for (final (name, fg, surface) in textPairings) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name failed 4.5:1',
          );
        }

        final nonTextPairings = <(String, Color, Color)>[
          ('Detail compare chevron', AppTheme.shellMuted, white),
          (
            'Detail Performance Card icon',
            AppTheme.resolveLightForeground(
              const Color(0xFFF97316),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFFF97316).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail Route header icon',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              bg,
              tintAlpha: 0.15,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFFFF5E3A).withValues(alpha: 0.15),
              bg,
            ),
          ),
          (
            'Detail VO2MAX air icon',
            AppTheme.ensureContrastOnTint(
              const Color(0xFF2DD4BF),
              const Color(0xFF0F766E),
              white,
              alpha: 0.18,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF0F766E).withValues(alpha: 0.18),
              white,
            ),
          ),
          (
            'Detail Elevation Profile icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF34D399),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF34D399).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail Elevation fallback icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF34D399),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF34D399).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail Details icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF38BDF8),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF38BDF8).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail metabolic insufficient icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              white,
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.12),
              white,
            ),
          ),
          (
            'Detail metabolic CTA icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Detail VT1/VT2 pill icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF5AC8FA),
              bg,
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF5AC8FA).withValues(alpha: 0.12),
              bg,
            ),
          ),
          (
            'Detail Gear icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF38BDF8),
              white,
              tintAlpha: 0.14,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF38BDF8).withValues(alpha: 0.14),
              white,
            ),
          ),
          (
            'Recording ghost ahead icon',
            AppTheme.resolveLightForeground(
              const Color(0xFF30D158),
              white,
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFF30D158).withValues(alpha: 0.12),
              white,
            ),
          ),
          (
            'Recording ghost behind icon',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF9F0A),
              white,
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            Color.alphaBlend(
              const Color(0xFFFF9F0A).withValues(alpha: 0.12),
              white,
            ),
          ),
        ];
        expect(nonTextPairings.length, 13);
        for (final (name, fg, surface) in nonTextPairings) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(3.0),
            reason: '$name failed 3.0:1',
          );
        }
      },
    );

    test('all 3 Batch 833 screens delegate to AppTheme contrast helpers', () {
      final detail = File(
        'lib/screens/training/training_session_detail_screen.dart',
      ).readAsStringSync();
      expect(detail, contains('AppTheme.shellMuted'));
      expect(detail, contains('AppTheme.resolveLightForeground('));
      expect(detail, contains('AppTheme.ensureContrastOnTint('));
      expect(detail, contains('AppTheme.accessibleGreen'));
      expect(detail, contains('AppTheme.accessibleBlue'));
      expect(detail, contains('AppTheme.accessibleAmber'));
      expect(detail, isNot(contains('color: Color(0xFF98989D)')));
      expect(detail, isNot(contains('color: Color(0xFF2DD4BF)')));
      expect(detail, isNot(contains('color: Color(0xFF34D399)')));
      expect(detail, isNot(contains('color: Color(0xFF38BDF8)')));

      final recording = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(recording, contains('AppTheme.shellMuted'));
      expect(recording, contains('AppTheme.ensureContrastOnTint('));
      expect(recording, contains('AppTheme.resolveLightForeground('));
      expect(recording, contains('color: AppTheme.accessibleBlue'));
      expect(
        recording,
        isNot(contains('hintStyle: const TextStyle(color: Color(0xFF8E8E93))')),
      );

      final plan = File(
        'lib/screens/training/training_plan_screen.dart',
      ).readAsStringSync();
      expect(plan, contains('AppTheme.shellMuted'));
      expect(plan, contains('AppTheme.resolveLightForeground('));
      expect(plan, isNot(contains('color: Color(0xFFAEAEB2)')));
      expect(
        plan,
        isNot(
          contains(
            'style: const TextStyle(\n                        color: Color(0xFFFF5E3A),',
          ),
        ),
      );
      expect(
        plan,
        isNot(
          contains(
            'style: const TextStyle(\n                      color: Color(0xFFFF5E3A),',
          ),
        ),
      );
      expect(
        plan,
        isNot(
          contains(
            ': (isToday\n                                          ? const Color(0xFFFF5E3A)',
          ),
        ),
      );
    });
  });

  group('Batch 834 centralized helpers, 43 sites, and repo-wide guard (c0a0d10d)', () {
    test(
      'AppTheme.lightHintStyle, lightDisclosureChevronColor, and resolveLightStatusTone meet WCAG 2.2 AA',
      () {
        const surfaces = <Color>[
          AppTheme.shellSurface,
          AppTheme.shellBackground,
          Color(0xFFF8FAFC),
        ];
        final hintStyle = AppTheme.lightHintStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        );
        expect(hintStyle.color, AppTheme.shellMuted);
        expect(hintStyle.fontSize, 12.5);
        expect(hintStyle.fontWeight, FontWeight.w500);
        expect(AppTheme.lightDisclosureChevronColor, AppTheme.shellMuted);

        for (final surface in surfaces) {
          expect(
            AppTheme.contrastRatio(hintStyle.color!, surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            AppTheme.contrastRatio(
              AppTheme.lightDisclosureChevronColor,
              surface,
            ),
            greaterThanOrEqualTo(3.0),
          );
        }

        final accents = <Color>[
          const Color(0xFF34C759),
          const Color(0xFFFFD60A),
          const Color(0xFFFF9F0A),
          const Color(0xFFFF453A),
          const Color(0xFFFF3B30),
          const Color(0xFFFF9500),
          const Color(0xFF10B981),
          const Color(0xFF38BDF8),
          const Color(0xFFF59E0B),
        ];
        for (final accent in accents) {
          for (final surface in surfaces) {
            final textTone = AppTheme.resolveLightStatusTone(
              accent,
              surface: surface,
              tintAlpha: 0.10,
            );
            final tint10 = Color.alphaBlend(
              accent.withValues(alpha: 0.10),
              surface,
            );
            expect(
              AppTheme.contrastRatio(textTone, tint10),
              greaterThanOrEqualTo(4.5),
              reason: 'text tone for $accent on $surface failed 4.5:1',
            );

            final iconTone = AppTheme.resolveLightStatusTone(
              accent,
              surface: surface,
              tintAlpha: 0.14,
              isNonText: true,
            );
            final tint14 = Color.alphaBlend(
              accent.withValues(alpha: 0.14),
              surface,
            );
            expect(
              AppTheme.contrastRatio(iconTone, tint14),
              greaterThanOrEqualTo(3.0),
              reason: 'icon tone for $accent on $surface failed 3.0:1',
            );
          }
        }
      },
    );

    testWidgets(
      'LightSurfaceStatusBanner resolves WCAG 2.2 AA icon and title contrast',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  LightSurfaceStatusBanner(
                    icon: Icons.thermostat_rounded,
                    title: 'HEAT NORMAL',
                    subtitle: 'Safe conditions',
                    accent: Color(0xFF34C759),
                  ),
                  LightSurfaceStatusBanner(
                    icon: Icons.thermostat_rounded,
                    title: 'HEAT CAUTION',
                    subtitle: 'Drink extra water',
                    accent: Color(0xFFFFD60A),
                  ),
                  LightSurfaceStatusBanner(
                    icon: Icons.thermostat_rounded,
                    title: 'HEAT EXTREME',
                    subtitle: 'Reduce pace',
                    accent: Color(0xFFFF9F0A),
                  ),
                  LightSurfaceStatusBanner(
                    icon: Icons.thermostat_rounded,
                    title: 'HEAT DANGER',
                    subtitle: 'Postpone hard efforts',
                    accent: Color(0xFFFF453A),
                  ),
                ],
              ),
            ),
          ),
        );

        final cases = <(String, Color)>[
          ('HEAT NORMAL', const Color(0xFF34C759)),
          ('HEAT CAUTION', const Color(0xFFFFD60A)),
          ('HEAT EXTREME', const Color(0xFFFF9F0A)),
          ('HEAT DANGER', const Color(0xFFFF453A)),
        ];
        for (final (title, accent) in cases) {
          final bg = Color.alphaBlend(
            accent.withValues(alpha: 0.10),
            AppTheme.shellSurface,
          );
          final text = tester.widget<Text>(find.text(title));
          expect(
            AppTheme.contrastRatio(text.style!.color!, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$title contrast failed 4.5:1',
          );
        }
      },
    );

    test('all 9 Batch 834 files migrate to shared helpers', () {
      final profile = File(
        'lib/screens/profile_screen.dart',
      ).readAsStringSync();
      expect(profile, contains('AppTheme.lightDisclosureChevronColor'));
      expect(profile, contains('color: AppTheme.shellMuted'));

      final equip = File(
        'lib/widgets/profile/profile_equipment_section.dart',
      ).readAsStringSync();
      expect(equip, contains('AppTheme.lightHintStyle('));
      expect(equip, contains('AppTheme.resolveLightStatusTone('));
      expect(
        equip,
        isNot(contains('hintStyle: const TextStyle(color: Color(0xFF8E8E93))')),
      );

      final pb = File(
        'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
      ).readAsStringSync();
      expect(pb, contains('color: AppTheme.shellMuted'));
      expect(
        pb,
        isNot(
          contains(
            'style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)',
          ),
        ),
      );

      final onboarding = File(
        'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
      ).readAsStringSync();
      expect(onboarding, contains('AppTheme.resolveLightStatusTone('));
      expect(onboarding, contains('AppTheme.accessibleGreen'));
      expect(onboarding, isNot(contains('color: Color(0xFF34C759)')));

      final fueling = File(
        'lib/screens/nutrition/race_fueling_strategy_screen.dart',
      ).readAsStringSync();
      expect(fueling, contains('color: AppTheme.shellMuted'));
      expect(fueling, contains('color: AppTheme.accessibleAmber'));
      expect(fueling, contains('color: AppTheme.accessibleBlue'));

      final cmd = File(
        'lib/screens/nutrition/nutrition_command_center_screen.dart',
      ).readAsStringSync();
      expect(cmd, contains('LightSurfaceStatusBanner('));
      expect(
        cmd,
        isNot(
          contains(
            'style: const TextStyle(\n                                        color: Color(0xFF007AFF),\n                                        fontWeight: FontWeight.bold,\n                                        fontSize: 12,',
          ),
        ),
      );

      final addFood = File(
        'lib/screens/nutrition/add_food_screen.dart',
      ).readAsStringSync();
      expect(addFood, contains('hintStyle: AppTheme.lightHintStyle()'));
      expect(addFood, isNot(contains('AppTheme.shellMuted.withValues(')));

      final habits = File(
        'lib/widgets/whoop/habit_impact_analytics_sheet.dart',
      ).readAsStringSync();
      expect(habits, contains('color: AppTheme.shellMuted'));
      expect(habits, isNot(contains('color: Color(0xFF8E8E93)')));

      final anatomy = File(
        'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
      ).readAsStringSync();
      expect(anatomy, contains('AppTheme.resolveLightStatusTone('));
      expect(anatomy, contains('color: AppTheme.shellMuted'));
    });

    test(
      'repo-wide static guard blocks new low-contrast hintStyle and raw status text literals',
      () {
        final hintPattern = RegExp(
          r'hintStyle:\s*(?:const\s+)?TextStyle\([^)]*(?:0xFF(?:8E8E93|94A3B8|AEAEB2)|shellMuted\.withValues)[^)]*\)',
        );
        final statusPattern = RegExp(
          r'TextStyle\([^)]*color:\s*(?:const\s+)?Color\(0xFF(?:34C759|FFD60A|FF9F0A)\)',
        );

        // Explicit baseline allowlist for pre-existing dark-surface or unmigrated
        // overlays outside Batch 834 scope. Do NOT add new files here without
        // verifying dark-surface context.
        const hintAllowlist = <String>{
          'lib/screens/training/add_edit_training_session_screen.dart',
          'lib/screens/training/live_gym_workout_screen.dart',
        };
        const statusAllowlist = <String>{
          'lib/screens/gamification/cyra_arena_screen.dart',
          'lib/screens/training/live_gym_workout_screen.dart',
          'lib/screens/training/tactical_race_pacing_screen.dart',
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart', // dark workout log modal L4765-L4880
          'lib/widgets/live/live_training_bar.dart',
          'lib/widgets/training/best_efforts_section.dart',
          'lib/widgets/training/matched_run_history_card.dart',
        };

        final hintViolations = <String>[];
        final statusViolations = <String>[];
        for (final root in ['lib/screens', 'lib/widgets']) {
          final dir = Directory(root);
          if (!dir.existsSync()) continue;
          for (final entity in dir.listSync(recursive: true)) {
            if (entity is! File || !entity.path.endsWith('.dart')) continue;
            final normalized = entity.path.replaceAll('\\', '/');
            final content = entity.readAsStringSync();
            if (!hintAllowlist.contains(normalized) &&
                hintPattern.hasMatch(content)) {
              hintViolations.add(normalized);
            }
            if (!statusAllowlist.contains(normalized) &&
                statusPattern.hasMatch(content)) {
              statusViolations.add(normalized);
            }
          }
        }

        expect(
          hintViolations,
          isEmpty,
          reason:
              'Use AppTheme.lightHintStyle() or inherit inputDecorationTheme.hintStyle: $hintViolations',
        );
        expect(
          statusViolations,
          isEmpty,
          reason:
              'Use AppTheme.resolveLightStatusTone() on light surfaces: $statusViolations',
        );
      },
    );
  });

  group('Batch 843 ActivityCalendar 96 contrast pairings (6e9910c1)', () {
    test(
      'all sport bubbles, mini bubbles, micro dots, badges, and DayActivitySheet controls pass WCAG 2.2 AA',
      () {
        const white = AppTheme.shellSurface;
        const bg = AppTheme.shellBackground;
        const alt = AppTheme.shellSurfaceAlt;
        const sportColors = <Color>[
          StravaSportPalette.runOrange,
          StravaSportPalette.rideCyan,
          StravaSportPalette.swimTeal,
          StravaSportPalette.strengthAmber,
          StravaSportPalette.walkGreen,
          StravaSportPalette.otherViolet,
        ];
        const zoneColors = <Color>[
          Color(0xFF60A5FA),
          Color(0xFF34D399),
          Color(0xFFFBBF24),
          Color(0xFFF97316),
          Color(0xFFEF4444),
          Color(0xFF94A3B8),
        ];

        for (final sport in sportColors) {
          final bubbleFill = AppTheme.resolveLightForeground(
            sport,
            white,
            minRatio: 4.8,
          );
          final bubbleEdge = Color.alphaBlend(
            bubbleFill.withValues(alpha: 0.98),
            white,
          );
          final bubbleFg = AppTheme.onSurfaceForBackground(
            bubbleEdge,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(bubbleFg, bubbleEdge),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            AppTheme.contrastRatio(bubbleFg, bubbleFill),
            greaterThanOrEqualTo(4.5),
          );

          final miniFill = AppTheme.resolveLightForeground(
            sport,
            white,
            minRatio: 3.0,
          );
          final miniFg = AppTheme.onSurfaceForBackground(
            miniFill,
            minRatio: 3.0,
          );
          expect(
            AppTheme.contrastRatio(miniFg, miniFill),
            greaterThanOrEqualTo(3.0),
          );

          final badgeTint = Color.alphaBlend(
            sport.withValues(alpha: 0.14),
            white,
          );
          final badgeFg = AppTheme.resolveLightForeground(
            sport,
            white,
            tintAlpha: 0.14,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(badgeFg, badgeTint),
            greaterThanOrEqualTo(4.5),
          );
        }

        for (final z in zoneColors) {
          final heartFg = AppTheme.resolveLightForeground(
            z,
            white,
            minRatio: 3.0,
          );
          expect(
            AppTheme.contrastRatio(heartFg, white),
            greaterThanOrEqualTo(3.0),
          );
          final pillTint = Color.alphaBlend(z.withValues(alpha: 0.14), white);
          final pillFg = AppTheme.resolveLightForeground(
            z,
            white,
            tintAlpha: 0.14,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(pillFg, pillTint),
            greaterThanOrEqualTo(4.5),
          );
        }

        final raceTint = Color.alphaBlend(
          const Color(0xFFF59E0B).withValues(alpha: 0.14),
          white,
        );
        final raceFg = AppTheme.ensureContrastOnTint(
          const Color(0xFFD97706),
          const Color(0xFFF59E0B),
          white,
          alpha: 0.14,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(raceFg, raceTint),
          greaterThanOrEqualTo(4.5),
        );

        final inactiveTabFg = AppTheme.ensureContrast(
          AppTheme.shellMuted,
          alt,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(inactiveTabFg, alt),
          greaterThanOrEqualTo(4.5),
        );
        final inactiveBadgeBg = Color.alphaBlend(
          Colors.black.withValues(alpha: 0.06),
          alt,
        );
        final inactiveBadgeFg = AppTheme.ensureContrast(
          AppTheme.shellMuted,
          inactiveBadgeBg,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(inactiveBadgeFg, inactiveBadgeBg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleAmber, white),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleGreen, white),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, white),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.resolveLightForeground(
              const Color(0xFF34C759),
              bg,
              minRatio: 3.0,
            ),
            bg,
          ),
          greaterThanOrEqualTo(3.0),
        );
      },
    );

    test('activity_calendar.dart drops raw low-contrast literals', () {
      final cal = File(
        'lib/widgets/calendar/activity_calendar.dart',
      ).readAsStringSync();
      expect(cal, isNot(contains(': const Color(0xFFAEAEB2)),')));
      expect(cal, isNot(contains('color: Color(0xFFD97706)')));
      expect(cal, isNot(contains('color: isCurrentMonth ? 1.0 : 0.55')));
      expect(cal, contains('AppTheme.accessibleAmber'));
      expect(cal, contains('AppTheme.accessibleGreen'));
      expect(cal, contains('AppTheme.shellMuted'));
      expect(cal, contains('AppTheme.ensureContrastOnTint('));
    });
  });

  group('Batch 850 WHOOP readiness card & habit sheets contrast (e5001c72)', () {
    const white = AppTheme.shellSurface;
    const bg = AppTheme.shellBackground;

    test(
      'WHOOP resolved light foregrounds meet 4.5:1 text & 3.0:1 non-text AA',
      () {
        final textPairs = <(String, Color, Color, double?)>[
          (
            'Today Deník návyků link',
            AppTheme.resolveLightForeground(
              const Color(0xFFFF5E3A),
              white,
              minRatio: 4.5,
            ),
            white,
            null,
          ),
          (
            'Today delta emerald',
            AppTheme.resolveLightForeground(
              AppTheme.recoveryEmerald,
              white,
              minRatio: 4.5,
            ),
            white,
            null,
          ),
          (
            'Today delta amber',
            AppTheme.resolveLightForeground(
              AppTheme.warningAmber,
              white,
              minRatio: 4.5,
            ),
            white,
            null,
          ),
          (
            'Today delta coral',
            AppTheme.resolveLightForeground(
              AppTheme.alertCoral,
              white,
              minRatio: 4.5,
            ),
            white,
            null,
          ),
          (
            'HabitJournal 30denní graf link',
            AppTheme.resolveLightForeground(
              AppTheme.strainCyan,
              bg,
              minRatio: 4.5,
            ),
            bg,
            null,
          ),
          (
            'HabitJournal pill cyan on 0.10 tint',
            AppTheme.resolveLightForeground(
              AppTheme.strainCyan,
              bg,
              tintAlpha: 0.10,
              minRatio: 4.5,
            ),
            Color.alphaBlend(AppTheme.strainCyan.withValues(alpha: 0.10), bg),
            null,
          ),
          (
            'HabitJournal badge cyan on 0.14 tint',
            AppTheme.resolveLightForeground(
              AppTheme.strainCyan,
              bg,
              tintAlpha: 0.14,
              minRatio: 4.5,
            ),
            Color.alphaBlend(AppTheme.strainCyan.withValues(alpha: 0.14), bg),
            null,
          ),
          (
            'HabitAnalytics recovery emerald on 0.12 tint',
            AppTheme.resolveLightForeground(
              AppTheme.recoveryEmerald,
              white,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              AppTheme.recoveryEmerald.withValues(alpha: 0.12),
              white,
            ),
            null,
          ),
          (
            'HabitAnalytics alert coral on 0.12 tint',
            AppTheme.resolveLightForeground(
              AppTheme.alertCoral,
              white,
              tintAlpha: 0.12,
              minRatio: 4.5,
            ),
            Color.alphaBlend(
              AppTheme.alertCoral.withValues(alpha: 0.12),
              white,
            ),
            null,
          ),
        ];
        for (final (name, fg, surface, _) in textPairs) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name failed WCAG 2.2 SC 1.4.3',
          );
        }

        expect(
          AppTheme.contrastRatio(AppTheme.lightDisclosureChevronColor, white),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.sliderTrackBorderColor, white),
          greaterThanOrEqualTo(3.0),
        );
        for (final accent in [
          AppTheme.warningAmber,
          AppTheme.alertCoral,
          AppTheme.recoveryEmerald,
          AppTheme.strainCyan,
          AppTheme.cardioPink,
        ]) {
          final tintedBg = Color.alphaBlend(
            accent.withValues(alpha: 0.12),
            white,
          );
          final resolved = AppTheme.resolveLightForeground(
            accent,
            white,
            tintAlpha: 0.12,
            minRatio: 3.0,
          );
          expect(
            AppTheme.contrastRatio(resolved, tintedBg),
            greaterThanOrEqualTo(3.0),
          );
        }
      },
    );

    test(
      'WHOOP widgets use AppTheme contrast resolvers and accessible switch colors',
      () {
        final today = File(
          'lib/widgets/whoop/today_whoop_dashboard_card.dart',
        ).readAsStringSync();
        expect(today, contains('AppTheme.lightDisclosureChevronColor'));
        expect(today, contains('AppTheme.resolveLightForeground('));
        expect(today, isNot(contains('color: Color(0xFFAEAEB2)')));

        final journal = File(
          'lib/widgets/whoop/habit_impact_journal_sheet.dart',
        ).readAsStringSync();
        expect(journal, contains('AppTheme.sliderTrackBorderColor'));
        expect(journal, contains('activeThumbColor: Colors.white'));
        expect(
          journal,
          isNot(contains('inactiveTrackColor: const Color(0xFFE5E5EA)')),
        );

        final analytics = File(
          'lib/widgets/whoop/habit_impact_analytics_sheet.dart',
        ).readAsStringSync();
        expect(
          analytics,
          isNot(contains('color: item.color.withValues(alpha: 0.95)')),
        );
        expect(
          analytics,
          isNot(contains('color: item.accentColor.withValues(alpha: 0.85)')),
        );
      },
    );
  });

  group('Batch 856 remaining 9 light-surface contrast sites (c0a0d10d)', () {
    test(
      'tinted #F2F2F7 status tones, pill foregrounds, and onboarding button colors meet WCAG 2.2 AA',
      () {
        for (final accent in const [
          Color(0xFF34C759),
          Color(0xFFFF9500),
          Color(0xFFFF3B30),
        ]) {
          final tintedBg = Color.alphaBlend(
            accent.withValues(alpha: 0.14),
            AppTheme.shellBackground,
          );
          final resolved = AppTheme.resolveLightStatusTone(
            accent,
            surface: AppTheme.shellBackground,
            tintAlpha: 0.14,
            isNonText: true,
          );
          expect(
            AppTheme.contrastRatio(resolved, tintedBg),
            greaterThanOrEqualTo(3.0),
            reason: 'Equipment cushioning icon $accent failed 3.0:1 on #F2F2F7',
          );
        }

        for (final accent in const [Color(0xFFFF5E3A), Color(0xFF34C759)]) {
          final tintedBg = Color.alphaBlend(
            accent.withValues(alpha: 0.14),
            AppTheme.shellBackground,
          );
          final resolved = AppTheme.resolveLightForeground(
            accent,
            AppTheme.shellBackground,
            tintAlpha: 0.14,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(resolved, tintedBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Personal bests pill $accent failed 4.5:1 on #F2F2F7',
          );
        }

        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, Colors.white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleGreen, Colors.white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, Colors.white),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test(
      'Equipment Locker, Personal Bests, and Onboarding guard against raw low-contrast literals',
      () {
        final equipment = File(
          'lib/widgets/profile/profile_equipment_section.dart',
        ).readAsStringSync();
        expect(equipment, contains('surface: AppTheme.shellBackground'));
        expect(equipment, contains('isSelected ? AppTheme.accessibleBlue'));
        expect(equipment, contains('isMuted ? AppTheme.shellMuted'));
        expect(
          equipment,
          isNot(
            contains(
              'accentColor,\n                surface: AppTheme.shellSurface,',
            ),
          ),
        );

        final pbs = File(
          'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
        ).readAsStringSync();
        expect(pbs, contains('AppTheme.shellBackground,'));
        expect(pbs, contains('tintAlpha: 0.14,'));
        expect(
          pbs,
          isNot(contains('foregroundColor: const Color(0xFFFF5E3A)')),
        );
        expect(
          pbs,
          isNot(contains('foregroundColor: const Color(0xFF34C759)')),
        );

        final onboarding = File(
          'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
        ).readAsStringSync();
        expect(onboarding, contains('? AppTheme.accessibleGreen'));
        expect(onboarding, contains(': AppTheme.accessibleBlue'));
        expect(
          onboarding,
          isNot(
            contains(
              'foregroundColor: _healthPaired\n                    ? const Color(0xFF34C759)',
            ),
          ),
        );
      },
    );
  });

  group('Batch 866 dark command buttons and contrast fixes (60af0c0c)', () {
    test(
      'SpaceCommandScaffold buttons, check-in score, feed hint, social badges, and segment delta meet WCAG 2.2 AA',
      () {
        const panelBg = Color(0xFF1C1C1E);
        expect(
          AppTheme.contrastRatio(Colors.white, panelBg),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.controlBorder, panelBg),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.strainCyan, panelBg),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.onSurfaceForBackground(AppTheme.strainCyan),
            AppTheme.strainCyan,
          ),
          greaterThanOrEqualTo(4.5),
        );

        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleBlue,
            const Color(0xFFF2F2F7),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, Colors.white),
          greaterThanOrEqualTo(4.5),
        );

        for (final accent in const [
          Color(0xFFEF4444),
          Color(0xFF8B5CF6),
          Color(0xFF22C55E),
          Color(0xFF38BDF8),
          Color(0xFFF59E0B),
        ]) {
          final tinted = Color.alphaBlend(
            accent.withValues(alpha: 0.12),
            Colors.white,
          );
          final resolved = AppTheme.resolveLightStatusTone(
            accent,
            surface: Colors.white,
            tintAlpha: 0.12,
          );
          expect(
            AppTheme.contrastRatio(resolved, tinted),
            greaterThanOrEqualTo(4.5),
          );
        }

        final segBg = Color.alphaBlend(
          const Color(0xFFEF4444).withValues(alpha: 0.15),
          const Color(0xFF161618),
        );
        final segFg = AppTheme.ensureContrastOnTint(
          const Color(0xFFEF4444),
          const Color(0xFFEF4444),
          const Color(0xFF161618),
          alpha: 0.15,
        );
        expect(AppTheme.contrastRatio(segFg, segBg), greaterThanOrEqualTo(4.5));

        final spaceSurfaces = File(
          'lib/widgets/space_command_surfaces.dart',
        ).readAsStringSync();
        expect(spaceSurfaces, contains('AppTheme.darkCommandTheme(context)'));

        final checkIn = File(
          'lib/widgets/wellness/morning_recovery_check_in_sheet.dart',
        ).readAsStringSync();
        expect(checkIn, contains('AppTheme.accessibleBlue'));
        expect(checkIn, isNot(contains('Color(0xFF007AFF)')));

        final feed = File(
          'lib/screens/social/feed_screen.dart',
        ).readAsStringSync();
        expect(feed, contains('AppTheme.lightHintStyle(fontSize: 13)'));

        final socialHub = File(
          'lib/screens/social_hub_screen.dart',
        ).readAsStringSync();
        expect(socialHub, contains('AppTheme.resolveLightStatusTone('));

        final segmentDialog = File(
          'lib/widgets/map/segment_finish_celebration_dialog.dart',
        ).readAsStringSync();
        expect(segmentDialog, contains('AppTheme.ensureContrastOnTint('));
      },
    );
  });

  group(
    'Batch 870 game mode & combined events light-surface contrast (66a5ed91)',
    () {
      test(
        'resolved foregrounds across combined_events, rhythm_runner, decathlon_hub, and training pass WCAG 2.2 AA',
        () {
          final textPairs = <(Color accent, Color surface, double alpha)>[
            (const Color(0xFFFF9E00), AppTheme.shellBackground, 0.0),
            (const Color(0xFF38BDF8), AppTheme.shellBackground, 0.12),
            (const Color(0xFFFF9E00), AppTheme.shellSurface, 0.0),
            (const Color(0xFF0284C7), AppTheme.shellSurface, 0.0),
            (const Color(0xFFFFB703), AppTheme.shellBackground, 0.14),
            (const Color(0xFFEF4444), AppTheme.shellBackground, 0.0),
            (const Color(0xFFF59E0B), AppTheme.shellBackground, 0.0),
            (const Color(0xFF10B981), AppTheme.shellBackground, 0.0),
            (const Color(0xFF007AFF), AppTheme.shellSurface, 0.0),
            (const Color(0xFFEF4444), AppTheme.shellSurface, 0.0),
            (const Color(0xFFEF4444), AppTheme.shellSurface, 0.15),
            (const Color(0xFF0284C7), AppTheme.shellSurface, 0.12),
            (const Color(0xFF0284C7), AppTheme.shellBackground, 0.0),
            (const Color(0xFF059669), AppTheme.shellSurface, 0.0),
            (const Color(0xFFFF9F0A), AppTheme.shellSurface, 0.15),
          ];
          for (final (accent, surface, alpha) in textPairs) {
            final bg = alpha == 0.0
                ? surface
                : Color.alphaBlend(accent.withValues(alpha: alpha), surface);
            final fg = AppTheme.resolveLightStatusTone(
              accent,
              surface: surface,
              tintAlpha: alpha == 0.0 ? null : alpha,
            );
            expect(AppTheme.contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));
          }

          final iconPairs = <(Color accent, Color surface, double alpha)>[
            (const Color(0xFFFFD122), AppTheme.shellSurface, 0.0),
            (const Color(0xFFFF9F0A), AppTheme.shellSurface, 0.12),
          ];
          for (final (accent, surface, alpha) in iconPairs) {
            final bg = alpha == 0.0
                ? surface
                : Color.alphaBlend(accent.withValues(alpha: alpha), surface);
            final fg = AppTheme.resolveLightStatusTone(
              accent,
              surface: surface,
              tintAlpha: alpha == 0.0 ? null : alpha,
              isNonText: true,
            );
            expect(AppTheme.contrastRatio(fg, bg), greaterThanOrEqualTo(3.0));
          }

          final combined = File(
            'lib/screens/social/combined_events_screen.dart',
          ).readAsStringSync();
          expect(combined, contains('LightSurfaceAccentPill('));
          expect(combined, contains('AppTheme.resolveLightStatusTone('));

          final rhythm = File(
            'lib/screens/game_mode/rhythm_runner_screen.dart',
          ).readAsStringSync();
          expect(rhythm, contains('LightSurfaceAccentPill('));
          expect(rhythm, isNot(contains('color: Color(0xFFFFB703)')));

          final decathlon = File(
            'lib/screens/game_mode/decathlon_hub_screen.dart',
          ).readAsStringSync();
          expect(decathlon, contains('LightSurfaceAccentPill('));
          expect(
            decathlon,
            isNot(
              contains(
                "'{pts} pts'.trWith({'pts': '\${entry.points}'}),\n                style: const TextStyle(\n                  color: Color(0xFF059669),",
              ),
            ),
          );

          final training = File(
            'lib/screens/game_mode/training_screen.dart',
          ).readAsStringSync();
          expect(training, contains('LightSurfaceTintedIconBox('));
          expect(training, contains('LightSurfaceAccentPill('));
          expect(training, isNot(contains('Color(0xFF8E8E93)')));
        },
      );
    },
  );

  group('Batch 871 Command Deck light-surface contrast (b2bb9d7a)', () {
    test(
      'Command Deck accents and controls meet WCAG 2.2 AA across all 6 files',
      () {
        for (final accent in const [
          Color(0xFF30D158),
          Color(0xFFFF9F0A),
          Color(0xFFFF453A),
          Color(0xFF0A84FF),
          Color(0xFFBF5AF2),
        ]) {
          for (final surface in const [
            AppTheme.shellSurface,
            AppTheme.shellBackground,
          ]) {
            for (final alpha in const [0.0, 0.12, 0.14]) {
              final bg = alpha == 0.0
                  ? surface
                  : Color.alphaBlend(accent.withValues(alpha: alpha), surface);
              final textFg = AppTheme.resolveLightForeground(
                accent,
                surface,
                tintAlpha: alpha == 0.0 ? null : alpha,
                minRatio: 4.5,
              );
              final iconFg = AppTheme.resolveLightForeground(
                accent,
                surface,
                tintAlpha: alpha == 0.0 ? null : alpha,
                minRatio: 3.0,
              );
              expect(
                AppTheme.contrastRatio(textFg, bg),
                greaterThanOrEqualTo(4.5),
              );
              expect(
                AppTheme.contrastRatio(iconFg, bg),
                greaterThanOrEqualTo(3.0),
              );
            }
          }
        }

        expect(
          AppTheme.contrastRatio(
            AppTheme.progressTrackColor,
            AppTheme.shellBackground,
          ),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.inputBorderColor,
            AppTheme.shellBackground,
          ),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.lightDisclosureChevronColor,
            AppTheme.shellBackground,
          ),
          greaterThanOrEqualTo(3.0),
        );

        for (final path in const [
          'lib/screens/command_deck/athlete_identity_hub.dart',
          'lib/screens/command_deck/biofeedback_system_hub.dart',
          'lib/screens/command_deck/priority_launches_hub.dart',
          'lib/screens/command_deck/coach_decision_priorities.dart',
          'lib/screens/command_deck/unified_command_center_hub.dart',
          'lib/screens/command_deck_screen.dart',
        ]) {
          final src = File(path).readAsStringSync();
          expect(src, contains('AppTheme.'), reason: path);
          expect(
            src,
            isNot(contains('color: Color(0xFFC7C7CC)')),
            reason: '$path must use AppTheme.lightDisclosureChevronColor',
          );
          expect(
            src,
            isNot(contains('color: const Color(0xFF8E8E93)')),
            reason: '$path must not use raw #8E8E93 pin icons',
          );
        }
      },
    );

    test(
      'Batches 903-905 (4b267306, 59d94122, ab20117e): ActivityRecordingScreen, Route Planner, Session Detail, Feed, and Gym Strength contrast tokens',
      () {
        // Core replacement contrast guarantees (SC 1.4.3 >= 4.5, SC 1.4.11 >= 3.0)
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleBlue,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleGreen,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleAmber,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleCyan,
            AppTheme.shellBackground,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(const Color(0xFFC81E1E), Colors.white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(const Color(0xFFC93B1A), Colors.white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.inputBorderColor,
            const Color(0xFFF2F2F7),
          ),
          greaterThanOrEqualTo(3.0),
        );

        // Source-level guards against reintroducing audited failing literals
        final recording = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(recording, isNot(contains('color: Color(0xFF007AFF)')));
        expect(recording, isNot(contains('color: Color(0xFFD97706)')));
        expect(recording, isNot(contains('color: Color(0xFF5AC8FA)')));
        expect(recording, isNot(contains('color: Color(0xFF248A3D)')));
        expect(recording, contains('AppTheme.accessibleBlue'));
        expect(recording, contains('AppTheme.accessibleAmber'));
        expect(recording, contains('AppTheme.accessibleCyan'));
        expect(recording, contains('AppTheme.accessibleGreen'));

        for (final entry in const {
          'lib/screens/map/mapy_route_planner_screen.dart': 5,
          'lib/screens/map/widgets/route_itinerary_sheet.dart': 6,
          'lib/screens/map/widgets/route_elevation_profile_sheet.dart': 2,
        }.entries) {
          final src = File(entry.key).readAsStringSync();
          expect(src, isNot(contains('Color(0xFF64D2FF)')), reason: entry.key);
          expect(
            src,
            isNot(contains('border: Border.all(color: Colors.grey.shade300')),
            reason: entry.key,
          );
          expect(
            'AppTheme.inputBorderColor'.allMatches(src).length,
            greaterThanOrEqualTo(entry.value),
            reason: entry.key,
          );
        }

        final detail = File(
          'lib/screens/training/training_session_detail_screen.dart',
        ).readAsStringSync();
        expect(detail, contains('AppTheme.accessibleBlue'));
        expect(detail, contains('AppTheme.shellMuted'));

        final feed = File(
          'lib/screens/social/feed_screen.dart',
        ).readAsStringSync();
        expect(feed, isNot(contains('color: Color(0xFFFF5E3A)')));
        expect(feed, isNot(contains('color: Color(0xFF248A3D)')));

        final gym = File(
          'lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart',
        ).readAsStringSync();
        expect(gym, isNot(contains('color: Color(0xFFFF5E3A)')));
        expect(gym, contains('AppTheme.ensureContrastOnTint'));
      },
    );

    test(
      'Batch 913 (6c1e1b4a): WorkoutAnalysisWidget uses opaque light surfaces and contrast-resolved accents',
      () {
        final src = File(
          'lib/widgets/activity/workout_analysis_widget.dart',
        ).readAsStringSync();
        expect(src, isNot(contains('Colors.orange.shade300')));
        expect(src, isNot(contains('Colors.white.withValues(alpha:')));
        expect(src, isNot(contains('.withValues(alpha: 0.45)')));
        expect(src, contains('AppTheme.shellSurface'));
        expect(src, contains('AppTheme.shellBackground'));
        expect(src, contains('AppTheme.accessibleAmber'));
        expect(src, contains('AppTheme.inputBorderColor'));
        expect(src, contains('AppTheme.resolveLightForeground'));

        // Metric chart bars & labels meet SC 1.4.3 (>= 4.5) and SC 1.4.11 (>= 3.0)
        for (final color in const [
          Colors.orange,
          Colors.green,
          Colors.blue,
          Colors.red,
          Colors.purple,
        ]) {
          final label = AppTheme.resolveLightForeground(
            color,
            AppTheme.shellBackground,
            minRatio: 4.5,
          );
          final barBottom = AppTheme.resolveLightForeground(
            color,
            AppTheme.shellBackground,
            minRatio: 3.0,
          );
          expect(
            AppTheme.contrastRatio(label, AppTheme.shellBackground),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            AppTheme.contrastRatio(barBottom, AppTheme.shellBackground),
            greaterThanOrEqualTo(3.0),
          );
        }
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleAmber,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(Colors.white, AppTheme.accessibleAmber),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, AppTheme.shellBackground),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.inputBorderColor,
            AppTheme.shellSurface,
          ),
          greaterThanOrEqualTo(3.0),
        );
      },
    );

    test(
      'Batch 914 (af3ca570): Equipment, Race Fueling (all 6 FuelingTypes), and MapScreen light controls meet WCAG 2.2 AA',
      () {
        // All 14 shoe/bike brand accents resolve to >= 4.5:1 text & >= 3.0:1 chip border
        const brandAccents = <String, Color>{
          'Nike': Color(0xFFE2E8F0),
          'Adidas': Color(0xFF38BDF8),
          'Asics': Color(0xFF818CF8),
          'Hoka': Color(0xFF38BDF8),
          'Saucony': Color(0xFFFB923C),
          'NewBalance': Color(0xFFF87171),
          'OnRunning': Color(0xFFE4E4E7),
          'Brooks': Color(0xFF34D399),
          'Puma': Color(0xFFFACC15),
          'Mizuno': Color(0xFF60A5FA),
          'Trek': Color(0xFFEF4444),
          'Specialized': Color(0xFFEF4444),
          'Canyon': Color(0xFFFB923C),
          'Giant': Color(0xFF2DD4BF),
        };
        for (final entry in brandAccents.entries) {
          for (final alpha in const [0.12, 0.18]) {
            final bg = Color.alphaBlend(
              entry.value.withValues(alpha: alpha),
              AppTheme.shellSurface,
            );
            final fg = AppTheme.resolveLightForeground(
              entry.value,
              AppTheme.shellSurface,
              tintAlpha: alpha,
              minRatio: 4.5,
            );
            expect(
              AppTheme.contrastRatio(fg, bg),
              greaterThanOrEqualTo(4.5),
              reason: '${entry.key} pill @ $alpha failed SC 1.4.3',
            );
          }
          final border = AppTheme.resolveLightForeground(
            entry.value,
            AppTheme.shellBackground,
            tintAlpha: 0.16,
            minRatio: 3.0,
          );
          final modalFill = Color.alphaBlend(
            entry.value.withValues(alpha: 0.16),
            AppTheme.shellBackground,
          );
          expect(
            AppTheme.contrastRatio(border, AppTheme.shellBackground),
            greaterThanOrEqualTo(3.0),
            reason:
                '${entry.key} selected chip border failed SC 1.4.11 on #F2F2F7',
          );
          expect(
            AppTheme.contrastRatio(border, modalFill),
            greaterThanOrEqualTo(3.0),
            reason:
                '${entry.key} selected chip border failed SC 1.4.11 on 16% tinted #F2F2F7',
          );
        }

        // Selected role ChoiceChip label on 14% accessibleBlue tint over #F2F2F7
        final roleTintBg = Color.alphaBlend(
          AppTheme.accessibleBlue.withValues(alpha: 0.14),
          AppTheme.shellBackground,
        );
        final roleLabelFg = AppTheme.resolveLightForeground(
          AppTheme.accessibleBlue,
          AppTheme.shellBackground,
          tintAlpha: 0.14,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(roleLabelFg, roleTintBg),
          greaterThanOrEqualTo(4.5),
          reason:
              'Selected _buildRoleChoice label failed SC 1.4.3 on #F2F2F7 modal',
        );

        // All 6 FuelingType colors meet SC 1.4.11 on 16% tinted #F2F2F7 & SC 1.4.3 on 15% tinted #FFFFFF
        for (final type in FuelingType.values) {
          final iconBg = Color.alphaBlend(
            type.color.withValues(alpha: 0.16),
            AppTheme.shellBackground,
          );
          final iconFg = AppTheme.resolveLightForeground(
            type.color,
            AppTheme.shellBackground,
            tintAlpha: 0.16,
            minRatio: 3.0,
          );
          expect(
            AppTheme.contrastRatio(iconFg, iconBg),
            greaterThanOrEqualTo(3.0),
            reason: '$type checkpoint icon failed SC 1.4.11',
          );

          final pillBg = Color.alphaBlend(
            type.color.withValues(alpha: 0.15),
            AppTheme.shellSurface,
          );
          final pillFg = AppTheme.resolveLightForeground(
            type.color,
            AppTheme.shellSurface,
            tintAlpha: 0.15,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(pillFg, pillBg),
            greaterThanOrEqualTo(4.5),
            reason: '$type carbs pill failed SC 1.4.3',
          );
        }

        // CTA & light-map glass tokens
        expect(
          AppTheme.contrastRatio(
            AppTheme.onSurfaceForBackground(AppTheme.trackOrange),
            AppTheme.trackOrange,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleAmber,
            const Color(0xFFFEFEFF),
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.resolveLightStatusTone(
              AppTheme.trackOrange,
              surface: const Color(0xFFFCFCFD),
              isNonText: true,
            ),
            const Color(0xFFFCFCFD),
          ),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.accessibleBlue,
            const Color(0xFFFCFCFD),
          ),
          greaterThanOrEqualTo(4.5),
        );

        // Source-level guards
        final equipment = File(
          'lib/widgets/profile/profile_equipment_section.dart',
        ).readAsStringSync();
        expect(equipment, isNot(contains('color: Color(0xFFAEAEB2)')));
        expect(equipment, isNot(contains('color: Colors.amber')));
        expect(equipment, isNot(contains('activeThumbColor: Colors.amber')));
        expect(
          equipment,
          isNot(contains('style: const TextStyle(color: Color(0xFFEF4444))')),
        );
        expect(equipment, isNot(contains('color: Color(0xFFD97706)')));
        expect(equipment, contains('AppTheme.accessibleBlue'));
        expect(equipment, contains('AppTheme.accessibleAmber'));
        expect(equipment, contains('AppTheme.accessibleGreen'));
        expect(equipment, contains('AppTheme.inputBorderColor'));
        expect(equipment, contains('AppTheme.resolveLightForeground'));

        final fueling = File(
          'lib/screens/nutrition/race_fueling_strategy_screen.dart',
        ).readAsStringSync();
        expect(fueling, isNot(contains('color: Color(0xFFD97706)')));
        expect(fueling, isNot(contains('color: Color(0xFFD93B18)')));
        expect(fueling, isNot(contains('color: Color(0xFF007AFF)')));
        expect(fueling, contains('AppTheme.onSurfaceForBackground'));
        expect(fueling, contains('AppTheme.resolveLightStatusTone'));
        expect(fueling, contains('AppTheme.inputBorderColor'));

        final mapSrc = File(
          'lib/screens/map/map_screen.dart',
        ).readAsStringSync();
        expect(mapSrc, isNot(contains('color: AppTheme.blueAccent,')));
        expect(mapSrc, isNot(contains('color: const Color(0xFFFF5E3A)')));
        expect(mapSrc, contains('AppTheme.accessibleBlue'));
        expect(mapSrc, contains('AppTheme.accessibleAmber'));
        expect(mapSrc, contains('AppTheme.onSurfaceForBackground'));
        expect(mapSrc, contains('AppTheme.inputBorderColor'));
      },
    );
  });

  group('Batch 931 light-surface contrast regression (0396b79a)', () {
    test(
      'GymAnatomyAtlas, Climate Hydration modal, and SocialHub pairings meet WCAG 2.2 AA',
      () {
        const white = AppTheme.shellSurface;
        const grouped = AppTheme.shellBackground;

        // Tab/HUD muted text on #F2F2F7 and 92% white
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, grouped),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.shellMuted,
            Color.alphaBlend(white.withValues(alpha: 0.92), grouped),
          ),
          greaterThanOrEqualTo(4.5),
        );

        // GymAnatomyAtlas readiness/fatigue tones on #FFFFFF and #F2F2F7
        for (final color in const <Color>[
          Color(0xFF34C759),
          Color(0xFFD97706),
          Color(0xFFFF9500),
          Color(0xFFFF9F0A),
          Color(0xFFFF3B30),
          Color(0xFFFF453A),
          Color(0xFFFF5E3A),
        ]) {
          for (final surface in const <Color>[white, grouped]) {
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(color, surface: surface),
                surface,
              ),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(
                  color,
                  surface: surface,
                  isNonText: true,
                ),
                surface,
              ),
              greaterThanOrEqualTo(3.0),
            );
            final tinted = Color.alphaBlend(
              color.withValues(alpha: 0.14),
              surface,
            );
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(
                  color,
                  surface: surface,
                  tintAlpha: 0.14,
                ),
                tinted,
              ),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              AppTheme.contrastRatio(
                AppTheme.accentBorderColor(color, surface: surface),
                surface,
              ),
              greaterThanOrEqualTo(3.0),
            );
          }
        }

        // Atlas legend swatches on #F2F2F7
        for (final swatch in const <Color>[
          Color(0xFF8E8E93),
          Color(0xFFFB923C),
          Color(0xFFEF4444),
          Color(0xFFDC2626),
        ]) {
          expect(
            AppTheme.contrastRatio(
              AppTheme.resolveLightStatusTone(
                swatch,
                surface: grouped,
                isNonText: true,
              ),
              grouped,
            ),
            greaterThanOrEqualTo(3.0),
          );
        }

        // Hydration modal tabs/chips/banner/metrics
        for (final accent in const <Color>[
          Color(0xFF007AFF),
          Color(0xFFB45309),
        ]) {
          final tinted14 = Color.alphaBlend(
            accent.withValues(alpha: 0.14),
            white,
          );
          expect(
            AppTheme.contrastRatio(
              AppTheme.resolveLightForeground(
                accent,
                white,
                tintAlpha: 0.14,
                minRatio: 4.5,
              ),
              tinted14,
            ),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            AppTheme.contrastRatio(
              AppTheme.accentBorderColor(accent, surface: white),
              white,
            ),
            greaterThanOrEqualTo(3.0),
          );
        }
        expect(
          AppTheme.contrastRatio(AppTheme.inputBorderColor, white),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.resolveLightStatusTone(
              const Color(0xFFB45309),
              surface: white,
              tintAlpha: 0.10,
            ),
            Color.alphaBlend(
              const Color(0xFFB45309).withValues(alpha: 0.10),
              white,
            ),
          ),
          greaterThanOrEqualTo(4.5),
        );

        // Hydration metrics & SocialHub inline metrics on #F2F2F7
        for (final metricAccent in const <Color>[
          Color(0xFF007AFF),
          Color(0xFFAF52DE),
          Color(0xFFB45309),
          Color(0xFFF59E0B),
          Color(0xFF38BDF8),
          Color(0xFF22C55E),
          Color(0xFFEF4444),
        ]) {
          expect(
            AppTheme.contrastRatio(
              AppTheme.resolveLightForeground(
                metricAccent,
                grouped,
                minRatio: 4.5,
              ),
              grouped,
            ),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, grouped),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, white),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleGreen, white),
          greaterThanOrEqualTo(4.5),
        );

        // Source-level guards for Batch 931
        final socialSrc = File(
          'lib/screens/social_hub_screen.dart',
        ).readAsStringSync();
        expect(socialSrc, isNot(contains('indicatorColor: _accentBlue')));
        expect(socialSrc, isNot(contains('labelColor: _accentBlue')));
        expect(socialSrc, isNot(contains('_bodyStyle(alpha:')));
        expect(socialSrc, isNot(contains('color: _accentBlue,')));

        final hydrationSrc = File(
          'lib/screens/nutrition/nutrition_command_center_screen.dart',
        ).readAsStringSync();
        expect(hydrationSrc, contains('AppTheme.inputBorderColor'));
        expect(
          hydrationSrc,
          contains(
            'AppTheme.resolveLightForeground(\n              color,\n              AppTheme.shellBackground,',
          ),
        );

        final atlasSrc = File(
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        ).readAsStringSync();
        expect(atlasSrc, isNot(contains('thumbColor: Colors.white')));
        expect(atlasSrc, isNot(contains('color: Color(0xFFFF5E3A)')));
        expect(atlasSrc, isNot(contains('color: AppTheme.greenAccent')));
      },
    );
  });

  group('Batch 932 light-surface contrast regression (30cb4ade)', () {
    test(
      'ProfileZones, ActivityCalendar #E0EFFF _MicroDot, and Settings dialog meet WCAG 2.2 AA',
      () {
        const white = AppTheme.shellSurface;
        const grouped = AppTheme.shellBackground;

        // VO2 pill & inline edit action
        expect(
          AppTheme.contrastRatio(Colors.white, AppTheme.accessibleBlue),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, white),
          greaterThanOrEqualTo(4.5),
        );

        // Status badges on 12%-tinted #FFFFFF
        for (final accent in const <Color>[
          Color(0xFF34C759),
          Color(0xFFF97316),
          Color(0xFFE53935),
          Color(0xFF2563EB),
          Color(0xFF7C3AED),
        ]) {
          final tinted = Color.alphaBlend(
            accent.withValues(alpha: 0.12),
            white,
          );
          expect(
            AppTheme.contrastRatio(
              AppTheme.resolveLightStatusTone(
                accent,
                surface: white,
                tintAlpha: 0.12,
              ),
              tinted,
            ),
            greaterThanOrEqualTo(4.5),
          );
        }

        // Default Z1-Z5 pace/power zone badges & 10%-tinted row labels
        for (final zoneColor in const <Color>[
          Color(0xFF2196F3),
          Color(0xFF4CAF50),
          Color(0xFFFF9800),
          Color(0xFFF44336),
          Color(0xFF9C27B0),
        ]) {
          expect(
            AppTheme.contrastRatio(
              AppTheme.onSurfaceForBackground(zoneColor, minRatio: 4.5),
              zoneColor,
            ),
            greaterThanOrEqualTo(4.5),
          );
          final rowSurface = Color.alphaBlend(
            zoneColor.withValues(alpha: 0.1),
            white,
          );
          expect(
            AppTheme.contrastRatio(
              AppTheme.ensureContrast(
                AppTheme.shellMuted,
                rowSurface,
                minRatio: 4.5,
              ),
              rowSurface,
            ),
            greaterThanOrEqualTo(4.5),
          );
        }

        // 5%-blue FTP/CP callout
        final calloutSurface = Color.alphaBlend(
          Colors.blue.withValues(alpha: 0.05),
          white,
        );
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleBlue, calloutSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(
            AppTheme.ensureContrast(
              AppTheme.shellMuted,
              calloutSurface,
              minRatio: 4.5,
            ),
            calloutSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );

        // ActivityCalendar _MicroDot on selected month day (#E0EFFF) and #F2F2F7
        final selectedSurface = Color.alphaBlend(
          const Color(0xFF007AFF).withValues(alpha: 0.12),
          white,
        );
        final todaySurface = Color.alphaBlend(
          StravaSportPalette.runOrange.withValues(alpha: 0.10),
          white,
        );
        for (final dotColor in const <Color>[
          Color(0xFF34C759),
          StravaSportPalette.runOrange,
          Color(0xFFF59E0B),
          Color(0xFF38BDF8),
        ]) {
          for (final surface in <Color>[
            selectedSurface,
            todaySurface,
            grouped,
          ]) {
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(
                  dotColor,
                  surface: surface,
                  isNonText: true,
                ),
                surface,
              ),
              greaterThanOrEqualTo(3.0),
            );
          }
        }

        // Settings Garmin authorization dialog step 3
        expect(
          AppTheme.contrastRatio(AppTheme.accessibleGreen, white),
          greaterThanOrEqualTo(4.5),
        );

        final settingsSrc = File(
          'lib/screens/profile/settings_screen.dart',
        ).readAsStringSync();
        expect(
          settingsSrc,
          isNot(
            contains(
              'style: const TextStyle(fontSize: 13, color: Colors.green)',
            ),
          ),
        );
        expect(settingsSrc, contains('color: AppTheme.accessibleGreen'));

        final zonesSrc = File(
          'lib/widgets/profile/profile_zones_section.dart',
        ).readAsStringSync();
        expect(zonesSrc, isNot(contains('color: Colors.grey[600]')));
        expect(zonesSrc, isNot(contains('color: Colors.grey,')));

        final calendarSrc = File(
          'lib/widgets/calendar/activity_calendar.dart',
        ).readAsStringSync();
        expect(calendarSrc, contains('surface: cellSurface'));
        expect(calendarSrc, contains('isNonText: true'));
      },
    );
  });

  group('Batch 939 P1 contrast regression (8c404010, 434eb188, 35ec0f34)', () {
    test(
      'Training, SeasonEnd, DailyChallenges, EventHub & post-session story card meet WCAG 2.2 AA',
      () {
        const white = AppTheme.shellSurface;
        const grouped = AppTheme.shellBackground;

        // TrainingScreen & SeasonEndScreen accents over 7%, 8%, 12%, 15% white tints
        for (final accent in const <Color>[
          Color(0xFFFF6B35), // _orange
          Color(0xFF00D1FA), // _cyan
          Color(0xFF44CC88), // _green
          Color(0xFFFF4C4C), // _red
        ]) {
          for (final alpha in const <double>[0.07, 0.08, 0.12, 0.15]) {
            final surface = Color.alphaBlend(
              accent.withValues(alpha: alpha),
              white,
            );
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(
                  accent,
                  surface: white,
                  tintAlpha: alpha,
                ),
                surface,
              ),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              AppTheme.contrastRatio(
                AppTheme.resolveLightStatusTone(
                  accent,
                  surface: white,
                  tintAlpha: alpha,
                  isNonText: true,
                ),
                surface,
              ),
              greaterThanOrEqualTo(3.0),
            );
          }
          expect(
            AppTheme.contrastRatio(
              AppTheme.accentBorderColor(accent, surface: white),
              white,
            ),
            greaterThanOrEqualTo(3.0),
          );
        }

        // DailyChallenges reset timer & EventHub empty state on #F2F2F7
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, grouped),
          greaterThanOrEqualTo(4.5),
        );

        // Source guards for 434eb188, 8c404010, and 35ec0f34
        final storySrc = File(
          'lib/screens/training/training_session_detail_screen.dart',
        ).readAsStringSync();
        expect(storySrc, contains('Widget _buildPostSessionStoryCard() {'));
        final storyStart = storySrc.indexOf(
          'Widget _buildPostSessionStoryCard()',
        );
        final storyBlock = storySrc.substring(storyStart, storyStart + 5000);
        expect(storyBlock, contains('tone: CyraCardTone.light'));
        expect(
          storyBlock,
          isNot(contains('Colors.white.withValues(alpha: 0.72)')),
        );

        final eventHubSrc = File(
          'lib/screens/event_hub_screen.dart',
        ).readAsStringSync();
        expect(eventHubSrc, isNot(contains('color: Colors.white60')));

        final dailySrc = File(
          'lib/screens/game_mode/daily_challenges_screen.dart',
        ).readAsStringSync();
        final resetStart = dailySrc.indexOf('Widget _buildResetInfo');
        final resetBlock = dailySrc.substring(resetStart, resetStart + 1200);
        expect(resetBlock, isNot(contains('0xFF8A9BB5')));
        expect(resetBlock, contains('AppTheme.shellMuted'));

        for (final darkCardPath in const <String>[
          'lib/screens/training/zone_calibration_screen.dart',
          'lib/screens/game_mode/calendar_screen.dart',
          'lib/screens/game_mode/p2p_wager_duels_screen.dart',
          'lib/screens/profile/analytics_dashboard_screen.dart',
          'lib/screens/nutrition/nutrition_command_center_screen.dart',
          'lib/screens/wellness/hrv_breathing_screen.dart',
        ]) {
          expect(
            File(darkCardPath).readAsStringSync(),
            contains('tone: CyraCardTone.dark'),
            reason: '$darkCardPath must opt dark CyraCard into dark tone',
          );
        }

        // Residual Tooltip exclusions (9f47cd10)
        for (final tooltipPath in const <String>[
          'lib/screens/nutrition/nutrition_screen.dart',
          'lib/widgets/whoop/habit_impact_analytics_sheet.dart',
          'lib/widgets/whoop/habit_impact_journal_sheet.dart',
        ]) {
          expect(
            File(tooltipPath).readAsStringSync(),
            contains('excludeFromSemantics: true'),
            reason: '$tooltipPath must suppress duplicate Tooltip semantics',
          );
        }
      },
    );
  });

  group('Batch 940 dark CyraCard & light-scaffold contrast (35ec0f34)', () {
    test(
      'remediated light headers, system health tokens, sponsor locked label, and SC 1.4.11 tracks pass AA',
      () {
        const bg = AppTheme.shellBackground;
        const white = AppTheme.shellSurface;
        const darkCard = AppTheme.cardElevated;

        // 7 #F2F2F7 scaffold headers & system_health_screen.dart tokens
        for (final (name, fg, surface) in const <(String, Color, Color)>[
          ('Scaffold eyebrow blue', AppTheme.accessibleBlue, bg),
          ('Scaffold subtitle muted', AppTheme.shellMuted, bg),
          ('Scaffold heading text', AppTheme.shellText, bg),
          ('System Health green', AppTheme.accessibleGreen, white),
          ('System Health alert red', Color(0xFFB91C1C), white),
          ('System Health blue', AppTheme.accessibleBlue, white),
          ('System Health amber', AppTheme.accessibleAmber, white),
          ('System Health muted', AppTheme.shellMuted, white),
          ('Sponsor LOCKED label', AppTheme.textSecondary, darkCard),
        ]) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name must meet WCAG 2.2 SC 1.4.3 (>= 4.5:1)',
          );
        }

        // SC 1.4.11 non-text tracks/dividers & System Health header icon
        for (final (name, fg, surface) in const <(String, Color, Color)>[
          ('System Health pause icon', AppTheme.shellMuted, bg),
          ('System Health play icon', AppTheme.accessibleAmber, bg),
          ('Dark progressTrack', AppTheme.progressTrack, darkCard),
          ('Dark controlBorder', AppTheme.controlBorder, darkCard),
        ]) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(3.0),
            reason: '$name must meet WCAG 2.2 SC 1.4.11 (>= 3.0:1)',
          );
        }

        // Source guards for light-scaffold headers & SC 1.4.11 tracks
        for (final path in const <String>[
          'lib/screens/game_mode/ai_shadow_duel_screen.dart',
          'lib/screens/game_mode/guild_fortress_screen.dart',
          'lib/screens/game_mode/ekg_guild_raid_screen.dart',
        ]) {
          final src = File(path).readAsStringSync();
          expect(src, contains('color: AppTheme.accessibleBlue'));
          expect(src, contains('color: AppTheme.shellMuted'));
        }

        final sysSrc = File(
          'lib/screens/profile/system_health_screen.dart',
        ).readAsStringSync();
        expect(sysSrc, isNot(contains('CyraCardTone.dark')));
        expect(sysSrc, contains('AppTheme.accessibleGreen'));
        expect(sysSrc, contains('AppTheme.accessibleAmber'));
        expect(sysSrc, contains('AppTheme.accessibleBlue'));
        expect(sysSrc, contains('AppTheme.shellMuted'));
        expect(sysSrc, isNot(contains('Color(0xFF8E8E93)')));

        final sponsorSrc = File(
          'lib/screens/game_mode/sponsor_screen.dart',
        ).readAsStringSync();
        expect(sponsorSrc, isNot(contains('_sub.withValues(alpha: 0.6)')));
        expect(sponsorSrc, contains('AppTheme.textSecondary'));

        final careerSrc = File(
          'lib/screens/game_mode/career_hub_screen.dart',
        ).readAsStringSync();
        expect(
          RegExp(r'tone:\s*CyraCardTone\.dark').allMatches(careerSrc).length,
          greaterThanOrEqualTo(5),
        );
        expect(
          careerSrc,
          isNot(contains('Colors.white.withValues(alpha: 0.5)')),
        );
        expect(
          careerSrc,
          isNot(contains('AppTheme.shellText.withValues(alpha: 0.9)')),
        );

        expect(
          File(
            'lib/screens/training/chronic_load_screen.dart',
          ).readAsStringSync(),
          contains('inactiveColor: AppTheme.progressTrack'),
        );
        expect(
          File(
            'lib/screens/game_mode/ai_shadow_duel_screen.dart',
          ).readAsStringSync(),
          contains('inactiveColor: AppTheme.progressTrack'),
        );
        expect(
          File(
            'lib/screens/game_mode/guild_fortress_screen.dart',
          ).readAsStringSync(),
          contains('Divider(color: AppTheme.controlBorder'),
        );
        expect(
          File(
            'lib/screens/game_mode/ekg_guild_raid_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.progressTrack'),
        );
        expect(
          File(
            'lib/screens/game_mode/meet_lobby_screen.dart',
          ).readAsStringSync(),
          contains(': AppTheme.controlBorder'),
        );
      },
    );
  });

  group(
    'Batch 941 Game Mode & light-surface contrast (7da8154a, c7412244)',
    () {
      test('all remediated tokens meet WCAG 2.2 SC 1.4.3 / SC 1.4.11 AA', () {
        const white = AppTheme.shellSurface;
        const bg = AppTheme.shellBackground;
        const iceBg = Color(0xFFEAFBFF);
        const quickTakeBg = Color(0xFFFCF4EB);
        const proTipBg = Color(0xFFDFE8F8);
        final coralBadgeBg = Color.alphaBlend(
          const Color(0xFFFF7A45).withValues(alpha: 0.12),
          iceBg,
        );
        final cyanBadgeBg = Color.alphaBlend(
          const Color(0xFF00A7C2).withValues(alpha: 0.12),
          iceBg,
        );
        final coralTone = AppTheme.resolveLightStatusTone(
          const Color(0xFFFF7A45),
          surface: bg,
          tintAlpha: 0.12,
        );
        final orangeTone = AppTheme.resolveLightStatusTone(
          const Color(0xFFFF5E3A),
          surface: bg,
          tintAlpha: 0.08,
        );
        final redPinTone = AppTheme.resolveLightStatusTone(
          const Color(0xFFE53935),
          surface: white,
        );
        final recTone = AppTheme.resolveLightStatusTone(
          const Color(0xFFEE6C4D),
          surface: white,
          tintAlpha: 0.14,
        );
        final recPillBg = Color.alphaBlend(
          const Color(0xFFEE6C4D).withValues(alpha: 0.14),
          white,
        );
        final deleteTone = AppTheme.resolveLightStatusTone(
          Colors.red,
          surface: white,
        );

        final textPairings = <(String, Color, Color)>[
          ('Game Mode cyan on white', AppTheme.accessibleCyan, white),
          ('Game Mode cyan on bg', AppTheme.accessibleCyan, bg),
          (
            'Game Mode cyan on @0.12 white',
            AppTheme.accessibleCyan,
            Color.alphaBlend(
              AppTheme.accessibleCyan.withValues(alpha: 0.12),
              white,
            ),
          ),
          (
            'Game Mode cyan on @0.08 bg',
            AppTheme.accessibleCyan,
            Color.alphaBlend(
              AppTheme.accessibleCyan.withValues(alpha: 0.08),
              bg,
            ),
          ),
          ('Game Mode amber on white', AppTheme.accessibleAmber, white),
          (
            'Game Mode amber on @0.12 white',
            AppTheme.accessibleAmber,
            Color.alphaBlend(
              AppTheme.accessibleAmber.withValues(alpha: 0.12),
              white,
            ),
          ),
          ('Insights cyan on ice', AppTheme.accessibleCyan, iceBg),
          ('Insights cyan badge', AppTheme.accessibleCyan, cyanBadgeBg),
          ('Insights coral badge', coralTone, coralBadgeBg),
          ('Insights coral on ice', coralTone, iceBg),
          ('Onboarding blue on bg', AppTheme.accessibleBlue, bg),
          ('Onboarding blue on white', AppTheme.accessibleBlue, white),
          ('Onboarding orange on bg', orangeTone, bg),
          ('Map pin red on white', redPinTone, white),
          ('Nutrition tips blue on pro tip', AppTheme.accessibleBlue, proTipBg),
          ('Nutrition tips blue on bg', AppTheme.accessibleBlue, bg),
          ('Nutrition quick take amber', AppTheme.accessibleAmber, quickTakeBg),
          ('Recommendation coral on pill', recTone, recPillBg),
          ('Event hub meet title', AppTheme.shellText, white),
          ('Event hub date', AppTheme.shellMuted, white),
          ('Training graphs axis', AppTheme.shellMuted, white),
          ('PB discipline blue', AppTheme.accessibleBlue, white),
          ('PB delete red', deleteTone, white),
        ];
        for (final (name, fg, surface) in textPairings) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name failed WCAG 2.2 SC 1.4.3 (>= 4.5:1)',
          );
        }

        // Source guards for 7da8154a
        for (final path in const <String>[
          'lib/screens/game_mode/currency_vault_screen.dart',
          'lib/screens/game_mode/diamond_league_screen.dart',
          'lib/screens/game_mode/decathlon_hub_screen.dart',
        ]) {
          final src = File(path).readAsStringSync();
          expect(src, isNot(contains('Color(0xFF0284C7)')));
          expect(src, isNot(contains('Color(0xFFB45309)')));
          expect(src, contains('AppTheme.accessibleCyan'));
          expect(src, contains('AppTheme.accessibleAmber'));
        }

        // Source guards for c7412244
        final insightsSrc = File(
          'lib/screens/training/training_plan_insights_part.dart',
        ).readAsStringSync();
        expect(insightsSrc, contains('AppTheme.accessibleCyan'));
        expect(insightsSrc, isNot(contains('color: Color(0xFF00A7C2)')));
        expect(insightsSrc, isNot(contains('color: Color(0xFFFF7A45)')));

        final onboardingSrc = File(
          'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
        ).readAsStringSync();
        expect(onboardingSrc, isNot(contains('color: _appleBlue')));
        expect(onboardingSrc, contains('AppTheme.accessibleBlue'));

        final eventHubSrc = File(
          'lib/screens/event_hub_screen.dart',
        ).readAsStringSync();
        expect(
          eventHubSrc,
          isNot(contains('AppTheme.shellMuted.withValues(alpha: 0.7)')),
        );

        final tipsSrc = File(
          'lib/screens/nutrition/nutrition_tips_screen.dart',
        ).readAsStringSync();
        expect(tipsSrc, contains('AppTheme.accessibleAmber'));
        expect(tipsSrc, contains('AppTheme.accessibleBlue'));
        expect(tipsSrc, isNot(contains('color: Colors.blue,')));

        final graphsSrc = File(
          'lib/widgets/training_graphs.dart',
        ).readAsStringSync();
        expect(graphsSrc, isNot(contains('color: Colors.grey[500]')));
        expect(graphsSrc, contains('AppTheme.shellMuted'));

        final pbSrc = File(
          'lib/widgets/personal_bests/personal_bests_progression_hub.dart',
        ).readAsStringSync();
        expect(pbSrc, contains('AppTheme.accessibleBlue'));
        expect(pbSrc, isNot(contains('color: Colors.red')));
      });
    },
  );

  group('Batch 943 light section scaffold contrast (186b6506)', () {
    test(
      'AppTheme.accessibleRed and all 9 light-scaffold screens meet WCAG 2.2 AA',
      () {
        const bg = AppTheme.shellBackground;
        const white = AppTheme.shellSurface;

        for (final (name, fg, surface) in const <(String, Color, Color)>[
          ('accessibleRed on bg', AppTheme.accessibleRed, bg),
          ('accessibleRed on white', AppTheme.accessibleRed, white),
          ('accessibleBlue on bg', AppTheme.accessibleBlue, bg),
          ('accessibleCyan on bg', AppTheme.accessibleCyan, bg),
          ('accessibleAmber on bg', AppTheme.accessibleAmber, bg),
          ('shellMuted on bg', AppTheme.shellMuted, bg),
          ('shellText on bg', AppTheme.shellText, bg),
          ('white on accessibleRed', Colors.white, AppTheme.accessibleRed),
          ('white on accessibleCyan', Colors.white, AppTheme.accessibleCyan),
          ('white on accessibleAmber', Colors.white, AppTheme.accessibleAmber),
          ('white on accessibleBlue', Colors.white, AppTheme.accessibleBlue),
        ]) {
          expect(
            AppTheme.contrastRatio(fg, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name failed WCAG 2.2 SC 1.4.3 (>= 4.5:1)',
          );
        }

        expect(
          AppTheme.contrastRatio(AppTheme.controlBorder, bg),
          greaterThanOrEqualTo(3.0),
        );

        final hrvSrc = File(
          'lib/screens/wellness/hrv_breathing_screen.dart',
        ).readAsStringSync();
        expect(hrvSrc, contains('color: AppTheme.accessibleCyan'));
        expect(hrvSrc, contains('color: AppTheme.shellMuted'));
        expect(hrvSrc, contains('foregroundColor: AppTheme.accessibleCyan'));
        expect(
          hrvSrc,
          isNot(contains('side: const BorderSide(color: _neonCyan')),
        );

        final wagerSrc = File(
          'lib/screens/game_mode/p2p_wager_duels_screen.dart',
        ).readAsStringSync();
        expect(wagerSrc, contains('color: AppTheme.accessibleBlue'));
        expect(wagerSrc, contains('color: AppTheme.accessibleRed'));
        expect(wagerSrc, contains('color: AppTheme.shellText'));
        expect(
          wagerSrc,
          isNot(
            contains(
              "ANTI-CHEAT TELEMETRY AUDIT'.tr(),\n          style: const TextStyle(\n            color: _neonRed",
            ),
          ),
        );

        final zoneSrc = File(
          'lib/screens/training/zone_calibration_screen.dart',
        ).readAsStringSync();
        expect(zoneSrc, contains('indicatorColor: AppTheme.accessibleBlue'));
        expect(zoneSrc, contains('selectedColor: AppTheme.accessibleBlue'));
        expect(zoneSrc, contains('AppTheme.controlBorder'));
        expect(zoneSrc, contains('AppTheme.resolveLightForeground('));
        expect(zoneSrc, isNot(contains('indicatorColor: _neonCyan')));
        expect(zoneSrc, isNot(contains('_getMetricColor')));

        expect(
          File(
            'lib/screens/training/cardio_drift_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.accessibleCyan'),
        );
        expect(
          File(
            'lib/screens/training/supercompensation_taper_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.accessibleAmber'),
        );
        expect(
          File(
            'lib/screens/social/weekly_aura_share_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.accessibleBlue'),
        );
        final analyticsSrc = File(
          'lib/screens/profile/analytics_dashboard_screen.dart',
        ).readAsStringSync();
        expect(analyticsSrc, contains('AppTheme.accessibleAmber'));
        expect(analyticsSrc, contains('AppTheme.accessibleBlue'));
        expect(
          File(
            'lib/screens/training/sports_intelligence_reports_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.accessibleBlue'),
        );
        expect(
          File(
            'lib/screens/training/chronic_load_screen.dart',
          ).readAsStringSync(),
          contains('color: AppTheme.accessibleBlue'),
        );
      },
    );
  });
}
