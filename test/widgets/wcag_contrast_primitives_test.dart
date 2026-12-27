import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/cyra_badge.dart';
import 'package:athletics_app/widgets/cyra/cyra_card.dart';
import 'package:athletics_app/widgets/cyra/cyra_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppTheme.ensureContrast enforces WCAG 4.5:1 across bright accents', () {
    const accents = <Color>[
      Color(0xFF007AFF),
      Color(0xFF34C759),
      Color(0xFFFF9500),
      Color(0xFF5AC8FA),
      Color(0xFFFFD60A),
      Color(0xFFFF3B30),
    ];
    for (final accent in accents) {
      final adjustedLight = AppTheme.ensureContrast(
        accent,
        Colors.white,
        minRatio: 4.5,
      );
      expect(
        AppTheme.contrastRatio(adjustedLight, Colors.white),
        greaterThanOrEqualTo(4.5),
        reason: 'Light-surface contrast failed for $accent -> $adjustedLight',
      );

      final adjustedDark = AppTheme.ensureContrast(
        accent,
        const Color(0xFF1C1C1E),
        minRatio: 4.5,
      );
      expect(
        AppTheme.contrastRatio(adjustedDark, const Color(0xFF1C1C1E)),
        greaterThanOrEqualTo(4.5),
        reason: 'Dark-surface contrast failed for $accent -> $adjustedDark',
      );
    }

    expect(
      AppTheme.contrastRatio(AppTheme.accessibleBlue, Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(AppTheme.accessibleBlue, AppTheme.shellBackground),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets(
    'CyraBadge maintains >= 4.5:1 foreground contrast on all variants',
    (tester) async {
      for (final variant in CyraBadgeVariant.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.white,
              body: Center(
                child: CyraBadge(
                  label: 'Recovery',
                  accent: const Color(0xFF34C759),
                  variant: variant,
                ),
              ),
            ),
          ),
        );

        final textWidget = tester.widget<Text>(find.text('RECOVERY'));
        final fg = textWidget.style!.color!;
        final container = tester.widget<Container>(
          find.byType(Container).first,
        );
        final dec = container.decoration! as BoxDecoration;
        final bg = Color.alphaBlend(
          dec.color ?? Colors.transparent,
          Colors.white,
        );
        expect(
          AppTheme.contrastRatio(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'CyraBadge($variant) fg=$fg bg=$bg contrast < 4.5',
        );
      }
    },
  );

  testWidgets(
    'CyraTextField enforces >= 4.5:1 focused label contrast on custom mid-luminance accent',
    (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.white,
            body: CyraTextField(
              labelText: 'Pace',
              accent: const Color(0xFF007AFF),
              focusNode: focusNode,
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField));
      final focusedColor = textField.decoration!.labelStyle!.color!;
      expect(
        AppTheme.contrastRatio(focusedColor, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets(
    'Batch 606: solid #007AFF badge, subtle border, interactive CyraCard, and AppTheme defaults meet WCAG contrast',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Column(
              children: [
                const CyraBadge(
                  label: 'New',
                  accent: Color(0xFF007AFF),
                  variant: CyraBadgeVariant.solid,
                ),
                const CyraBadge(
                  label: 'Soft',
                  accent: Color(0xFF34C759),
                  variant: CyraBadgeVariant.subtle,
                ),
                CyraCard(onTap: () {}, child: const Text('Tap card')),
              ],
            ),
          ),
        ),
      );

      final newText = tester.widget<Text>(find.text('NEW'));
      final solidBadgeContainer = tester.widget<Container>(
        find
            .ancestor(of: find.text('NEW'), matching: find.byType(Container))
            .first,
      );
      final solidBg = (solidBadgeContainer.decoration! as BoxDecoration).color!;
      expect(
        AppTheme.contrastRatio(newText.style!.color!, solidBg),
        greaterThanOrEqualTo(4.5),
      );

      final subtleContainer = tester.widget<Container>(
        find
            .ancestor(of: find.text('SOFT'), matching: find.byType(Container))
            .first,
      );
      final subtleBorder =
          ((subtleContainer.decoration! as BoxDecoration).border! as Border)
              .top
              .color;
      expect(
        AppTheme.contrastRatio(subtleBorder, Colors.white),
        greaterThanOrEqualTo(3.0),
      );

      final cardContainer = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Tap card'),
              matching: find.byType(Container),
            )
            .first,
      );
      final cardBorder =
          ((cardContainer.decoration! as BoxDecoration).border! as Border)
              .top
              .color;
      expect(
        AppTheme.contrastRatio(cardBorder, Colors.white),
        greaterThanOrEqualTo(3.0),
      );

      final theme = AppTheme.getTheme();
      expect(
        AppTheme.contrastRatio(Colors.white, theme.chipTheme.selectedColor!),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppTheme.contrastRatio(AppTheme.sliderTrackBorderColor, Colors.white),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(
          theme.sliderTheme.activeTrackColor!,
          theme.sliderTheme.inactiveTrackColor!,
        ),
        greaterThanOrEqualTo(4.5),
      );
    },
  );
}
