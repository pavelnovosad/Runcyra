import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../services/training/training_load_model.dart';
import '../../services/training/training_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

TrainingLoadSnapshot _buildChronicLoadIsolate(
  ({List<TrainingSession> sessions, UserZoneConfig zoneConfig, int displayDays})
  args,
) {
  return TrainingLoadModel.build(
    sessions: args.sessions,
    zoneConfig: args.zoneConfig,
    displayDays: args.displayDays,
  );
}

/// Fitness (CTL), fatigue (ATL) and form (TSB) built from the athlete's own
/// logged sessions through [TrainingLoadModel].
///
/// Nothing on this screen is seeded or simulated: when there is not enough
/// history the screen says so instead of showing a plausible-looking number.
class ChronicLoadScreen extends StatefulWidget {
  const ChronicLoadScreen({super.key});

  @override
  State<ChronicLoadScreen> createState() => _ChronicLoadScreenState();
}

class _ChronicLoadScreenState extends State<ChronicLoadScreen> {
  static const int _displayDays = 42;

  final TrainingService _trainingService = TrainingService();
  final ValueNotifier<int> _plannerTick = ValueNotifier<int>(0);

  bool _isLoading = true;
  String? _loadError;
  TrainingLoadSnapshot? _snapshot;

  /// TSS planned for tomorrow, used only for the non-destructive projection.
  double _plannedFutureTss = 80.0;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _plannerTick.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final sessionsFuture = _trainingService.getAllTrainingSessions();
      final zoneConfigFuture = UserProfileService()
          .getProfile()
          .then((profile) => profile.zoneConfig)
          .catchError((_) => UserZoneConfig.withDefaults());
      final results = await Future.wait<Object>([
        sessionsFuture,
        zoneConfigFuture,
      ]);
      final sessions = results[0] as List<TrainingSession>;
      final zoneConfig = results[1] as UserZoneConfig;

