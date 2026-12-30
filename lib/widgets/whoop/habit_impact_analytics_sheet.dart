import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/services.dart';

import 'habit_impact_journal_sheet.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';

/// Single item describing a habit's 30-day statistical correlation with WHOOP Recovery.
class HabitCorrelationData {
  final String key;
  final String title;
  final IconData icon;
  final int recoveryDeltaPercent; // e.g. -22 or +11
  final String impactHeadline; // e.g. "📉 -22 % průměrný propad regenerace"
  final String metricDetail; // e.g. "Noční RHR +4 bpm • HRV -18 ms"
  final String physiologicalExplanation;
  final int loggedDays30;
  final Color accentColor;
  final String category;

  const HabitCorrelationData({
    required this.key,
    required this.title,
    required this.icon,
    required this.recoveryDeltaPercent,
    required this.impactHeadline,
    required this.metricDetail,
    required this.physiologicalExplanation,
    required this.loggedDays30,
    this.accentColor = SovereignColors.recoveryEmerald,
    this.category = 'Regenerace',
  });

  bool get isPositive => recoveryDeltaPercent >= 0;
  Color get color =>
      isPositive ? SovereignColors.recoveryEmerald : SovereignColors.alertCoral;

  List<String> get metricPills => metricDetail
      .split('•')
      .map((s) {
        final trimmed = s.trim();
        return trimmed.replaceAllMapped(RegExp(r'\+?(-?\d+(?:\.\d+)?)\s*°C'), (
          m,
        ) {
          final delta = double.tryParse(m.group(1)!);
          if (delta == null) return m.group(0)!;
          return UnitPreferencesService.instance.formatTemperatureDelta(delta);
        });
      })
      .where((s) => s.isNotEmpty)
      .toList();
}

