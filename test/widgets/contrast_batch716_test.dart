import 'dart:io';

import 'package:athletics_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AppTheme.ensureContrastOnTint achieves >= 4.5:1 against true alphaBlend background',
    () {
      const surfaces = [Colors.white, AppTheme.shellBackground];
      const tints = [
        Color(0xFFA16207), // Pro
        Color(0xFF0E7490), // Elite
        Color(0xFFBE185D), // Plus
        AppTheme.shellMuted, // Free
        Color(0xFFFF9F0A), // Demo live badge
        Color(0xFFFF3E55), // Live badge
        Color(0xFFFF5A36), // Active work step
        Color(0xFFD9381E), // Cheer fire
        Color(0xFFB45309), // Cheer lightning
      ];

      for (final surface in surfaces) {
        for (final tint in tints) {
          final composited = Color.alphaBlend(
            tint.withValues(alpha: 0.15),
            surface,
          );
          final fg = AppTheme.ensureContrastOnTint(
            tint,
            tint,
            surface,
            alpha: 0.15,
            minRatio: 4.5,
          );
          expect(
            AppTheme.contrastRatio(fg, composited),
            greaterThanOrEqualTo(4.5),
            reason:
                'fg=$fg on composited=$composited (tint=$tint, bg=$surface)',
          );
        }
      }
    },
  );

  test(
    'Batch 716 semantic palettes pass WCAG 2.2 SC 1.4.3 (>=4.5:1) on white and shellBackground',
    () {
      const onWhiteColors = [
        AppTheme.accessibleBlue,
        AppTheme.accessibleGreen,
        Color(0xFFB45309),
        Color(0xFF475569),
        Color(0xFFB91C1C),
        Color(0xFFC93B1A),
        Color(0xFF52525B),
      ];
      for (final color in onWhiteColors) {
        expect(
          AppTheme.contrastRatio(color, Colors.white),
          greaterThanOrEqualTo(4.5),
          reason: '$color vs white',
        );
        expect(
          AppTheme.contrastRatio(Colors.white, color),
          greaterThanOrEqualTo(4.5),
          reason: 'white vs $color',
        );
      }

      // TrainingPlanScreen button colors adjusted via AppTheme.ensureContrast
      for (final rawColor in const [
        Color(0xFF8D99AE), // rest/recovery
        Color(0xFF2A9D8F), // easyRun
        Color(0xFFF4A261), // tempoRun
        Color(0xFFE76F51), // intervals
      ]) {
        final adjusted = AppTheme.ensureContrast(
          rawColor,
          Colors.white,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(Colors.white, adjusted),
          greaterThanOrEqualTo(4.5),
          reason: 'white on adjusted $rawColor -> $adjusted',
        );
      }
    },
  );

  test(
    'SettingsScreen and all 8 remediated screens adopt Batch 716 helpers',
    () {
      expect(
        File('lib/screens/profile/settings_screen.dart').readAsStringSync(),
        contains('AppTheme.ensureContrastOnTint('),
      );
      expect(
        File(
          'lib/screens/training/live_spectator_screen.dart',
        ).readAsStringSync(),
        contains('AppTheme.ensureContrastOnTint('),
      );
      expect(
        File('lib/widgets/live/live_telemetry_hud.dart').readAsStringSync(),
        contains('AppTheme.ensureContrastOnTint('),
      );
      expect(
        File('lib/widgets/live/live_cheer_bar.dart').readAsStringSync(),
        contains('AppTheme.ensureContrastOnTint('),
      );
      expect(
        File('lib/widgets/premium/pro_paywall_sheet.dart').readAsStringSync(),
        isNot(contains('Colors.orangeAccent')),
      );
      expect(
        File(
          'lib/widgets/auth/apple_google_sign_in_card.dart',
        ).readAsStringSync(),
        contains('AppTheme.accessibleGreen'),
      );
      expect(
        File('lib/screens/profile/data_privacy_screen.dart').readAsStringSync(),
        contains('_restoreGreen = AppTheme.accessibleGreen'),
      );
      expect(
        File(
          'lib/screens/training/race_predictor_screen.dart',
        ).readAsStringSync(),
        contains('_accentBlue = AppTheme.accessibleBlue'),
      );
      expect(
        File(
          'lib/screens/training/ai_coach_chat_screen.dart',
        ).readAsStringSync(),
        contains('selectedColor: AppTheme.accessibleBlue'),
      );
      expect(
        File(
          'lib/screens/training/training_plan_screen.dart',
        ).readAsStringSync(),
        contains('backgroundColor: AppTheme.ensureContrast('),
      );
    },
  );
}
