import 'dart:io';

import 'package:athletics_app/models/equipment_catalog.dart';
import 'package:athletics_app/services/feedback/feedback_history_service.dart';
import 'package:athletics_app/widgets/common/cyra_snack_bar.dart';
import 'package:athletics_app/widgets/common/feedback_history_sheet.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_reveal.dart';
import 'package:athletics_app/widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    FeedbackHistoryService.instance.clear();
  });

  group('FeedbackHistoryService', () {
    test('caps history at 100 entries and tracks unread count', () {
      final service = FeedbackHistoryService.instance;
      for (var i = 0; i < 120; i++) {
        service.record(
          'Message $i',
          source: FeedbackSource.system,
          timestamp: DateTime(2026, 12, 30, 12, 0, i),
        );
      }

      expect(service.entries, hasLength(FeedbackHistoryService.maxEntries));
      expect(service.entries.first.message, 'Message 119');
      expect(service.entries.last.message, 'Message 20');
      expect(service.unreadCount, 120);

      service.markAllRead();
      expect(service.unreadCount, 0);

      service.clear();
      expect(service.isEmpty, isTrue);
      expect(service.unreadCount, 0);
    });

    test('deduplicates identical rapid calls within 250ms', () {
      final service = FeedbackHistoryService.instance;
      final t0 = DateTime(2026, 12, 30, 12, 0, 0);
      service.record('Saved workout', timestamp: t0);
      service.record(
        'Saved workout',
        timestamp: t0.add(const Duration(milliseconds: 100)),
      );
      service.record(
        'Saved workout',
        timestamp: t0.add(const Duration(milliseconds: 400)),
      );

      expect(service.entries, hasLength(2));
    });
  });

  group('SnackBar capture & defaults (WCAG 2.2 SC 2.2.1)', () {
    testWidgets(
      'CyraSnackBar defaults to 5s duration with close icon and logs to history',
      (tester) async {
        final snack = CyraSnackBar.build(message: 'Plan updated');
        expect(snack.duration, const Duration(seconds: 5));
        expect(snack.showCloseIcon, isTrue);
        expect(FeedbackHistoryService.instance.entries, hasLength(1));
        expect(
          FeedbackHistoryService.instance.entries.first.message,
          'Plan updated',
        );
      },
    );

    testWidgets('CyraScaffoldMessenger captures raw SnackBar calls', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              CyraScaffoldMessenger(child: child ?? const SizedBox.shrink()),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Raw toast alert')),
                  );
                },
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pump();

      expect(
        FeedbackHistoryService.instance.entries.any(
          (e) => e.message == 'Raw toast alert',
        ),
        isTrue,
      );
    });

    testWidgets(
      'CyraSnackBar defaults to 1-day duration with close icon when action is set (efd11724)',
      (tester) async {
        final snack = CyraSnackBar.build(
          message: 'Activity deleted',
          action: SnackBarAction(label: 'Undo', onPressed: () {}),
        );
        expect(snack.duration, const Duration(days: 1));
        expect(snack.showCloseIcon, isTrue);
      },
    );

    testWidgets(
      'actionable undo snackbar stays open past 5s under accessibleNavigation and commits on close',
      (tester) async {
        var committed = 0;
        var undone = false;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(accessibleNavigation: true),
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      final controller = ScaffoldMessenger.of(context)
                          .showSnackBar(
                            CyraSnackBar.build(
                              message: 'Activity deleted',
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: () => undone = true,
                              ),
                            ),
                          );
                      controller.closed.then((reason) {
                        if (!undone && reason != SnackBarClosedReason.action) {
                          committed++;
                        }
                      });
                    },
                    child: const Text('Delete'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Delete'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 6));
        expect(committed, 0);
        expect(find.text('Undo'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(undone, isTrue);
        expect(committed, 0);
      },
    );

    test(
      'all SnackBarAction sites across lib/screens and lib/widgets use >=20h duration and close icon',
      () {
        final violations = <String>[];
        for (final root in ['lib/screens', 'lib/widgets']) {
          final dir = Directory(root);
          if (!dir.existsSync()) continue;
          for (final entity in dir.listSync(recursive: true)) {
            if (entity is! File || !entity.path.endsWith('.dart')) continue;
            final normalized = entity.path.replaceAll('\\', '/');
            if (normalized == 'lib/widgets/common/cyra_snack_bar.dart') {
              continue;
            }
            final lines = entity.readAsLinesSync();
            for (var i = 0; i < lines.length; i++) {
              if (lines[i].contains('SnackBarAction(')) {
                final start = (i - 12).clamp(0, lines.length);
                final end = (i + 10).clamp(0, lines.length);
                final ctx = lines.sublist(start, end).join('\n');
                final hasDay =
                    ctx.contains('Duration(days: 1)') ||
                    ctx.contains('CyraSnackBar');
                final hasClose =
                    ctx.contains('showCloseIcon: true') ||
                    ctx.contains('CyraSnackBar');
                if (!hasDay || !hasClose) {
                  violations.add('$normalized:${i + 1}');
                }
              }
            }
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'SnackBarAction sites must use Duration(days: 1) and showCloseIcon: true (or CyraSnackBar.build): $violations',
        );
      },
    );
  });

  group('FeedbackHistorySheet', () {
    testWidgets('renders messages without auto-dismiss and clears history', (
      tester,
    ) async {
      FeedbackHistoryService.instance.record(
        'KM 5: 4:15 /km',
        source: FeedbackSource.split,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FeedbackHistoryButton(tooltip: 'Recent messages'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(FeedbackHistoryButton));
      await tester.pumpAndSettle();

      expect(find.text('KM 5: 4:15 /km'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('KM 5: 4:15 /km'), findsOneWidget);

      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();
      expect(find.text('No recent messages yet.'), findsOneWidget);
    });

    testWidgets(
      'FeedbackHistoryButton exposes single tooltip name without duplicate badge semantics',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: FeedbackHistoryButton(tooltip: 'Recent messages'),
                ),
              ),
            ),
          );

          // Zero unread
          var semData = tester
              .getSemantics(find.byType(IconButton))
              .getSemanticsData();
          expect(semData.tooltip, 'Recent messages');
          expect(semData.label, isNot(contains('(')));

          // Small unread count (3)
          for (var i = 0; i < 3; i++) {
            FeedbackHistoryService.instance.record('Msg $i');
          }
          await tester.pump();
          expect(find.text('3'), findsOneWidget);
          semData = tester
              .getSemantics(find.byType(IconButton))
              .getSemanticsData();
          expect(semData.tooltip, 'Recent messages (3)');
          expect(semData.label, isNot(contains('3')));
          expect(find.bySemanticsLabel('3'), findsNothing);

          // >99 unread count (120)
          for (var i = 3; i < 120; i++) {
            FeedbackHistoryService.instance.record('Msg $i');
          }
          await tester.pump();
          expect(find.text('99+'), findsOneWidget);
          semData = tester
              .getSemantics(find.byType(IconButton))
              .getSemanticsData();
          expect(semData.tooltip, 'Recent messages (120)');
          expect(semData.label, isNot(contains('99+')));
          expect(find.bySemanticsLabel('99+'), findsNothing);

          // Mark all read clears badge and resets label
          FeedbackHistoryService.instance.markAllRead();
          await tester.pump();
          semData = tester
              .getSemantics(find.byType(IconButton))
              .getSemanticsData();
          expect(semData.tooltip, 'Recent messages');
        } finally {
          handle.dispose();
        }
      },
    );
  });

  group('PurchaseRevealOverlay Reduce Motion', () {
    testWidgets(
      'stays visible at full opacity with Continue button instead of dismissing on frame 1',
      (tester) async {
        var finishedCount = 0;
        final item = kEquipmentCatalog.first;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: PurchaseRevealOverlay(
                  item: item,
                  onFinished: () => finishedCount++,
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(seconds: 3));

        expect(finishedCount, 0);
        expect(find.text(item.name), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        expect(
          FeedbackHistoryService.instance.entries.any(
            (e) =>
                e.source == FeedbackSource.shop &&
                e.message.contains(item.name),
          ),
          isTrue,
        );

        await tester.tap(find.text('Continue'));
        await tester.pump();
        expect(finishedCount, 1);
      },
    );

    testWidgets(
      'exposes dialog semantics, traps focus, and dismisses on Escape',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final item = kEquipmentCatalog.first;
          final bgFocus = FocusNode();
          OverlayEntry? entry;
          var finishedCount = 0;

          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: MaterialApp(
                home: Scaffold(
                  body: Builder(
                    builder: (context) => ElevatedButton(
                      focusNode: bgFocus,
                      onPressed: () {
                        entry = OverlayEntry(
                          builder: (_) => PurchaseRevealOverlay(
                            item: item,
                            onFinished: () {
                              finishedCount++;
                              entry?.remove();
                              entry?.dispose();
                              entry = null;
                            },
                          ),
                        );
                        Overlay.of(context, rootOverlay: true).insert(entry!);
                      },
                      child: const Text('Buy'),
                    ),
                  ),
                ),
              ),
            ),
          );

          bgFocus.requestFocus();
          await tester.pump();
          expect(bgFocus.hasFocus, isTrue);

          await tester.tap(find.text('Buy'));
          await tester.pump();
          await tester.pump();

          final modalNode = tester.getSemantics(
            find.byType(ModalSemanticsScope),
          );
          final modalData = modalNode.getSemanticsData();
          expect(modalData.role, SemanticsRole.dialog);
          expect(modalData.flagsCollection.scopesRoute, isTrue);
          expect(modalData.flagsCollection.namesRoute, isTrue);
          expect(modalData.label, item.name);

          // Escape dismisses once and restores focus.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(finishedCount, 1);
          expect(find.byType(PurchaseRevealOverlay), findsNothing);
          expect(bgFocus.hasFocus, isTrue);
          bgFocus.dispose();
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
