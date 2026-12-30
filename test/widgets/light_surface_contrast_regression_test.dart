import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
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
}
