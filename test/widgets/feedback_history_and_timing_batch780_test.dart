import 'package:athletics_app/models/equipment_catalog.dart';
import 'package:athletics_app/services/feedback/feedback_history_service.dart';
import 'package:athletics_app/widgets/common/cyra_snack_bar.dart';
import 'package:athletics_app/widgets/common/feedback_history_sheet.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_reveal.dart';
import 'package:flutter/material.dart';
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
  });
}