/// Minimalist Apple & WHOOP 4.0 compliant 30-day Habit Correlation Sheet.
/// Displays bidirectional bar chart and biometric evidence.
class HabitImpactAnalyticsSheet extends StatefulWidget {
  const HabitImpactAnalyticsSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.lightImpact();
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Habit impact analytics'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HabitImpactAnalyticsSheet(),
    );
  }

  static const List<HabitCorrelationData> defaultCorrelations = [
    HabitCorrelationData(
      key: 'alcohol',
      title: 'Alkohol večer předem',
      icon: Icons.local_bar_rounded,
      recoveryDeltaPercent: -22,
      impactHeadline: '-22 % průměrný propad regenerace (zvýšené noční RHR)',
      metricDetail:
          'Noční RHR: +4.2 bpm • HRV rMSSD: -19 ms • REM spánek: -38 %',
      physiologicalExplanation:
          'Etanol blokuje vazokonstrikční tonus, dehydratuje kardiovaskulární systém a vyvolává sympatickou tachykardii během celého spánkového cyklu.',
      loggedDays30: 8,
      accentColor: SovereignColors.alertCoral,
      category: 'Spánek & Toxiny',
    ),
    HabitCorrelationData(
      key: 'heavy_meal',
      title: 'Pozdní těžké jídlo',
      icon: Icons.restaurant_rounded,
      recoveryDeltaPercent: -9,
      impactHeadline: '-9 % snížení nočního HRV rMSSD',
      metricDetail:
          'HRV rMSSD: -9 ms • Noční tělesná teplota: +0.3 °C • Zpoždění SWS: 45 min',
      physiologicalExplanation:
          'Trávení makroživin a termogeneze zatěžují splanchnický oběh a brání parasympatické dominanci v první polovině noci.',
      loggedDays30: 12,
      accentColor: Color(0xFFFF8555),
      category: 'Trávení & Metabolismus',
    ),
    HabitCorrelationData(
      key: 'magnesium',
      title: 'Hořčík / Melatonin',
      icon: Icons.medication_liquid_rounded,
      recoveryDeltaPercent: 11,
      impactHeadline: '+11 % hluboký spánek a klidnější dechová frekvence',
      metricDetail:
          'HRV rMSSD: +11 ms • Dechová frekvence: -0.4 rpm • SWS hluboký spánek: +26 min',
      physiologicalExplanation:
          'Bisglycinát hořečnatý působí jako agonista GABA receptorů, uvolňuje napětí cévní stěny a prohlubuje fázi pomalých vln (SWS).',
      loggedDays30: 22,
      accentColor: SovereignColors.recoveryEmerald,
      category: 'Neuro-regenerace',
    ),
    HabitCorrelationData(
      key: 'cold_plunge',
      title: 'Studená sprcha / Otužování',
      icon: Icons.ac_unit_rounded,
      recoveryDeltaPercent: 7,
      impactHeadline: '+7 % ranní autonomní stabilita (HRV +8 ms)',
      metricDetail:
          'HRV rMSSD: +8 ms • Latence usnutí: 9 min • Klidový tep: -1.5 bpm',
      physiologicalExplanation:
          'Stimulace bloudivého nervu (nervus vagus) urychluje noční přechod do parasympatického stavu a zkracuje latenci usnutí.',
      loggedDays30: 18,
      accentColor: SovereignColors.strainCyan,
      category: 'Vagusová stimulace',
    ),
    HabitCorrelationData(
      key: 'screens',
      title: 'Modré světlo / Mobil v posteli',
      icon: Icons.smartphone_rounded,
      recoveryDeltaPercent: -8,
      impactHeadline: '-8 % zkrácení regeneračního spánkového okna',
      metricDetail:
          'Melatoninová suprese • Efektivita spánku: 81 % vs 89 % • SWS: -18 min',
      physiologicalExplanation:
          'Krátkovlnné modré fotony (460 nm) potlačují sekreci epifýzového melatoninu a zpožďují nástup cirkadiánní spánkové brány.',
      loggedDays30: 15,
      accentColor: SovereignColors.cardioPink,
      category: 'Cirkadiánní rytmus',
    ),
    HabitCorrelationData(
      key: 'caffeine',
      title: 'Kofein po 14:00',
      icon: Icons.coffee_rounded,
      recoveryDeltaPercent: -6,
      impactHeadline: '-6 % fragmentace nočního spánku',
      metricDetail:
          'Probuzení za noc: 3.4× • Lehký spánek: +14 % • Noční tep: +2.1 bpm',
      physiologicalExplanation:
          'Poločas rozpadu kofeinu je 5 až 7 hodin. Zbytkový kofein kompetitivně blokuje adenosinové A1/A2A receptory v mozkové kůře.',
      loggedDays30: 10,
      accentColor: SovereignColors.warningAmber,
      category: 'Centrální stimulace',
    ),
  ];

  @override
  State<HabitImpactAnalyticsSheet> createState() =>
      _HabitImpactAnalyticsSheetState();
}

class _HabitImpactAnalyticsSheetState extends State<HabitImpactAnalyticsSheet> {
  int _selectedFilterIndex = 0; // 0 = Vše, 1 = Pozitivní, 2 = Negativní

