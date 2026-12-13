import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/cyra/cyra.dart';

void main() {
  group('Cyra Apple HIG & Design Engineering Tests', () {
    testWidgets(
      'CyraButton respects Apple HIG touch target >= 44pt and scale feedback',
      (WidgetTester tester) async {
        bool pressed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraButton(
                  label: 'Start Sprint',
                  variant: CyraButtonVariant.secondary,
                  onPressed: () => pressed = true,
                ),
              ),
            ),
          ),
        );

        // Verify minimum touch target constraints >= 44x44 pt
        final Finder buttonFinder = find.byType(CyraButton);
        expect(buttonFinder, findsOneWidget);
        final Size size = tester.getSize(buttonFinder);
        expect(size.height, greaterThanOrEqualTo(44.0));
        expect(size.width, greaterThanOrEqualTo(44.0));

        // Test pointer-down tactile response
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(buttonFinder),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Verify tap scale transition
        final AnimatedScale scaleWidget = tester.widget<AnimatedScale>(
          find.descendant(
            of: buttonFinder,
            matching: find.byType(AnimatedScale),
          ),
        );
        expect(scaleWidget.scale, equals(0.96));
        expect(scaleWidget.curve, equals(AppMotion.applePress));

        // Release gesture
        await gesture.up();
        await tester.pumpAndSettle();
        expect(pressed, isTrue);
      },
    );

    testWidgets(
      'AppElevation concentricRadius correctly applies Outer - Padding rule',
      (WidgetTester tester) async {
        // Rule 1: Outer radius = inner radius + padding
        // If outer is 24 and padding is 16, inner radius must be 8
        expect(AppElevation.concentricRadius(24, 16), equals(8.0));
        expect(AppElevation.concentricRadius(16, 4), equals(12.0));
        // Clamp floor
        expect(AppElevation.concentricRadius(12, 16), equals(4.0));
      },
    );

    testWidgets('CyraSegmentedControl renders with Apple spring curve', (
      WidgetTester tester,
    ) async {
      String selected = '100m';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return CyraSegmentedControl<String>(
                  selectedValue: selected,
                  items: const [
                    CyraSegmentItem(value: '100m', label: '100m'),
                    CyraSegmentItem(value: '200m', label: '200m'),
                    CyraSegmentItem(value: '400m', label: '400m'),
                  ],
                  onChanged: (val) => setState(() => selected = val),
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('100m'), findsOneWidget);
      expect(find.text('200m'), findsOneWidget);
      expect(find.text('400m'), findsOneWidget);

      final animatedPositioned = tester.widget<AnimatedPositioned>(
        find.byType(AnimatedPositioned),
      );
      expect(animatedPositioned.curve, equals(AppMotion.appleSheet));

      // Tap 200m
      await tester.tap(find.text('200m'));
      await tester.pumpAndSettle();
      expect(selected, equals('200m'));
    });

    testWidgets('CyraSliverNavigationBar renders Large Title and collapses', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              physics: AppMotion.bouncingScroll,
              slivers: [
                const CyraSliverNavigationBar(largeTitle: 'World Records'),
                SliverToBoxAdapter(
                  child: Container(height: 1200, color: Colors.black),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.text('World Records'),
        findsNWidgets(2),
      ); // Large title & inline title
    });

    testWidgets(
      'CyraGroupedSection and CyraGroupedTile satisfy Apple Inset Grouped design & touch targets',
      (WidgetTester tester) async {
        bool tappedTile1 = false;
        bool switchVal = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return CyraGroupedSection(
                    header: 'Account & Preferences',
                    footer: 'Managed securely on your local device.',
                    children: [
                      CyraGroupedTile(
                        leading: const CyraGroupedIcon(
                          icon: Icons.person_rounded,
                          backgroundColor: Color(0xFF007AFF),
                        ),
                        title: 'Athlete Profile',
                        subtitle: 'Edit biometric stats & personal records',
                        valueText: 'Pro',
                        onTap: () => tappedTile1 = true,
                      ),
                      CyraGroupedTile(
                        leading: const CyraGroupedIcon(
                          icon: Icons.notifications_rounded,
                          backgroundColor: Color(0xFFFF9500),
                        ),
                        title: 'Push Notifications',
                        trailing: CyraSwitch(
                          value: switchVal,
                          onChanged: (val) => setState(() => switchVal = val),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        // Verify header and footer
        expect(find.text('ACCOUNT & PREFERENCES'), findsOneWidget);
        expect(
          find.text('Managed securely on your local device.'),
          findsOneWidget,
        );

        // Verify touch targets >= 44pt
        final tileFinders = find.byType(CyraGroupedTile);
        expect(tileFinders, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          final Size size = tester.getSize(tileFinders.at(i));
          expect(size.height, greaterThanOrEqualTo(44.0));
        }

        // Verify tap on tile 1
        await tester.tap(find.text('Athlete Profile'));
        await tester.pumpAndSettle();
        expect(tappedTile1, isTrue);

        // Verify toggle switch
        expect(switchVal, isFalse);
        await tester.tap(find.byType(CyraSwitch));
        await tester.pumpAndSettle();
        expect(switchVal, isTrue);
      },
    );

    testWidgets(
      'CyraContextMenu opens on long press with Apple frosted actions',
      (WidgetTester tester) async {
        bool actionTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraContextMenu(
                  actions: [
                    CyraContextMenuAction(
                      label: 'Quick Share',
                      icon: Icons.ios_share_rounded,
                      onTap: () => actionTapped = true,
                    ),
                    CyraContextMenuAction(
                      label: 'Delete Record',
                      icon: Icons.delete_outline_rounded,
                      isDestructive: true,
                      onTap: () {},
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    color: Colors.blueGrey,
                    child: const Text('Workout Card'),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('Workout Card'), findsOneWidget);
        expect(find.text('Quick Share'), findsNothing);

        // Long press the card
        await tester.longPress(find.text('Workout Card'));
        await tester.pumpAndSettle();

        // Check actions are visible in the overlay
        expect(find.text('Quick Share'), findsOneWidget);
        expect(find.text('Delete Record'), findsOneWidget);

        // Tap action
        await tester.tap(find.text('Quick Share'));
        await tester.pumpAndSettle();

        expect(actionTapped, isTrue);
      },
    );

    testWidgets(
      'CyraContextMenu displays custom preview widget in modal overlay',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraContextMenu(
                  preview: Container(
                    key: const Key('custom-preview-widget'),
                    padding: const EdgeInsets.all(24),
                    child: const Text('Preview Highlight'),
                  ),
                  actions: [
                    CyraContextMenuAction(label: 'Action 1', onTap: () {}),
                  ],
                  child: const Text('Normal Child'),
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('custom-preview-widget')), findsNothing);

        await tester.longPress(find.text('Normal Child'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('custom-preview-widget')), findsOneWidget);
        expect(find.text('Preview Highlight'), findsOneWidget);
        expect(find.text('Action 1'), findsOneWidget);
      },
    );

    testWidgets(
      'CyraModal.showActionSheet renders Apple HIG action sheet with destructive style',
      (WidgetTester tester) async {
        String? selectedAction;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        final result = await CyraModal.showActionSheet<String>(
                          context: context,
                          title: 'Workout Options',
                          message: 'Choose an action for this activity',
                          cancelLabel: 'Dismiss',
                          actions: const [
                            CyraActionSheetItem(
                              label: 'Share Performance Card',
                              value: 'share',
                              icon: Icons.ios_share_rounded,
                            ),
                            CyraActionSheetItem(
                              label: 'Delete Activity',
                              value: 'delete',
                              icon: Icons.delete_outline_rounded,
                              isDestructive: true,
                            ),
                          ],
                        );
                        selectedAction = result;
                      },
                      child: const Text('Open Sheet'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        // Tap button to open action sheet
        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        expect(find.text('Workout Options'), findsOneWidget);
        expect(find.text('Choose an action for this activity'), findsOneWidget);
        expect(find.text('Share Performance Card'), findsOneWidget);
        expect(find.text('Delete Activity'), findsOneWidget);
        expect(find.text('Dismiss'), findsOneWidget);

        // Tap action item
        await tester.tap(find.text('Share Performance Card'));
        await tester.pumpAndSettle();

        expect(selectedAction, equals('share'));
      },
    );
  });
}
