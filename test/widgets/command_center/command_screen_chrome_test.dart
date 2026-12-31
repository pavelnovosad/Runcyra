import 'package:athletics_app/widgets/command_center/command_screen_chrome.dart';
import 'package:athletics_app/widgets/common/apple_metric_score_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CommandScoreAccent presets', () {
    test('standard preset resolves >=80 green, >=60 sky, else amber', () {
      expect(CommandScoreAccent.resolve(80), const Color(0xFF22C55E));
      expect(CommandScoreAccent.resolve(60), const Color(0xFF38BDF8));
      expect(CommandScoreAccent.resolve(59), const Color(0xFFF59E0B));
    });

    test('domain presets resolve intentional thresholds and palettes', () {
      expect(
        CommandScoreAccent.resolve(62, preset: CommandScorePreset.warmOrange),
        const Color(0xFF38BDF8),
      );
      expect(
        CommandScoreAccent.resolve(61, preset: CommandScorePreset.warmOrange),
        const Color(0xFFF97316),
      );
      expect(
        CommandScoreAccent.resolve(65, preset: CommandScorePreset.glucose),
        const Color(0xFF14B8A6),
      );
      expect(
        CommandScoreAccent.resolve(64, preset: CommandScorePreset.nutrition),
        const Color(0xFFEF4444),
      );
      expect(
        CommandScoreAccent.resolve(62, preset: CommandScorePreset.cycle),
        const Color(0xFFEC4899),
      );
      expect(
        CommandScoreAccent.resolve(68, preset: CommandScorePreset.strict84),
        const Color(0xFF06B6D4),
      );
      expect(
        CommandScoreAccent.resolve(64, preset: CommandScorePreset.signal82),
        const Color(0xFF38BDF8),
      );
    });
  });

  testWidgets('CommandSectionHeader exposes headingLevel semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: CommandSectionHeader(
            title: 'Setup signals',
            subtitle: 'Details here',
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.text('Setup signals'));
    expect(node.getSemanticsData().headingLevel, 2);
    expect(find.text('Details here'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('CommandTopBar exposes H1 title and fires back/refresh taps', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var backTapped = 0;
    var refreshTapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: CommandTopBar(
            title: 'Adaptive Setup',
            onBack: () => backTapped++,
            onRefresh: () => refreshTapped++,
          ),
        ),
      ),
    );
    expect(
      tester
          .getSemantics(find.text('Adaptive Setup'))
          .getSemanticsData()
          .headingLevel,
      1,
    );
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.tap(find.text('Refresh'));
    expect(backTapped, 1);
    expect(refreshTapped, 1);
    handle.dispose();
  });

  testWidgets(
    'CommandTopBar supports trailingActions and narrowStacked layout',
    (tester) async {
      var actionTapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: SizedBox(
              width: 360,
              child: CommandTopBar(
                title: 'Sleep Command',
                narrowStacked: true,
                trailingActions: [
                  CommandGhostButton(
                    icon: Icons.tune_rounded,
                    label: 'Routing',
                    onTap: () => actionTapped++,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Sleep Command'), findsOneWidget);
      await tester.tap(find.text('Routing'));
      expect(actionTapped, 1);
    },
  );

  testWidgets('CommandMetricsSection darkTranslucent variant renders cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: SingleChildScrollView(
            child: CommandMetricsSection(
              title: 'Alert signals',
              darkTranslucent: true,
              items: [
                CommandMetricItem(
                  label: 'Signal',
                  status: 'High',
                  formattedValue: '92 %',
                  progress: 0.92,
                  accent: Color(0xFF22C55E),
                  summary: 'Strong signal depth',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Alert signals'), findsOneWidget);
    expect(find.text('92 %'), findsOneWidget);
  });

  testWidgets('CommandMetricsSection clamps progress to 0.0..1.0', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: SingleChildScrollView(
            child: CommandMetricsSection(
              title: 'Metrics',
              items: [
                CommandMetricItem(
                  label: 'Over',
                  status: 'Peak',
                  formattedValue: '120 %',
                  progress: 1.5,
                  accent: Color(0xFF22C55E),
                  summary: 'Above range',
                ),
                CommandMetricItem(
                  label: 'Under',
                  status: 'Low',
                  formattedValue: '-5 %',
                  progress: -0.2,
                  accent: Color(0xFFF59E0B),
                  summary: 'Below range',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final bars = tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .toList();
    expect(bars[0].value, 1.0);
    expect(bars[1].value, 0.0);
  });

  testWidgets(
    'Command chrome and AppleScoreHeroCard reflow without overflow at 320px and 2.0x text scale',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 900),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              backgroundColor: Colors.black,
              body: SizedBox(
                width: 320,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CommandTopBar(
                        title: 'Supercompensation & Taper Readiness Command',
                        onBack: () {},
                        trailingActions: [
                          CommandGhostButton(
                            icon: Icons.tune_rounded,
                            label: 'Configure',
                            onTap: () {},
                          ),
                          CommandGhostButton(
                            icon: Icons.refresh_rounded,
                            label: 'Refresh',
                            onTap: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      CommandHeroCard(
                        title: 'Weekly Adaptation Score',
                        summary:
                            'Recovery signals indicate steady aerobic adaptation with mild fatigue carryover.',
                        score: 84,
                        label: 'Readiness',
                        accent: const Color(0xFF22C55E),
                        trailingFooter: const Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            CommandInfoChip(
                              icon: Icons.schedule_rounded,
                              label: 'Updated 12 minutes ago on device',
                              pill: true,
                              tabularFigures: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const CommandMetricCard(
                        item: CommandMetricItem(
                          label: 'Neuromuscular Recovery Index',
                          status: 'Optimal Window',
                          formattedValue: '88 %',
                          progress: 0.88,
                          accent: Color(0xFF22C55E),
                          summary: 'High sprint readiness today.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const AppleScoreHeroCard(
                        score: 91,
                        title: 'Posterior Chain Muscle Readiness',
                        subtitle:
                            'Hamstrings and glutes are fully replenished for speed work.',
                        accent: Color(0xFF22C55E),
                        actionPrompt:
                            'Inspect muscle group breakdown and warm-up protocol',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final titleText = tester.widget<Text>(
        find.text('Supercompensation & Taper Readiness Command'),
      );
      expect(titleText.maxLines, isNull);
      expect(titleText.overflow, isNull);
      expect(find.text('Updated 12 minutes ago on device'), findsOneWidget);
      expect(find.text('Neuromuscular Recovery Index'), findsOneWidget);
      expect(find.text('Optimal Window'), findsOneWidget);
      expect(find.text('Posterior Chain Muscle Readiness'), findsOneWidget);
      expect(
        find.text('Inspect muscle group breakdown and warm-up protocol'),
        findsOneWidget,
      );
      final heroTextTop = tester
          .getTopLeft(find.text('Weekly Adaptation Score'))
          .dy;
      final heroOrbTop = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(CommandHeroCard),
              matching: find.byType(AppleScoreOrb),
            ),
          )
          .dy;
      expect(heroOrbTop, greaterThan(heroTextTop));
      final appleOrbBottom = tester
          .getBottomLeft(
            find.descendant(
              of: find.byType(AppleScoreHeroCard),
              matching: find.byType(AppleScoreOrb),
            ),
          )
          .dy;
      final appleTitleTop = tester
          .getTopLeft(find.text('Posterior Chain Muscle Readiness'))
          .dy;
      expect(appleTitleTop, greaterThanOrEqualTo(appleOrbBottom));
    },
  );
}
