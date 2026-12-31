import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/cyra_switch.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _linearize(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color color) {
  return 0.2126 * _linearize(color.r) +
      0.7152 * _linearize(color.g) +
      0.0722 * _linearize(color.b);
}

Color _compositeOver(Color fg, Color bg) {
  final a = fg.a;
  return Color.from(
    alpha: 1.0,
    red: fg.r * a + bg.r * (1.0 - a),
    green: fg.g * a + bg.g * (1.0 - a),
    blue: fg.b * a + bg.b * (1.0 - a),
  );
}

double _contrastRatio(Color fg, Color bg) {
  final blended = fg.a < 1.0 ? _compositeOver(fg, bg) : fg;
  final l1 = _luminance(blended);
  final l2 = _luminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  const surfaces = <Color>[
    Color(0xFF000000),
    Color(0xFF0A0B0E),
    Color(0xFF1E232E),
    Color(0xFFE5E5EA),
    Color(0xFFF2F2F7),
    Color(0xFFFFFFFF),
  ];

  void expectMinContrast(Color fg, String label) {
    for (final surface in surfaces) {
      final ratio = _contrastRatio(fg, surface);
      expect(
        ratio,
        greaterThanOrEqualTo(3.0),
        reason: '$label on $surface had contrast ${ratio.toStringAsFixed(2)}:1',
      );
    }
  }

  test(
    'AppTheme focus colors meet >=3:1 contrast on light and dark surfaces',
    () {
      final theme = AppTheme.getTheme();
      const focused = <WidgetState>{WidgetState.focused};

      expectMinContrast(theme.focusColor, 'ThemeData.focusColor');
      expectMinContrast(
        theme.sliderTheme.overlayColor!,
        'SliderThemeData.overlayColor',
      );
      expectMinContrast(
        theme.outlinedButtonTheme.style!.side!.resolve(focused)!.color,
        'OutlinedButton focused side',
      );
      expectMinContrast(
        theme.textButtonTheme.style!.side!.resolve(focused)!.color,
        'TextButton focused side',
      );
      expectMinContrast(
        theme.iconButtonTheme.style!.side!.resolve(focused)!.color,
        'IconButton focused side',
      );
      expectMinContrast(
        theme.switchTheme.trackOutlineColor!.resolve(focused)!,
        'Switch focused trackOutlineColor',
      );

      final elevatedShape = theme.elevatedButtonTheme.style!.shape!.resolve(
        focused,
      );
      final filledShape = theme.filledButtonTheme.style!.shape!.resolve(
        focused,
      );
      expect(elevatedShape, isA<RoundedRectangleBorder>());
      expect(filledShape, isA<RoundedRectangleBorder>());
      expect(elevatedShape, isNot(equals(const RoundedRectangleBorder())));
      expect(
        theme.elevatedButtonTheme.style!.side!.resolve(focused),
        BorderSide.none,
      );
      expect(
        theme.filledButtonTheme.style!.side!.resolve(focused),
        BorderSide.none,
      );
    },
  );

  testWidgets('CyraSwitch focusColor meets >=3:1 on light and dark surfaces', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(),
        home: const Scaffold(body: CyraSwitch(value: true, onChanged: null)),
      ),
    );
    final cupertinoSwitch = tester.widget<CupertinoSwitch>(
      find.byType(CupertinoSwitch),
    );
    expectMinContrast(cupertinoSwitch.focusColor!, 'CyraSwitch.focusColor');
  });

  testWidgets('CyraSwitch exposes semanticLabel and toggled state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: Scaffold(
            body: CyraSwitch(
              value: true,
              semanticLabel: 'Reduce motion',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(CyraSwitch));
      expect(node.label, contains('Reduce motion'));
      expect(node.flagsCollection.isToggled, Tristate.isTrue);
    } finally {
      handle.dispose();
    }
  });

  test(
    'SC 1.4.11 non-text contrast tokens meet >=3:1 across canonical surfaces',
    () {
      const lightSurfaces = <String, Color>{
        '#FFFFFF': Color(0xFFFFFFFF),
        '#F2F2F7': Color(0xFFF2F2F7),
      };
      const darkSurfaces = <String, Color>{
        '#0A0B0E': Color(0xFF0A0B0E),
        '#0C0C0E': Color(0xFF0C0C0E),
        '#0F172A': Color(0xFF0F172A),
        '#141416': Color(0xFF141416),
        '#1C1C1E': Color(0xFF1C1C1E),
      };
      for (final entry in lightSurfaces.entries) {
        expect(
          _contrastRatio(AppTheme.inputBorderColor, entry.value),
          greaterThanOrEqualTo(3.0),
          reason: 'AppTheme.inputBorderColor on ${entry.key}',
        );
        expect(
          _contrastRatio(AppTheme.outlinedButtonBorderColor, entry.value),
          greaterThanOrEqualTo(3.0),
          reason: 'AppTheme.outlinedButtonBorderColor on ${entry.key}',
        );
        expect(
          _contrastRatio(AppTheme.progressTrackColor, entry.value),
          greaterThanOrEqualTo(3.0),
          reason: 'AppTheme.progressTrackColor on ${entry.key}',
        );
      }
      for (final entry in darkSurfaces.entries) {
        expect(
          _contrastRatio(AppTheme.controlBorder, entry.value),
          greaterThanOrEqualTo(3.0),
          reason: 'AppTheme.controlBorder on ${entry.key}',
        );
        expect(
          _contrastRatio(AppTheme.progressTrack, entry.value),
          greaterThanOrEqualTo(3.0),
          reason: 'AppTheme.progressTrack on ${entry.key}',
        );
      }
      // Verify focusableBorderSide preserves AppTheme.focusRingColor when focused.
      final side = AppTheme.focusableBorderSide(AppTheme.controlBorder);
      expect(
        side.resolve(<WidgetState>{WidgetState.focused}).color,
        AppTheme.focusRingColor,
      );
      expect(side.resolve(<WidgetState>{WidgetState.focused}).width, 2.5);
      expect(side.resolve(<WidgetState>{}).color, AppTheme.controlBorder);
    },
  );

  group(
    'FocusPreservingButtonStyle extension & AppTheme helpers (4409ba36)',
    () {
      const focused = <WidgetState>{WidgetState.focused};
      const resting = <WidgetState>{};
      const disabled = <WidgetState>{WidgetState.disabled};

      test(
        'withDualContrastFocus preserves resting shapes and upgrades focus',
        () {
          const rounded = RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            side: BorderSide(color: Color(0xFF334155), width: 1.5),
          );
          final roundedStyle = ElevatedButton.styleFrom(
            shape: rounded,
          ).withDualContrastFocus();
          expect(roundedStyle.shape!.resolve(resting), equals(rounded));
          final focusedRounded = roundedStyle.shape!.resolve(focused);
          expect(focusedRounded, isA<RoundedRectangleBorder>());
          expect(
            (focusedRounded! as RoundedRectangleBorder).borderRadius,
            BorderRadius.circular(14),
          );
          expect(focusedRounded, isNot(equals(rounded)));

          final stadiumStyle = FilledButton.styleFrom(
            shape: const StadiumBorder(),
          ).withDualContrastFocus();
          expect(stadiumStyle.shape!.resolve(resting), isA<StadiumBorder>());
          expect(
            (stadiumStyle.shape!.resolve(focused)! as RoundedRectangleBorder)
                .borderRadius,
            BorderRadius.circular(9999),
          );

          final circleStyle = ElevatedButton.styleFrom(
            shape: const CircleBorder(),
          ).withDualContrastFocus();
          expect(circleStyle.shape!.resolve(resting), isA<CircleBorder>());
          expect(
            (circleStyle.shape!.resolve(focused)! as RoundedRectangleBorder)
                .borderRadius,
            BorderRadius.circular(9999),
          );
        },
      );

      test('withFocusRingSide preserves resting & disabled sides', () {
        const restingSide = BorderSide(color: Color(0xFF475569), width: 1.0);
        final style = OutlinedButton.styleFrom(
          side: restingSide,
        ).withFocusRingSide(focusedWidth: 2.0);
        expect(style.side!.resolve(resting), restingSide);
        expect(style.side!.resolve(disabled), restingSide);
        final focusedSide = style.side!.resolve(focused)!;
        expect(focusedSide.color, AppTheme.focusRingColor);
        expect(focusedSide.width, 2.0);
      });

      test(
        'elevatedButtonStyleFor and filledButtonStyleFor keep focus rings',
        () {
          const customShape = RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          );
          const customSide = BorderSide(color: Color(0xFF64748B), width: 1.2);

          for (final style in <ButtonStyle>[
            AppTheme.elevatedButtonStyleFor(
              AppTheme.accessibleBlue,
              shape: customShape,
              side: customSide,
            ),
            AppTheme.filledButtonStyleFor(
              AppTheme.accessibleGreen,
              shape: customShape,
              side: customSide,
            ),
          ]) {
            expect(style.shape!.resolve(resting), equals(customShape));
            final focusedShape = style.shape!.resolve(focused)!;
            expect(focusedShape, isNot(equals(customShape)));
            expect(
              (focusedShape as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(16),
            );
            expect(style.side!.resolve(resting), customSide);
            expect(
              style.side!.resolve(focused)!.color,
              AppTheme.focusRingColor,
            );
            expect(style.side!.resolve(focused)!.width, 2.5);
          }

          // Null shape/side stay null so base ThemeData resolvers remain intact.
          final plain = AppTheme.elevatedButtonStyleFor(
            AppTheme.accessibleBlue,
          );
          expect(plain.shape, isNull);
          expect(plain.side, isNull);
        },
      );
    },
  );
}
