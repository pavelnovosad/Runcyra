import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/cyra_grouped_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppTheme slider & progress tracks satisfy WCAG 2.2 SC 1.4.11', () {
    final theme = AppTheme.getTheme();
    final active = theme.sliderTheme.activeTrackColor!;
    final inactive = theme.sliderTheme.inactiveTrackColor!;
    final border = AppTheme.sliderTrackBorderColor;

    expect(AppTheme.contrastRatio(active, inactive), greaterThanOrEqualTo(4.5));
    expect(
      AppTheme.contrastRatio(border, AppTheme.shellBackground),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(border, Colors.white),
      greaterThanOrEqualTo(3.0),
    );
    final progressActive = theme.progressIndicatorTheme.color!;
    final linearTrack = theme.progressIndicatorTheme.linearTrackColor!;
    final circularTrack = theme.progressIndicatorTheme.circularTrackColor!;

    expect(
      AppTheme.contrastRatio(progressActive, linearTrack),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(linearTrack, Colors.white),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(linearTrack, AppTheme.shellBackground),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(progressActive, circularTrack),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(circularTrack, Colors.white),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(circularTrack, AppTheme.shellBackground),
      greaterThanOrEqualTo(3.0),
    );
    expect(theme.sliderTheme.trackShape, isNotNull);
  });

  test('SettingsScreen updated semantic colors satisfy WCAG 2.2 AA', () {
    expect(
      AppTheme.contrastRatio(Colors.white, AppTheme.accessibleGreen),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(Colors.white, const Color(0xFFB91C1C)),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(Colors.white, const Color(0xFF475569)),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(const Color(0xFFB45309), Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    for (final tierColor in const [
      Color(0xFFA16207),
      Color(0xFF0E7490),
      Color(0xFFBE185D),
    ]) {
      expect(
        AppTheme.contrastRatio(tierColor, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppTheme.contrastRatio(
          AppTheme.ensureContrast(
            tierColor,
            AppTheme.shellBackground,
            minRatio: 4.5,
          ),
          AppTheme.shellBackground,
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('CyraGroupedIcon enforces >=4.5:1 contrast on pastel badges', (
    tester,
  ) async {
    const pastelGreen = Color(0xFF34C759);
    const pastelCyan = Color(0xFF5AC8FA);
    const pastelGold = Color(0xFFFFD700);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              CyraGroupedIcon(icon: Icons.check, backgroundColor: pastelGreen),
              CyraGroupedIcon(
                icon: Icons.workspace_premium,
                backgroundColor: pastelCyan,
              ),
              CyraGroupedIcon(icon: Icons.diamond, backgroundColor: pastelGold),
            ],
          ),
        ),
      ),
    );

    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons.length, 3);
    expect(
      AppTheme.contrastRatio(icons[0].color!, pastelGreen),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(icons[1].color!, pastelCyan),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(icons[2].color!, pastelGold),
      greaterThanOrEqualTo(4.5),
    );
  });
}
