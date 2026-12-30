import 'dart:io';

import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/widgets/training_graphs.dart';
import 'package:athletics_app/widgets/wellness/wellness_dashboard_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.2 SC 1.4.4 Resize Text guard: raw [RichText] constructors default
/// `textScaler` to `TextScaler.noScaling` (1.0x), unlike [Text.rich] which
/// inherits `MediaQuery.textScalerOf(context)`.
void main() {
  String? callBody(String source, int from) {
    final open = source.indexOf('(', from);
    if (open < 0) return null;
    var depth = 0;
    for (var i = open; i < source.length; i++) {
      if (source[i] == '(') depth++;
      if (source[i] == ')') {
        depth--;
        if (depth == 0) return source.substring(open, i + 1);
      }
    }
    return null;
  }

  List<String> scanForUnscaledRichText(String path, String source) {
    final offenders = <String>[];
    final pattern = RegExp(r'\bRichText\s*\(');
    for (final match in pattern.allMatches(source)) {
      final before = source.substring(
        (match.start - 16).clamp(0, match.start),
        match.start,
      );
      if (RegExp(r'\bis\s+$').hasMatch(before)) continue;
      final body = callBody(source, match.start);
      if (body == null) continue;
      if (!RegExp(r'\btextScaler\s*:').hasMatch(body)) {
        final line =
            '\n'.allMatches(source.substring(0, match.start)).length + 1;
        offenders.add('$path:$line');
      }
    }
    return offenders;
  }

  test('static guard self-test catches unscaled RichText constructor', () {
    expect(
      scanForUnscaledRichText(
        'sample.dart',
        'return RichText(text: const TextSpan(text: "hi"));',
      ),
      isNotEmpty,
    );
    expect(
      scanForUnscaledRichText(
        'sample.dart',
        'return RichText(textScaler: MediaQuery.textScalerOf(context), text: const TextSpan(text: "hi"));',
      ),
      isEmpty,
    );
  });

  test('static guard: zero unscaled RichText constructors in lib/', () {
    final offenders = <String>[];
    var filesScanned = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      filesScanned++;
      offenders.addAll(
        scanForUnscaledRichText(entity.path, entity.readAsStringSync()),
      );
    }
    expect(filesScanned, greaterThan(100));
    expect(
      offenders,
      isEmpty,
      reason:
          'Raw RichText() omits textScaler and ignores OS font scaling — use Text.rich() instead:\n${offenders.join('\n')}',
    );
  });

  testWidgets(
    'TrainingGraph wraps Avg/Max/Min rich stats cleanly at 2.0x text scale on 375x812',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 812),
            textScaler: TextScaler.linear(2.0),
          ),
          child: const MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: TrainingGraph(
                  type: 'elevation',
                  avgValue: 245,
                  maxValue: 612,
                  minValue: 118,
                  data: [
                    GraphDataPoint(x: 0, y: 118),
                    GraphDataPoint(x: 5, y: 612),
                    GraphDataPoint(x: 10, y: 245),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WellnessDashboardSection metric tiles grow cleanly at 2.0x text scale on 375x812',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final snapshot = WellnessSnapshot(
        readinessTitle: 'Ready',
        readinessScore: 84,
        recoverySummary: 'Good recovery baseline.',
        morningBrief: 'Solid sleep and steady HRV.',
        refreshedAt: DateTime(2026, 12, 30, 7, 30),
        metrics: const [
          WellnessMetric(
            label: 'HRV Balance',
            value: '78',
            unit: 'ms',
            status: 'Optimal',
            context: 'Above your 14-day rolling baseline',
            progress: 0.82,
            trend: WellnessTrend.rising,
          ),
          WellnessMetric(
            label: 'Resting HR',
            value: '49',
            unit: 'bpm',
            status: 'Steady',
            context: 'Consistent overnight recovery signal',
            progress: 0.74,
            trend: WellnessTrend.steady,
          ),
        ],
        insights: const [],
        highlights: const [],
        breakdown: const [],
        dailySummaries: const [],
        actionPlan: const WellnessActionPlan(
          label: 'PLAN',
          title: 'Easy aerobic run',
          body: 'Keep effort controlled.',
          trainingContext: 'Base phase',
        ),
        confidence: const WellnessConfidence(
          score: 88,
          label: 'High',
          summary: 'All core signals present.',
          missingSignals: [],
        ),
        alerts: const [],
        scoreDrivers: const [],
        weeklyReview: const WellnessWeeklyReview(
          averageReadiness: 80,
          bestDayLabel: 'Tue',
          bestDayScore: 88,
          worstDayLabel: 'Sun',
          worstDayScore: 71,
          limitingFactor: 'Sleep regularity',
        ),
        sleepCoach: const WellnessSleepCoach(
          title: 'Target bedtime',
          body: 'Aim for consistent wind-down.',
          targetBedtime: '22:45',
          regularityGapMinutes: 18,
        ),
        sleepNeed: const WellnessSleepNeed(
          recommendedMinutes: 495,
          baselineMinutes: 480,
          strainAdjustmentMinutes: 15,
          debtAdjustmentMinutes: 0,
          label: '8h 15m',
          summary: 'Moderate strain yesterday.',
        ),
        strainTarget: const WellnessStrainTarget(
          target: 13.5,
          minimum: 11.0,
          optimalLow: 12.0,
          optimalHigh: 15.0,
          cap: 17.5,
          label: 'Build',
          summary: 'Productive aerobic stimulus.',
        ),
        isLive: true,
        recoveryDebt: 0.0,
      );

      final captured = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = captured.add;
      try {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(375, 812),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: MaterialApp(
              home: Scaffold(
                backgroundColor: Colors.black,
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: WellnessDashboardSection(
                    snapshot: snapshot,
                    sources: const [],
                    functionalAgeInsight: null,
                    onOpenSources: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      } finally {
        FlutterError.onError = prevOnError;
      }

      // Confirm metric tile rich text inherits the 2.0x textScaler.
      final hrvFinder = find.text('78 ms', findRichText: true);
      expect(hrvFinder, findsOneWidget);
      final hrvRender = tester.renderObject(hrvFinder);
      expect((hrvRender as dynamic).textScaler, const TextScaler.linear(2.0));

      // Zero layout overflows inside _buildMetricGrid / _buildMetricTile (L2590-L2740).
      final metricTileErrors = captured.where((d) {
        final msg = d.toString();
        final lineMatch = RegExp(
          r'wellness_dashboard_section\.dart:(\d+):',
        ).firstMatch(msg);
        if (lineMatch == null) return false;
        final line = int.parse(lineMatch.group(1)!);
        return line >= 2590 && line <= 2740;
      }).toList();
      expect(metricTileErrors, isEmpty, reason: metricTileErrors.join('\n'));
    },
  );
}