      final snapshot = await compute(_buildChronicLoadIsolate, (
        sessions: List<TrainingSession>.unmodifiable(sessions),
        zoneConfig: zoneConfig,
        displayDays: _displayDays,
      ));

      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        // Start the planner from what the athlete actually averages, so the
        // slider is a realistic next step rather than an arbitrary 80.
        _plannedFutureTss = snapshot.hasAnyData
            ? snapshot.acuteDailyAverage.clamp(0.0, 200.0).roundToDouble()
            : 0.0;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = '$e';
        _isLoading = false;
      });
    }
  }

  TrainingLoadProjection? get _projection =>
      _snapshot?.project(_plannedFutureTss);

  String _statusLabel(TrainingLoadStatus status) {
    switch (status) {
      case TrainingLoadStatus.unknown:
        return 'ZATÍM MÁLO DAT';
      case TrainingLoadStatus.undertraining:
        return 'PODTRÉNOVÁNÍ';
      case TrainingLoadStatus.optimal:
        return 'SWEET SPOT (IDEÁLNÍ)';
      case TrainingLoadStatus.overreaching:
        return 'ZVÝŠENÉ RIZIKO ZRANĚNÍ';
      case TrainingLoadStatus.danger:
        return 'DANGER ZONE (EXTRÉMNÍ RIZIKO)';
    }
  }

  Color _statusColor(TrainingLoadStatus status) {
    switch (status) {
      case TrainingLoadStatus.unknown:
        return _textMuted;
      case TrainingLoadStatus.undertraining:
        return _neonGold;
      case TrainingLoadStatus.optimal:
        return _neonCyan;
      case TrainingLoadStatus.overreaching:
      case TrainingLoadStatus.danger:
        return _neonPink;
    }
  }

  String _sourceLabel(TrainingLoadSource? source) {
    switch (source) {
      case TrainingLoadSource.power:
        return 'z výkonu (W)';
      case TrainingLoadSource.heartRate:
        return 'z tepové frekvence';
      case TrainingLoadSource.perceivedEffort:
        return 'z pocitové námahy (RPE)';
      case TrainingLoadSource.paceZone:
        return 'z tempových zón';
      case null:
        return 'bez dat';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.cardio,
      hueShift: 0.11,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                const SizedBox(height: 16),
                if (_isLoading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 80),
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          color: _neonCyan,
                          semanticsLabel: 'Loading'.tr(),
                        ),
                      ),
                    ),
                  )
                else if (_loadError != null)
                  _buildErrorCard()
                else
                  ..._buildContent(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back'.tr(),
              icon: const Icon(
                Icons.arrow_back_ios_new,
                color: AppTheme.shellText,
                size: 20,
              ),
              onPressed: () {
                HapticService.selection();
                Navigator.of(context).pop();
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Chronic Load & TSB'.tr(),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Refresh'.tr(),
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppTheme.shellMuted,
                size: 20,
              ),
              onPressed: _isLoading
                  ? null
                  : () {
                      HapticService.selection();
                      _load();
                    },
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'BANISTER IMPULSE-RESPONSE MODEL'.tr(),
          style: const TextStyle(
            color: Color(0xFF0055B3),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'The ratio between long-term fitness (CTL), short-term fatigue (ATL) and form (TSB). Calculated from your logged workouts, not from an idealized model.'
              .tr(),
          style: const TextStyle(
            color: Color(0xFF475569),
            fontSize: 12,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Failed to load data'.tr(),
            style: const TextStyle(
              color: _neonPink,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _loadError ?? '',
              style: const TextStyle(
                color: _textMuted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              HapticService.selection();
              _load();
            },
            child: Text('Zkusit znovu'.tr()),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildContent() {
    final snapshot = _snapshot;
    if (snapshot == null || !snapshot.hasAnyData) {
      return <Widget>[_buildEmptyStateCard()];
    }

    return <Widget>[
      _buildCurvesCard(snapshot),
      const SizedBox(height: 16),
      if (!snapshot.isFitnessReliable) ...[
        _buildDataMaturityCard(snapshot),
        const SizedBox(height: 16),
      ],
      _buildPlannerCard(snapshot),
      const SizedBox(height: 16),
      _buildMetricsGrid(snapshot),
      const SizedBox(height: 16),
      _buildAssessmentCard(snapshot),
      const SizedBox(height: 16),
      _buildDataQualityCard(snapshot),
    ];
  }

  Widget _buildEmptyStateCard() {
    return Semantics(
      liveRegion: true,
      child: _buildGlassmorphicCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline_rounded, color: _neonCyan, size: 20),
                const SizedBox(width: 8),
                Text(
                  'NOTHING TO MODEL YET'.tr(),
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'CTL, ATL a ACWR se počítají z tvých tréninků. Dokud žádné nemáš zaznamenané, tahle obrazovka ti nemá co říct — a nebude si nic vymýšlet.',
              style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 12),
            const Text(
              'Zaznamenej trénink, importuj GPX/FIT/TCX nebo připoj Stravu. První křivky dávají smysl zhruba po 4 týdnech pravidelného logování.',
              style: TextStyle(color: _textMuted, fontSize: 11, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataMaturityCard(TrainingLoadSnapshot snapshot) {
    final missingDays = snapshot.daysUntilFitnessReliable;
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.hourglass_bottom_rounded,
                color: _neonGold,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'THE CURVE IS STILL ACCUMULATING'.tr(),
                style: const TextStyle(
                  color: _neonGold,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            missingDays > 0
                ? 'Máš ${snapshot.historyDays} dní historie a ${snapshot.sessionCount} tréninků. CTL je 42denní klouzavý průměr, takže zatím ukazuje méně, než jaká je tvoje skutečná kondice. Ještě zhruba $missingDays dní pravidelného logování a čísla začnou sedět.'
                : 'Máš ${snapshot.historyDays} dní historie, ale zatím jen ${snapshot.sessionCount} tréninků. Pro spolehlivé CTL/ATL potřebuješ hustší záznam — ideálně alespoň 8 tréninků za měsíc.',
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurvesCard(TrainingLoadSnapshot snapshot) {
    final status = snapshot.status;
    final statusColor = _statusColor(status);

    return _buildGlassmorphicCard(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'CTL (FITNESS) vs. ATL (FATIGUE) CURVES'.tr(),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              CyraBadge(
                label: _statusLabel(status),
                accent: statusColor,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 180,
            width: double.infinity,
            child: RepaintBoundary(
              child: ValueListenableBuilder<int>(
                valueListenable: _plannerTick,
                builder: (context, _, _) {
                  final projection = _projection;
                  return Semantics(
                    image: true,
                    label:
                        'Chronic training load chart: CTL, ATL and TSB over the last ${snapshot.days.length} days',
                    child: CustomPaint(
                      painter: _BanisterCurvesPainter(
                        days: snapshot.days,
                        projectedCtl: projection?.ctl,
                        projectedAtl: projection?.atl,
                        colorCyan: _neonCyan,
                        colorPink: _neonPink,
                        colorGold: _neonGold,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              _buildLegendDot(
                'CTL',
                _neonCyan,
                VisualStrokePattern.solid,
                VisualGlyphShape.hollowSquare,
              ),
              _buildLegendDot(
                'ATL',
                _neonPink,
                VisualStrokePattern.dashed,
                VisualGlyphShape.triangle,
              ),
              _buildLegendDot(
                'TSB',
                _neonGold,
                VisualStrokePattern.dotted,
                VisualGlyphShape.diamond,
              ),
              Text(
                'posledních ${snapshot.days.length} dní',
                style: const TextStyle(color: _textMuted, fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(
    String label,
    Color color,
    VisualStrokePattern pattern,
    VisualGlyphShape glyph,
  ) {
    return AccessibleLegendItem(
      swatch: VisualStrokeSwatch(
        color: color,
        pattern: pattern,
        glyph: glyph,
        width: 22,
        height: 10,
        strokeWidth: 2.0,
      ),
      label: label,
      textStyle: const TextStyle(
        color: _textMuted,
        fontSize: 9,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildPlannerCard(TrainingLoadSnapshot snapshot) {
    return _buildGlassmorphicCard(
      child: ValueListenableBuilder<int>(
        valueListenable: _plannerTick,
        builder: (context, _, _) {
          final projection = _projection;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'PLANNED TOMORROW SESSION (TSS)'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${_plannedFutureTss.toStringAsFixed(0)} TSS',
                    style: const TextStyle(
                      color: _neonGold,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Semantics(
                label: 'Planned tomorrow session TSS',
                child: AccessibleAdaptiveSlider(
                  label: 'Planned tomorrow session TSS',
                  semanticFormatterCallback: (double v) => '${v.round()} TSS',
                  activeColor: _neonGold,
                  inactiveColor: Colors.white.withValues(alpha: 0.05),
                  min: 0.0,
                  max: 250.0,
                  value: _plannedFutureTss.clamp(0.0, 250.0),
                  onChanged: (val) {
                    _plannedFutureTss = val;
                    _plannerTick.value++;
                  },
                ),
              ),
              if (projection != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Zítra by ses dostal na CTL ${projection.ctl.toStringAsFixed(1)}, '
                  'ATL ${projection.atl.toStringAsFixed(1)}, '
                  'formu ${projection.tsb >= 0 ? '+' : ''}${projection.tsb.toStringAsFixed(1)}'
                  '${snapshot.isAcwrReliable ? ' a ACWR ${projection.acwr.toStringAsFixed(2)}' : ''}.',
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tvůj průměr za posledních 7 dní je ${snapshot.acuteDailyAverage.toStringAsFixed(0)} TSS/den.',
                  style: const TextStyle(color: _textMuted, fontSize: 10),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildMetricsGrid(TrainingLoadSnapshot snapshot) {
    final tsb = snapshot.tsb;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                label: 'FITNESS (CTL)'.tr(),
                value: '${snapshot.ctl.toStringAsFixed(1)} TSS/d',
                caption: 'Dlouhodobý fitness st.',
                captionColor: _neonCyan,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                label: 'FATIGUE (ATL)'.tr(),
                value: '${snapshot.atl.toStringAsFixed(1)} TSS/d',
                caption: 'Krátkodobé přetížení',
                captionColor: _neonPink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                label: 'FORM (TSB BALANCE)'.tr(),
                value: '${tsb >= 0 ? '+' : ''}${tsb.toStringAsFixed(1)} TSS',
                valueColor: tsb >= 5.0 && tsb <= 25.0
                    ? _neonCyan
                    : (tsb < -15.0 ? _neonPink : _neonGold),
                caption: tsb >= 5.0 && tsb <= 25.0
                    ? 'Superkompenzační zóna'
                    : (tsb < -15.0 ? 'Aktivní únava' : 'Udržovací fáze'),
                captionColor: _neonGold,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                label: 'ACWR RATIO (GABBETT)'.tr(),
                value: snapshot.isAcwrReliable
                    ? snapshot.acwr.toStringAsFixed(2)
                    : '—',
                caption: snapshot.isAcwrReliable
                    ? 'Rizikový index přetížení'
                    : 'Potřebuje 4 týdny dat',
                captionColor: _neonCyan,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String label,
    required String value,
    required String caption,
    required Color captionColor,
    Color valueColor = Colors.white,
  }) {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(caption, style: TextStyle(color: captionColor, fontSize: 8)),
        ],
      ),
    );
  }

  Widget _buildAssessmentCard(TrainingLoadSnapshot snapshot) {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, color: _neonCyan, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'CO Z TOHO PLYNE'.tr(),
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: _plannerTick,
            builder: (context, _, _) => Text(
              _assessmentText(snapshot),
              style: const TextStyle(
                color: _textMuted,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _assessmentText(TrainingLoadSnapshot snapshot) {
    final tsb = snapshot.tsb;
    final planned = _plannedFutureTss.toStringAsFixed(0);
    final projection = _projection;

    if (!snapshot.isAcwrReliable) {
      return 'Zatím nemáš dost souvislé historie na to, aby mělo smysl mluvit o riziku přetížení. '
          'Aktuálně vidím ${snapshot.sessionCount} tréninků za ${snapshot.historyDays} dní a '
          '${snapshot.activeDaysLast28} aktivních dní za poslední 4 týdny. '
          'Kondice (CTL ${snapshot.ctl.toStringAsFixed(1)}) i únava (ATL ${snapshot.atl.toStringAsFixed(1)}) '
          'se počítají správně, ale ACWR bude vypovídající až po čtyřech týdnech pravidelného záznamu.';
    }

    if (snapshot.status == TrainingLoadStatus.danger) {
      return 'VAROVÁNÍ: ACWR ${snapshot.acwr.toStringAsFixed(2)} znamená, že poslední týden '
          '(${snapshot.acuteDailyAverage.toStringAsFixed(0)} TSS/den) výrazně přerostl tvůj měsíční základ '
          '(${snapshot.chronicDailyAverage.toStringAsFixed(0)} TSS/den). To je pásmo, kde podle Gabbettových dat '
          'stoupá riziko únavových zranění. Plánovaných $planned TSS by ratio '
          '${projection != null ? 'posunulo na ${projection.acwr.toStringAsFixed(2)}' : 'ještě zvýšilo'}. '
          'Rozumnější je zítra zůstat pod ${(snapshot.chronicDailyAverage * 0.8).toStringAsFixed(0)} TSS.';
    }

    if (snapshot.status == TrainingLoadStatus.overreaching) {
      return 'ACWR ${snapshot.acwr.toStringAsFixed(2)} je nad sweet spotem. Rampa je zatím zvládnutelná, '
          'ale další tvrdý den ji utáhne. Drž zítřek pod ${snapshot.chronicDailyAverage.toStringAsFixed(0)} TSS '
          'a nech ATL (${snapshot.atl.toStringAsFixed(1)}) klesnout k CTL (${snapshot.ctl.toStringAsFixed(1)}).';
    }

    if (tsb >= 5.0 && tsb <= 25.0) {
      return 'Forma ${tsb >= 0 ? '+' : ''}${tsb.toStringAsFixed(1)} TSS při CTL ${snapshot.ctl.toStringAsFixed(1)} '
          'znamená, že jsi vstřebal předchozí zátěž a únava klesla pod kondici. '
          'Tohle je okno, kdy dává smysl závodit nebo testovat osobní maximum. '
          'Udrž lehkou aktivaci, ať neztratíš ostrost.';
    }

    if (snapshot.status == TrainingLoadStatus.undertraining) {
      return 'ACWR ${snapshot.acwr.toStringAsFixed(2)} znamená, že poslední týden byl výrazně lehčí než tvůj měsíční základ. '
          'Pokud to není záměrný deload nebo taper, kondice (CTL ${snapshot.ctl.toStringAsFixed(1)}) začne klesat. '
          'Návrat kolem ${snapshot.chronicDailyAverage.toStringAsFixed(0)} TSS/den udrží základ bez rizika.';
    }

    return 'Zátěž je vstřebaná: ACWR ${snapshot.acwr.toStringAsFixed(2)} v sweet spotu, '
        'CTL ${snapshot.ctl.toStringAsFixed(1)}, ATL ${snapshot.atl.toStringAsFixed(1)}, '
        'forma ${tsb >= 0 ? '+' : ''}${tsb.toStringAsFixed(1)}. Záporná forma při stabilním ACWR je '
        'fyziologicky v pořádku — je to cena za rozvoj. Pokračuj v bloku a hlídej spánek a doplnění glykogenu.';
  }

  Widget _buildDataQualityCard(TrainingLoadSnapshot snapshot) {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ODKUD ČÍSLA POCHÁZEJÍ',
            style: TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${snapshot.sessionCount} tréninků · ${snapshot.historyDays} dní historie · '
            '${snapshot.activeDaysLast28}/28 aktivních dní · zátěž převážně ${_sourceLabel(snapshot.dominantSource)}',
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          if (snapshot.dominantSource == TrainingLoadSource.perceivedEffort ||
              snapshot.dominantSource == TrainingLoadSource.paceZone) ...[
            const SizedBox(height: 8),
            const Text(
              'Bez tepové frekvence se zátěž odhaduje z pocitové námahy — je to použitelné, ale hrubší. '
              'Připojení hrudního pásu nebo hodinek čísla výrazně zpřesní.',
              style: TextStyle(color: _textMuted, fontSize: 10, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

/// Draws the real CTL / ATL / TSB series produced by [TrainingLoadModel].
class _BanisterCurvesPainter extends CustomPainter {
  _BanisterCurvesPainter({
    required this.days,
    required this.projectedCtl,
    required this.projectedAtl,
    required this.colorCyan,
    required this.colorPink,
    required this.colorGold,
  });

  final List<TrainingLoadDay> days;
  final double? projectedCtl;
  final double? projectedAtl;
  final Color colorCyan;
  final Color colorPink;
  final Color colorGold;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;

    final width = size.width;
    final height = size.height;

    // The projected day is drawn as one extra step on the right.
    final hasProjection = projectedCtl != null && projectedAtl != null;
    final pointCount = days.length + (hasProjection ? 1 : 0);
    if (pointCount < 2) return;

    final ctlValues = <double>[
      ...days.map((day) => day.ctl),
      if (hasProjection) projectedCtl!,
    ];
    final atlValues = <double>[
      ...days.map((day) => day.atl),
      if (hasProjection) projectedAtl!,
    ];
    final tsbValues = <double>[
      for (var i = 0; i < ctlValues.length; i++) ctlValues[i] - atlValues[i],
    ];

    // A single vertical scale keeps CTL, ATL and TSB visually comparable.
    var maxValue = 0.0;
    for (final value in <double>[...ctlValues, ...atlValues]) {
      maxValue = math.max(maxValue, value);
    }
    var minTsb = 0.0;
    for (final value in tsbValues) {
      minTsb = math.min(minTsb, value);
    }
    final upper = math.max(maxValue * 1.15, 10.0);
    final lower = math.min(minTsb * 1.25, -10.0);
    final range = upper - lower;

    double xFor(int index) => width * (index / (pointCount - 1));
    double yFor(double value) => height - ((value - lower) / range) * height;

    // Zero line for TSB.
    final zeroY = yFor(0);
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(width, zeroY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..strokeWidth = 1.0,
    );

    // TSB filled band.
    final tsbPath = Path()..moveTo(0, zeroY);
    for (var i = 0; i < tsbValues.length; i++) {
      tsbPath.lineTo(xFor(i), yFor(tsbValues[i]));
    }
    tsbPath
      ..lineTo(xFor(tsbValues.length - 1), zeroY)
      ..close();
    canvas.drawPath(
      tsbPath,
      Paint()
        ..color = colorGold.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );

    _drawSeries(
      canvas,
      tsbValues,
      xFor,
      yFor,
      colorGold.withValues(alpha: 0.95),
      2.0,
      VisualStrokePattern.dotted,
      VisualGlyphShape.diamond,
      'TSB',
      width,
      height,
    );
    _drawSeries(
      canvas,
      atlValues,
      xFor,
      yFor,
      colorPink.withValues(alpha: 0.88),
      2.0,
      VisualStrokePattern.dashed,
      VisualGlyphShape.triangle,
      'ATL',
      width,
      height,
    );
    _drawSeries(
      canvas,
      ctlValues,
      xFor,
      yFor,
      colorCyan.withValues(alpha: 0.95),
      2.4,
      VisualStrokePattern.solid,
      VisualGlyphShape.hollowSquare,
      'CTL',
      width,
      height,
    );

    if (hasProjection) {
      // Mark where the logged history ends and the projection begins.
      final cursorX = xFor(days.length - 1);
      canvas.drawLine(
        Offset(cursorX, 0),
        Offset(cursorX, height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.2)
          ..strokeWidth = 1.0,
      );
      canvas.drawCircle(
        Offset(xFor(pointCount - 1), yFor(tsbValues.last)),
        4.5,
        Paint()..color = colorGold,
      );
    }
  }

  void _drawSeries(
    Canvas canvas,
    List<double> values,
    double Function(int) xFor,
    double Function(double) yFor,
    Color color,
    double strokeWidth,
    VisualStrokePattern pattern,
    VisualGlyphShape markerShape,
    String tag,
    double width,
    double height,
  ) {
    final path = Path()..moveTo(xFor(0), yFor(values[0]));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(xFor(i), yFor(values[i]));
    }
    drawPatternedPath(
      canvas,
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
      pattern,
    );
    final step = (values.length / 4).ceil().clamp(1, values.length);
    for (var i = 0; i < values.length; i += step) {
      drawVisualGlyph(
        canvas,
        Offset(xFor(i), yFor(values[i])),
        2.8,
        markerShape,
        color,
        strokeWidth: 1.2,
      );
    }
    final lastPt = Offset(xFor(values.length - 1), yFor(values.last));
    drawVisualGlyph(canvas, lastPt, 3.0, markerShape, color, strokeWidth: 1.2);
    drawLabelPill(
      canvas,
      Offset(
        (width - 18).clamp(20.0, width),
        lastPt.dy.clamp(8.0, height - 8.0),
      ),
      tag,
      backgroundColor: color.withValues(alpha: 0.90),
      textColor: const Color(0xFF06111F),
      fontSize: 7.5,
    );
  }

  @override
  bool shouldRepaint(covariant _BanisterCurvesPainter oldDelegate) {
    return oldDelegate.days != days ||
        oldDelegate.projectedCtl != projectedCtl ||
        oldDelegate.projectedAtl != projectedAtl;
  }
}
