import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/command_center/command_screen_chrome.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';

import '../../models/sleep_command_models.dart';
import '../../services/wellness/sleep_command_service.dart';
import '../../widgets/space_command_surfaces.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../widgets/wellness/morning_recovery_check_in_sheet.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import 'device_signal_command_screen.dart';

class SleepCommandCenterScreen extends StatefulWidget {
  const SleepCommandCenterScreen({super.key});

  @override
  State<SleepCommandCenterScreen> createState() =>
      _SleepCommandCenterScreenState();
}

class _SleepCommandCenterScreenState extends State<SleepCommandCenterScreen> {
  final SleepCommandService _service = SleepCommandService();

  SleepCommandSnapshot? _snapshot;
  SleepCommandSettings? _settings;
  final ValueNotifier<int> _anchorTick = ValueNotifier<int>(0);
  bool _isLoading = true;

  @override
  void dispose() {
    _anchorTick.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final settings = await _service.loadSettings();
    final snapshot = await _service.build(forceRefresh: forceRefresh);
    if (!mounted) {
      return;
    }
    setState(() {
      _settings = settings;
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.sleepScore ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SpaceCommandScaffold(
          child: SafeArea(
            child: _isLoading
                ? Center(
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Loading'.tr(),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(forceRefresh: true),
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        _buildTopBar(),
                        const SizedBox(height: 16),
                        if (snapshot != null && _settings != null) ...[
                          _buildHero(snapshot, accent),
                          if (snapshot.isUncalibrated ||
                              snapshot.isSubjectiveOnly) ...[
                            const SizedBox(height: 12),
                            _buildCheckInBanner(snapshot),
                          ],
                          const SizedBox(height: 18),
                          _buildWakeAnchorControls(_settings!),
                          const SizedBox(height: 18),
                          _buildMetrics(snapshot),
                          const SizedBox(height: 18),
                          _buildScheduleCards(snapshot),
                          const SizedBox(height: 18),
                          _buildProtectionBoard(snapshot),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildCheckInBanner(SleepCommandSnapshot snapshot) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: spacePanelDecoration(radius: 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: () async {
              final saved = await MorningRecoveryCheckInSheet.show(context);
              if (saved && mounted) {
                await _load(forceRefresh: true);
              }
            },
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: Text('Log morning check-in'.tr(context)),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              cyraPageRoute(
                routeName: '/device_signal_command_screen',
                title: 'Signal Sources',
                builder: (_) => DeviceSignalCommandScreen(
                  onUpdated: () async {
                    if (mounted) {
                      await _load(forceRefresh: true);
                    }
                  },
                ),
              ),
            ),
            icon: const Icon(Icons.watch_rounded, size: 18),
            label: Text('Connect health source'.tr(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SpaceGhostButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back'.tr(),
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  CyraRefreshButton(
                    onRefresh: () => _load(forceRefresh: true),
                    iconColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    visualSize: 36,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Sleep & Circadian Rhythm'.tr(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            SpaceGhostButton(
              icon: Icons.arrow_back_rounded,
              label: 'Back'.tr(),
              onTap: () => Navigator.of(context).pop(),
            ),
            const Spacer(),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'Sleep & Circadian Rhythm'.tr(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            CyraRefreshButton(
              onRefresh: () => _load(forceRefresh: true),
              iconColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              visualSize: 36,
            ),
          ],
        );
      },
    );
  }

  Widget _buildHero(SleepCommandSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: spacePanelDecoration(radius: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sleep Architecture'.tr(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                snapshot.sleepSummary,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.72),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _infoChip(
                    icon: Icons.nights_stay_rounded,
                    label:
                        '${snapshot.nextDayProtectionScore}/100 next-day protection',
                  ),
                  _infoChip(
                    icon: Icons.schedule_rounded,
                    label: '${snapshot.flexibilityMinutes} min wake window',
                  ),
                ],
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                body,
                const SizedBox(height: 18),
                Center(
                  child: SpaceHeroOrb(
                    score: snapshot.sleepScore,
                    label: snapshot.sleepLabel,
                    accent: accent,
                    size: 110,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: body),
              const SizedBox(width: 20),
              SpaceHeroOrb(
                score: snapshot.sleepScore,
                label: snapshot.sleepLabel,
                accent: accent,
                size: 118,
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatMinutes(int minutes) {
    final int hrs = minutes ~/ 60;
    final int mins = minutes % 60;
    final String ampm = hrs >= 12 ? 'PM' : 'AM';
    final int displayHrs = hrs > 12 ? hrs - 12 : (hrs == 0 ? 12 : hrs);
    final String minsStr = mins.toString().padLeft(2, '0');
    return '$displayHrs:$minsStr $ampm';
  }

  Widget _buildWakeAnchorControls(SleepCommandSettings settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Circadian Wake Anchor'.tr(),
          'A fixed wake time stabilizes melatonin cycles, improves sleep onset, and maximizes deep recovery sleep.'
              .tr(),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF13161F),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Circadian Wake Anchor'.tr(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.'
                    .tr(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                height: 110,
                padding: const EdgeInsets.only(bottom: 8),
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _anchorTick,
                    builder: (context, _, _) {
                      final active = _settings ?? settings;
                      return Semantics(
                        image: true,
                        label:
                            'Circadian wake window chart, target ${active.targetWakeMinutes ~/ 60}:${(active.targetWakeMinutes % 60).toString().padLeft(2, '0')}, '
                            'flexibility ${active.flexibilityMinutes} minutes',
                        child: CustomPaint(
                          painter: CircadianTimelinePainter(
                            targetWakeMinutes: active.targetWakeMinutes,
                            flexibilityMinutes: active.flexibilityMinutes,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ValueListenableBuilder<int>(
                valueListenable: _anchorTick,
                builder: (context, _, _) {
                  final active = _settings ?? settings;
                  return Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Wake Anchor Time'.tr(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _formatMinutes(active.targetWakeMinutes),
                            style: const TextStyle(
                              color: Color(0xFFF59E0B),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Wake anchor time',
                        child: Slider(
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} min',
                          value: active.targetWakeMinutes.toDouble(),
                          min: 300.0,
                          max: 540.0,
                          divisions: 48,
                          activeColor: const Color(0xFFF59E0B),
                          inactiveColor: Colors.white.withValues(alpha: 0.12),
                          onChanged: (value) {
                            _settings = SleepCommandSettings(
                              targetWakeMinutes: value.toInt(),
                              flexibilityMinutes: active.flexibilityMinutes,
                            );
                            _anchorTick.value += 1;
                          },
                          onChangeEnd: (value) {
                            _saveSettings(
                              SleepCommandSettings(
                                targetWakeMinutes: value.toInt(),
                                flexibilityMinutes: active.flexibilityMinutes,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Smart Wake Flexibility'.tr(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '{n} min|{n} mins|{n} mins'.trPlural(
                              active.flexibilityMinutes,
                            ),
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Smart wake flexibility',
                        child: Slider(
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} min',
                          value: active.flexibilityMinutes.toDouble(),
                          min: 10.0,
                          max: 60.0,
                          divisions: 10,
                          activeColor: const Color(0xFFEF4444),
                          inactiveColor: Colors.white.withValues(alpha: 0.12),
                          onChanged: (value) {
                            _settings = SleepCommandSettings(
                              targetWakeMinutes: active.targetWakeMinutes,
                              flexibilityMinutes: value.toInt(),
                            );
                            _anchorTick.value += 1;
                          },
                          onChangeEnd: (value) {
                            _saveSettings(
                              SleepCommandSettings(
                                targetWakeMinutes: active.targetWakeMinutes,
                                flexibilityMinutes: value.toInt(),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetrics(SleepCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Sleep Metrics'.tr(),
          'Key metrics that govern sleep efficiency and nighttime recovery.'
              .tr(),
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF13161F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        metric.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        metric.status,
                        maxLines: 2,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: metric.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      text: metric.value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 26,
                      ),
                      children: [
                        TextSpan(
                          text: metric.unit.isEmpty ? '' : ' ${metric.unit}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.50),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: metric.progress.clamp(0.0, 1.0),
                    minHeight: 6,
                    color: metric.accent,
                    backgroundColor: SovereignColors.progressTrack,
                    semanticsLabel: metric.label,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  metric.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.68),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleCards(SleepCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Sleep Schedule'.tr(),
          'Target bedtime, wake window, and recovery runway in one line of sight.'
              .tr(),
        ),
        const SizedBox(height: 12),
        ...snapshot.scheduleCards.map(
          (card) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF13161F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    card.primaryValue,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  card.secondaryValue,
                  style: TextStyle(
                    color: card.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  card.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.68),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProtectionBoard(SleepCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Recovery Insights'.tr(),
          'Actionable observations to protect next-day physical and cognitive readiness.'
              .tr(),
        ),
        const SizedBox(height: 12),
        ...snapshot.protectionCards.map(
          (card) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF13161F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: card.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    card.positive
                        ? Icons.north_east_rounded
                        : Icons.shield_moon_rounded,
                    color: card.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        card.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title, String body) =>
      CommandSectionHeader(title: title, subtitle: body);

  Widget _infoChip({required IconData icon, required String label}) {
    return SpaceInfoChip(icon: icon, label: label);
  }

  Color _accentFor(int score) =>
      CommandScoreAccent.resolve(score, preset: CommandScorePreset.warmOrange);

  Future<void> _saveSettings(SleepCommandSettings settings) async {
    await _service.saveSettings(settings);
    await _load();
  }
}

class CircadianTimelinePainter extends CustomPainter {
  final int targetWakeMinutes;
  final int flexibilityMinutes;

  CircadianTimelinePainter({
    required this.targetWakeMinutes,
    required this.flexibilityMinutes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // 1. Background night track
    final paintBg = Paint()..color = const Color(0xFF0C0E14);
    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 15, w, h - 35),
      const Radius.circular(12),
    );
    canvas.drawRRect(rrect, paintBg);
    final strokeBg = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRRect(rrect, strokeBg);

    // Helper to map minutes from midnight to X coordinate
    // Timeline is 8:00 PM (1200 mins) to 10:00 AM (600 mins next day) -> 14 hours = 840 mins
    double getX(double minsFromMidnight) {
      double mins = (minsFromMidnight - 1200) % 1440;
      if (mins < 0) mins += 1440;
      return (mins / 840.0) * w;
    }

    // 2. Draw Sleep Duration Block (ideal 8 hours before wake anchor)
    final double bedTimeMins = targetWakeMinutes - 8.0 * 60;
    final double xBed = getX(bedTimeMins);
    final double xWake = getX(targetWakeMinutes.toDouble());

    final paintSleep = Paint()
      ..shader = ui.Gradient.linear(Offset(xBed, 0), Offset(xWake, 0), [
        const Color(0xFF3B82F6).withValues(alpha: 0.24),
        const Color(0xFF6366F1).withValues(alpha: 0.24),
      ])
      ..style = PaintingStyle.fill;

    if (xBed < xWake) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(xBed, 15, xWake, h - 20),
          const Radius.circular(12),
        ),
        paintSleep,
      );
    } else {
      // If wraps around (should not happen with our timeline boundaries, but for safety)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(xBed, 15, w, h - 20),
          const Radius.circular(12),
        ),
        paintSleep,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(0, 15, xWake, h - 20),
          const Radius.circular(12),
        ),
        paintSleep,
      );
    }

    // 3. Draw Smart Wake Flexibility window (golden/orange block just before wake anchor)
    final double flexStartMins = (targetWakeMinutes - flexibilityMinutes)
        .toDouble();
    final double xFlexStart = getX(flexStartMins);

    final paintFlex = Paint()
      ..shader = ui.Gradient.linear(Offset(xFlexStart, 0), Offset(xWake, 0), [
        const Color(0xFFF59E0B).withValues(alpha: 0.45),
        const Color(0xFFEF4444).withValues(alpha: 0.45),
      ])
      ..style = PaintingStyle.fill;

    if (xFlexStart < xWake) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(xFlexStart, 15, xWake, h - 20),
          const Radius.circular(8),
        ),
        paintFlex,
      );
    }

    // 4. Draw Bedtime Indicator line & label
    final paintLine = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(xBed, 15), Offset(xBed, h - 20), paintLine);

    // 5. Draw Wake Anchor Gold line
    final paintWakeLine = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(xWake, 15), Offset(xWake, h - 20), paintWakeLine);

    // Draw little circles at top of lines
    final paintDotBed = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(xBed, 15), 3.5, paintDotBed);

    final paintDotWake = Paint()..color = const Color(0xFFF59E0B);
    canvas.drawCircle(Offset(xWake, 15), 4.5, paintDotWake);

    // 6. Text Labels
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    void drawLabel(
      String text,
      double x,
      double y,
      Color color, {
      bool isBold = false,
      double fontSize = 9,
    }) {
      textPainter.text = TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, y));
    }

    // Hour markings: 8 PM, 10 PM, 12 AM, 2 AM, 4 AM, 6 AM, 8 AM, 10 AM
    final List<int> markHours = [20, 22, 0, 2, 4, 6, 8, 10];
    for (var hr in markHours) {
      final double mins = hr * 60.0;
      final double xMark = getX(mins);
      final String label = hr == 0
          ? '12 AM'
          : hr == 12
          ? '12 PM'
          : hr > 12
          ? '${hr - 12} PM'
          : '$hr AM';
      drawLabel(label, xMark, h - 15, Colors.white.withValues(alpha: 0.4));
    }

    // Draw "Bedtime" text and "Wake" text
    drawLabel('Bedtime', xBed, 2, Colors.white.withValues(alpha: 0.8));
    drawLabel('Wake Anchor', xWake, 2, const Color(0xFFF59E0B), isBold: true);
  }

  @override
  bool shouldRepaint(covariant CircadianTimelinePainter oldDelegate) {
    return oldDelegate.targetWakeMinutes != targetWakeMinutes ||
        oldDelegate.flexibilityMinutes != flexibilityMinutes;
  }
}