  List<HabitCorrelationData> get _filteredCorrelations {
    switch (_selectedFilterIndex) {
      case 1:
        return HabitImpactAnalyticsSheet.defaultCorrelations
            .where((item) => item.isPositive)
            .toList();
      case 2:
        return HabitImpactAnalyticsSheet.defaultCorrelations
            .where((item) => !item.isPositive)
            .toList();
      default:
        return HabitImpactAnalyticsSheet.defaultCorrelations;
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredCorrelations;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7).withValues(alpha: 0.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Minimalist Drag Handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Header Bar
                _buildHeader(context),
                const SizedBox(height: 18),

                // Executive Summary 3-Tile Highlight
                _buildExecutiveSummary(),
                const SizedBox(height: 18),

                // Segmented Filter Control
                _buildSegmentedFilter(),
                const SizedBox(height: 18),

                // Minimalist Bidirectional Bar Chart Card
                _buildMinimalistBarChart(list),
                const SizedBox(height: 24),

                // Section Title
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 14,
                      decoration: BoxDecoration(
                        color: SovereignColors.strainCyan,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'FYZIOLOGICKÝ DETAIL ZÁZNAMŮ',
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        color: Color(0xFF6C6C70),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Detailed Evidence Cards
                ...list.map(_buildHabitDetailCard),

                const SizedBox(height: 20),

                // Bottom Action to Log Today
                _buildBottomJournalAction(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: SovereignColors.strainCyan.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: SovereignColors.strainCyan.withValues(alpha: 0.25),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: SovereignColors.strainCyan,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'CYRA PULSE • BIOMETRICKÝ VLIV NÁVYKŮ',
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        color: SovereignColors.strainCyan,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                header: true,
                headingLevel: 2,
                child: const Text(
                  'Vliv návyků na regeneraci',
                  style: TextStyle(
                    fontFamily: 'SF Pro Display',
                    color: Color(0xFF1C1C1E),
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                '30denní statistická korelace s Recovery Score a HRV',
                style: TextStyle(
                  fontFamily: 'SF Pro Text',
                  color: Color(0xFF6C6C70),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Close',
          child: Semantics(
            button: true,
            label: 'Close',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.06),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.08),
                      width: 0.6,
                    ),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF1C1C1E),
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExecutiveSummary() {
    return Row(
      children: [
        Expanded(
          child: _buildSummaryMetricTile(
            label: 'MAX PŘÍNOS',
            value: '+11 %',
            sublabel: 'Hořčík / Melatonin',
            color: SovereignColors.recoveryEmerald,
            icon: Icons.trending_up_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildSummaryMetricTile(
            label: 'MAX PROPAD',
            value: '-22 %',
            sublabel: 'Alkohol večer',
            color: SovereignColors.alertCoral,
            icon: Icons.trending_down_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildSummaryMetricTile(
            label: 'HORIZONT',
            value: '30 dní',
            sublabel: '6 návyků v datech',
            color: SovereignColors.strainCyan,
            icon: Icons.query_stats_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryMetricTile({
    required String label,
    required String value,
    required String sublabel,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 13),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'SF Pro Text',
                  color: Color(0xFF6C6C70),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'SF Pro Display',
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'SF Pro Text',
              color: Color(0xFF6C6C70),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedFilter() {
    final filters = [
      ('Všechny (${HabitImpactAnalyticsSheet.defaultCorrelations.length})', 0),
      ('Pozitivní (2)', 1),
      ('Negativní (4)', 2),
    ];

    final activeFilterLabel = filters
        .firstWhere(
          (item) => item.$2 == _selectedFilterIndex,
          orElse: () => filters.first,
        )
        .$1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            color: const Color(0xFFE5E5EA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.04),
              width: 0.5,
            ),
          ),
          child: Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: filters.map((item) {
                final isSelected = _selectedFilterIndex == item.$2;
                return Expanded(
                  child: CyraFocusableTap(
                    selected: isSelected,
                    inMutuallyExclusiveGroup: true,
                    onTap: () {
                      if (!isSelected) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedFilterIndex = item.$2);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          item.$1,
                          style: TextStyle(
                            fontFamily: 'SF Pro Text',
                            color: isSelected
                                ? const Color(0xFF1C1C1E)
                                : const Color(0xFF6C6C70),
                            fontSize: 11.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': activeFilterLabel,
            'count': '{n} correlation|{n} correlations|{n} correlations'
                .trPlural(_filteredCorrelations.length, context),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }

  Widget _buildMinimalistBarChart(List<HabitCorrelationData> items) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'POSUN RECOVERY SCORE',
                style: TextStyle(
                  fontFamily: 'SF Pro Text',
                  color: Color(0xFF6C6C70),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              Row(
                children: [
                  _buildLegendIndicator(
                    SovereignColors.recoveryEmerald,
                    '+ Zlepšení',
                  ),
                  const SizedBox(width: 12),
                  _buildLegendIndicator(SovereignColors.alertCoral, '- Propad'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Axis markers
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  '-25 %',
                  style: TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: Color(0xFF636366),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '0 % (BÁZE)',
                  style: TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: AppTheme.shellMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '+25 %',
                  style: TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: Color(0xFF636366),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Render bars for each habit
          ...items.map(_buildBarRow),
        ],
      ),
    );
  }

  Widget _buildLegendIndicator(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'SF Pro Text',
            color: AppTheme.shellMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBarRow(HabitCorrelationData item) {
    const maxScalePercent = 25.0; // scale bars up to 25%
    final double fraction = (item.recoveryDeltaPercent.abs() / maxScalePercent)
        .clamp(0.06, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: item.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Center(
                      child: Icon(item.icon, size: 13, color: item.accentColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontFamily: 'SF Pro Text',
                      color: Color(0xFF1C1C1E),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '• ${item.loggedDays30}d',
                    style: const TextStyle(
                      fontFamily: 'SF Pro Text',
                      color: Color(0xFF6C6C70),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${item.isPositive ? '+' : ''}${item.recoveryDeltaPercent} %',
                  style: TextStyle(
                    fontFamily: 'SF Pro Display',
                    color: item.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),

          // Bidirectional Bar Visualizer
          SizedBox(
            height: 8,
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                final halfWidth = constraints.maxWidth / 2;
                final barWidth = halfWidth * fraction;

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Baseline track
                    Container(
                      width: double.infinity,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5E5EA),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),

                    // Zero centerline marker
                    Positioned(
                      left: halfWidth - 0.75,
                      child: Container(
                        width: 1.5,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),

                    // Active Bar with refined gradient
                    if (item.isPositive)
                      Positioned(
                        left: halfWidth,
                        child: Container(
                          width: barWidth,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: AppTheme.habitPositiveGradient,
                            ),
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(3.5),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: SovereignColors.recoveryEmerald
                                    .withValues(alpha: 0.30),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Positioned(
                        right: halfWidth,
                        child: Container(
                          width: barWidth,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: AppTheme.habitNegativeGradient,
                            ),
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(3.5),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: SovereignColors.alertCoral.withValues(
                                  alpha: 0.30,
                                ),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitDetailCard(HabitCorrelationData item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: item.accentColor.withValues(alpha: 0.12),
                  border: Border.all(
                    color: item.accentColor.withValues(alpha: 0.24),
                    width: 0.6,
                  ),
                ),
                child: Center(
                  child: Icon(item.icon, color: item.accentColor, size: 19),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              fontFamily: 'SF Pro Display',
                              color: Color(0xFF1C1C1E),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: item.color.withValues(alpha: 0.25),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                item.isPositive
                                    ? Icons.arrow_upward_rounded
                                    : Icons.arrow_downward_rounded,
                                color: item.color,
                                size: 11,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${item.isPositive ? '+' : ''}${item.recoveryDeltaPercent} %',
                                style: TextStyle(
                                  fontFamily: 'SF Pro Text',
                                  color: item.color,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.impactHeadline,
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        color: item.color.withValues(alpha: 0.95),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          item.category,
                          style: TextStyle(
                            fontFamily: 'SF Pro Text',
                            color: item.accentColor.withValues(alpha: 0.85),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '•',
                          style: TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Zaznamenáno v ${item.loggedDays30} ze 30 dní',
                          style: const TextStyle(
                            fontFamily: 'SF Pro Text',
                            color: AppTheme.shellMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Biometric Evidence Tags Wrap
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: item.metricPills.map((metric) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  metric,
                  style: const TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: Color(0xFF1C1C1E),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 10),

          // Physiological Explanation Box
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(10),
              border: Border(
                left: BorderSide(
                  color: item.accentColor.withValues(alpha: 0.6),
                  width: 2.5,
                ),
              ),
            ),
            child: Text(
              item.physiologicalExplanation,
              style: const TextStyle(
                fontFamily: 'SF Pro Text',
                color: Color(0xFF48484A),
                fontSize: 11.5,
                height: 1.42,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomJournalAction(BuildContext context) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.pop(context);
        HabitImpactJournalSheet.show(context);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF007AFF).withValues(alpha: 0.25),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.edit_note_rounded, color: Color(0xFF007AFF), size: 19),
            SizedBox(width: 8),
            Text(
              'Zaznamenat dnešní check-in návyků →',
              style: TextStyle(
                fontFamily: 'SF Pro Text',
                color: Color(0xFF1C1C1E),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
