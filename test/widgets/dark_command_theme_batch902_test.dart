import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 902 (5deb8530): darkCommandTheme & dark modal auto-scoping', () {
    testWidgets('darkCommandTheme defines high-contrast textButtonTheme', (
      tester,
    ) async {
      late Color fg;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getTheme(),
          home: Builder(
            builder: (context) {
              final darkTheme = AppTheme.darkCommandTheme(context);
              fg = darkTheme.textButtonTheme.style!.foregroundColor!.resolve(
                const <WidgetState>{},
              )!;
              return Theme(
                data: darkTheme,
                child: const Scaffold(body: SizedBox.shrink()),
              );
            },
          ),
        ),
      );

      expect(fg, AppTheme.strainCyan);
      expect(
        AppTheme.contrastRatio(fg, const Color(0xFF1C1C1E)),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppTheme.contrastRatio(fg, Colors.black),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppTheme.contrastRatio(fg, const Color(0xFF021529)),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets(
      'showCyraModalBottomSheet auto-applies darkCommandTheme for opaque dark sheets only',
      (tester) async {
        Color? darkSheetFill;
        Color? darkSheetFg;
        Color? lightSheetFill;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        showCyraModalBottomSheet<void>(
                          context: context,
                          semanticLabel: 'Dark sheet',
                          backgroundColor: const Color(0xFF1C1C1E),
                          builder: (ctx) {
                            final style = Theme.of(ctx).filledButtonTheme.style;
                            darkSheetFill = style?.backgroundColor?.resolve(
                              const <WidgetState>{},
                            );
                            darkSheetFg = style?.foregroundColor?.resolve(
                              const <WidgetState>{},
                            );
                            return const SizedBox(height: 100);
                          },
                        );
                      },
                      child: const Text('Open dark'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        showCyraModalBottomSheet<void>(
                          context: context,
                          semanticLabel: 'Light sheet',
                          backgroundColor: Colors.white,
                          builder: (ctx) {
                            final style = Theme.of(ctx).filledButtonTheme.style;
                            lightSheetFill = style?.backgroundColor?.resolve(
                              const <WidgetState>{},
                            );
                            return const SizedBox(height: 100);
                          },
                        );
                      },
                      child: const Text('Open light'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open dark'));
        await tester.pumpAndSettle();
        expect(darkSheetFill, AppTheme.strainCyan);
        expect(
          AppTheme.contrastRatio(darkSheetFill!, const Color(0xFF1C1C1E)),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          AppTheme.contrastRatio(darkSheetFg!, darkSheetFill!),
          greaterThanOrEqualTo(4.5),
        );

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open light'));
        await tester.pumpAndSettle();
        expect(lightSheetFill, const Color(0xFF005FC6));
      },
    );
  });
}
