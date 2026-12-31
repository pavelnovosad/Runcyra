import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/accessible_draggable_sheet.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import '../../models/nutrition_models.dart';
import '../../services/nutrition/performance_rules_service.dart';
import '../../localization/app_strings.dart';

class NutritionTipsScreen extends StatefulWidget {
  const NutritionTipsScreen({super.key});

  @override
  State<NutritionTipsScreen> createState() => _NutritionTipsScreenState();
}

class _NutritionTipsScreenState extends State<NutritionTipsScreen> {
  SportType _selectedSport = SportType.endurance;
  TrainingPhase _selectedPhase = TrainingPhase.build;
  bool _isTechMode = true;

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _accentBlue = Color(0xFF007AFF);
  static const Color _accentGreen = Color(0xFF248A3D);
  static const Color _accentAmber = Color(0xFFD97706);
  static const Color _trackOrange = Color(0xFFFF5E3A);

  Color get _mutedTextColor => _inkSecondary;
  Color get _activeAccent => _isTechMode ? _accentBlue : _accentGreen;

  @override
  Widget build(BuildContext context) {
    final ambient = Theme.of(context);
    final baseTheme = ambient.brightness == Brightness.light
        ? ambient
        : AppTheme.getTheme();
    final theme = _isTechMode
        ? _buildTechTheme(baseTheme)
        : _buildStandardTheme(baseTheme);
    final advice = PerformanceRulesService.getSportSpecificAdvice(
      _selectedSport,
    );
    final phaseAdvice = PerformanceRulesService.getPhaseAdvice(_selectedPhase);

    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: _bgGrouped,
        appBar: AppBar(
          backgroundColor: _bgGrouped,
          foregroundColor: _inkPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'Performance Nutrition Guide'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: _inkPrimary,
              ),
            ),
          ),
          actions: [
            Row(
              children: [
                Icon(
                  _isTechMode ? Icons.bolt_rounded : Icons.auto_awesome_rounded,
                  size: 18,
                  color: _activeAccent,
                ),
                Semantics(
                  label: 'Technical view'.tr(context),
                  child: Switch(
                    value: _isTechMode,
                    onChanged: (v) => setState(() => _isTechMode = v),
                    activeThumbColor: Colors.white,
                    activeTrackColor: _activeAccent,
                  ),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          children: [
            _buildOverviewDashboard(advice),
            const SizedBox(height: 20),
            _buildSportTypeSelector(),
            const SizedBox(height: 20),
            _buildGutTrainingSection(),
            const SizedBox(height: 20),
            _buildPeriodizationModule(phaseAdvice),
            const SizedBox(height: 20),
            _buildTimingSystem(),
            const SizedBox(height: 20),
            _buildSupplementLibrary(),
            const SizedBox(height: 20),
            _buildMicronutrientSection(),
            const SizedBox(height: 20),
            _buildBioenergeticsSection(),
            const SizedBox(height: 20),
            _buildStackBuilder(),
            const SizedBox(height: 20),
            _buildDecisionTree(),
            const SizedBox(height: 20),
            _buildRaceDayMode(),
            const SizedBox(height: 20),
            _buildEducationSection(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  ThemeData _buildStandardTheme(ThemeData base) {
    return base.copyWith(
      primaryColor: _accentGreen,
      scaffoldBackgroundColor: _bgGrouped,
      cardColor: _cardSurface,
      dividerColor: Colors.black.withValues(alpha: 0.08),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        color: _cardSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bgGrouped,
        foregroundColor: _inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }

  ThemeData _buildTechTheme(ThemeData baseTheme) {
    final base = baseTheme.copyWith(
      primaryColor: _accentBlue,
      scaffoldBackgroundColor: _bgGrouped,
      cardColor: _cardSurface,
      dividerColor: Colors.black.withValues(alpha: 0.08),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        color: _cardSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bgGrouped,
        elevation: 0,
        foregroundColor: _inkPrimary,
        surfaceTintColor: Colors.transparent,
      ),
    );
    final body = base.textTheme;
    return base.copyWith(
      textTheme: body.copyWith(
        displayLarge: body.displayLarge?.copyWith(fontWeight: FontWeight.w700),
        displayMedium: body.displayMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        displaySmall: body.displaySmall?.copyWith(fontWeight: FontWeight.w700),
        headlineLarge: body.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        headlineMedium: body.headlineMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildOverviewDashboard(Map<String, dynamic> advice) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PERFORMANCE FOCUS'.tr(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: _activeAccent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _selectedSport.displayName.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: _inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _activeAccent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _activeAccent.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.verified_user,
                    size: 20,
                    color: _activeAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              advice['focus'],
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                color: _inkPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(thickness: 0.5),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _buildStatusChip('INTENSITY: HIGH', Icons.speed, _trackOrange),
                _buildStatusChip(
                  'FUEL: ADEQUATE',
                  Icons.battery_charging_full,
                  _accentGreen,
                ),
              ],
            ),
            if (advice['insight'] != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _accentBlue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _accentBlue.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: _accentBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        advice['insight'],
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.accessibleBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (advice['simpleAdvice'] != null) ...[
              const SizedBox(height: 12),
              _buildQuickTake(advice['simpleAdvice']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuickTake(String text, {EdgeInsetsGeometry? margin}) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentAmber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline,
            size: 16,
            color: AppTheme.accessibleAmber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick take'.tr(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.accessibleAmber,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: _inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSportTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SELECT DISCIPLINE'.tr(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: _inkSecondary,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: SportType.values.map((type) {
                final isSelected = _selectedSport == type;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: CyraFocusableTap(
                    selected: isSelected,
                    checked: isSelected,
                    inMutuallyExclusiveGroup: true,
                    useMaterialInk: true,
                    enforceMinTargetSize: false,
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedSport = type),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _activeAccent : _cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? _activeAccent
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        type.displayName,
                        style: TextStyle(
                          color: isSelected ? Colors.white : _inkPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGutTrainingSection() {
    final protocol = PerformanceRulesService.getGutTrainingProtocol();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.restaurant, color: _trackOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Gut Training Protocol'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildProtocolRow('PHASE 1', protocol['Phase 1 (Week 1-2)']),
            const SizedBox(height: 12),
            _buildProtocolRow('PHASE 2', protocol['Phase 2 (Week 3-4)']),
            const SizedBox(height: 12),
            _buildProtocolRow('PHASE 3', protocol['Phase 3 (Week 5-6)']),
            const Divider(height: 32),
            if (protocol['simpleAdvice'] != null) ...[
              _buildQuickTake(
                protocol['simpleAdvice'],
                margin: const EdgeInsets.only(bottom: 12),
              ),
            ],
            Text(
              'EXPERT TIP: ${protocol['Pro Tip']}',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Colors.orangeAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProtocolRow(String phase, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 70,
          child: Text(
            phase,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 10,
              color: _mutedTextColor,
            ),
          ),
        ),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    );
  }

  Widget _buildPeriodizationModule(Map<String, dynamic> advice) {
    return Card(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        title: Text(
          'Periodization Module'.tr(),
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          'Current: {phase}'.trWith({'phase': _selectedPhase.displayName}),
          style: const TextStyle(fontSize: 12),
        ),
        leading: const Icon(
          Icons.calendar_view_month,
          color: Colors.purpleAccent,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: TrainingPhase.values
                        .map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(
                                p.displayName,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () =>
                                  setState(() => _selectedPhase = p),
                              backgroundColor: _selectedPhase == p
                                  ? Colors.purpleAccent.withValues(alpha: 0.2)
                                  : null,
                              side: BorderSide(
                                color: _selectedPhase == p
                                    ? Colors.purpleAccent
                                    : Colors.grey.withValues(alpha: 0.3),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _bgGrouped,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.flag, size: 16, color: _activeAccent),
                          const SizedBox(width: 8),
                          Text(
                            'PHASE GOAL'.tr(),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                              color: _activeAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        advice['goal'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        advice['focus'],
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                      if (advice['advice'] != null) ...[
                        const Divider(height: 30),
                        Text(
                          advice['advice'],
                          style: const TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (advice['simpleAdvice'] != null) ...[
                        const SizedBox(height: 12),
                        _buildQuickTake(
                          advice['simpleAdvice'],
                          margin: const EdgeInsets.only(top: 0),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimingSystem() {
    final timeline = PerformanceRulesService.getTimingTimeline();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ELITE TIMING ARCHITECTURE'.tr(),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            Widget buildCard(
              Map<String, dynamic> item, {
              required bool stacked,
            }) {
              return Container(
                width: stacked ? double.infinity : 280,
                margin: stacked
                    ? const EdgeInsets.only(bottom: 12)
                    : const EdgeInsets.only(right: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item['category'].toString().toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.accessibleBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item['title'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item['advice'],
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (item['simpleAdvice'] != null)
                          _buildQuickTake(
                            item['simpleAdvice'],
                            margin: const EdgeInsets.only(top: 8),
                          ),
                        if (stacked)
                          const SizedBox(height: 10)
                        else
                          const Spacer(),
                        const Divider(),
                        Row(
                          children: [
                            Icon(
                              Icons.help_outline,
                              size: 12,
                              color: _mutedTextColor,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item['why'],
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _mutedTextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            if (constraints.maxWidth < 360 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in timeline) buildCard(item, stacked: true),
                ],
              );
            }
            return SizedBox(
              height: 220,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: timeline.length,
                itemBuilder: (context, index) =>
                    buildCard(timeline[index], stacked: false),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSupplementLibrary() {
    final supplements = PerformanceRulesService.getSupplementLibrary();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  const Icon(Icons.science_outlined, color: _accentBlue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Level A Supplement Library'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...supplements.map(
              (s) => Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text(
                    s['name'],
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    s['category'],
                    style: TextStyle(fontSize: 11, color: _mutedTextColor),
                  ),
                  trailing: _buildStatusChip(
                    s['evidence'],
                    Icons.check_circle,
                    Colors.green,
                  ),
                  children: [
                    Container(
                      width: double.infinity,
                      color: _bgGrouped,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDetailRow('DOSAGE', s['dosage']),
                          _buildDetailRow('MECHANISM', s['mechanism']),
                          _buildDetailRow('TIMING', s['timing']),
                          if (s['simpleAdvice'] != null)
                            _buildQuickTake(
                              s['simpleAdvice'],
                              margin: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _accentBlue.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'PRO TIP: ${s['pro_tip']}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.accessibleBlue,
                                fontWeight: FontWeight.bold,
                              ),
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
        ),
      ),
    );
  }

  Widget _buildMicronutrientSection() {
    final micro = PerformanceRulesService.getMicronutrientStrategy();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.science, color: _trackOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Micronutrient Optimization'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ...micro.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e['key']!.toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                        color: Colors.redAccent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(e['value']!, style: const TextStyle(fontSize: 13)),
                    if (e['simpleAdvice'] != null)
                      _buildQuickTake(
                        e['simpleAdvice']!,
                        margin: const EdgeInsets.only(top: 6),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBioenergeticsSection() {
    final systems = PerformanceRulesService.getBioenergetics();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'BIOENERGETICS MAP'.tr(),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        ...systems.map(
          (s) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['title'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'Predominant in: ${s['duration']}',
                          style: TextStyle(
                            fontSize: 11,
                            color: _mutedTextColor,
                          ),
                        ),
                        if (s['simpleAdvice'] != null)
                          _buildQuickTake(
                            s['simpleAdvice'],
                            margin: const EdgeInsets.only(top: 8),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        s['fuel'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: AppTheme.accessibleBlue,
                        ),
                      ),
                      Text(
                        s['intensity'],
                        style: const TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 10,
              color: _mutedTextColor,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13, height: 1.2)),
        ],
      ),
    );
  }

  Widget _buildStackBuilder() {
    return Card(
      color: _cardSurface,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.layers_outlined, color: _accentBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Recommended Stacks'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStackItem(
              'POWER STACK',
              'Creatine + Caffeine + Sodium Bicarbonate',
            ),
            const SizedBox(height: 12),
            _buildStackItem(
              'ENDURANCE STACK',
              'Caffeine + Nitrates + Beta-Alanine',
            ),
            const SizedBox(height: 12),
            _buildStackItem('RECOVERY STACK', 'Whey + Tart Cherry + Magnesium'),
          ],
        ),
      ),
    );
  }

  Widget _buildStackItem(String title, String components) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgGrouped,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 10,
              color: AppTheme.accessibleBlue,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            components,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _inkPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecisionTree() {
    final nodes = PerformanceRulesService.getDecisionTree();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DECISION SUPPORT ENGINE'.tr(),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        ...nodes.entries.map(
          (e) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 8,
              ),
              title: Text(
                e.key,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
              leading: const Icon(
                Icons.priority_high,
                color: Colors.redAccent,
                size: 20,
              ),
              children: [
                ...e.value.map(
                  (v) => ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.arrow_forward_ios,
                      size: 10,
                      color: _mutedTextColor,
                    ),
                    title: Text(
                      _isTechMode ? (v['prof'] ?? '') : (v['simple'] ?? ''),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRaceDayMode() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.deepOrange, Colors.orange],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.deepOrange.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.flag, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 16),
              Text(
                'GAMEDAY PROTOCOL'.tr(),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '36h Carb Load Strategy'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEducationSection() {
    final modules = PerformanceRulesService.getEducationModules();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PERFORMANCE NUTRITION EDUCATION'.tr(),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).'
              .tr(),
          style: TextStyle(fontSize: 12, height: 1.35, color: _mutedTextColor),
        ),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: _activeAccent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.'
                        .tr(),
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: _inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth < 420 ? 1 : 2;
            final aspectRatio = crossAxisCount == 1 ? 2.7 : 1.75;
            Widget buildModuleCard(int index) {
              final module = modules[index];
              final icon = _educationIcon(module['id'] as String?);
              final keyPoints =
                  (module['keyPoints'] as List?)?.cast<String>() ??
                  const <String>[];

              return AspectRatio(
                aspectRatio: aspectRatio,
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  expand: true,
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _showEducationModule(module),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 18, color: _activeAccent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                module['title'] as String? ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: _inkPrimary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          module['subtitle'] as String? ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: _mutedTextColor,
                          ),
                        ),
                        const Spacer(),
                        if (keyPoints.isNotEmpty)
                          Text(
                            keyPoints.first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: _inkSecondary,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.open_in_new,
                              size: 14,
                              color: _activeAccent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Open module'.tr(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _activeAccent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            if (crossAxisCount == 1) {
              return Column(
                children: [
                  for (int index = 0; index < modules.length; index++) ...[
                    if (index > 0) const SizedBox(height: 12),
                    buildModuleCard(index),
                  ],
                ],
              );
            }

            return Column(
              children: [
                for (int row = 0; row < modules.length; row += 2) ...[
                  if (row > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: buildModuleCard(row)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: (row + 1 < modules.length)
                            ? buildModuleCard(row + 1)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  IconData _educationIcon(String? id) {
    switch (id) {
      case 'energy_availability':
        return Icons.battery_alert;
      case 'carbs':
        return Icons.local_fire_department;
      case 'protein':
        return Icons.fitness_center;
      case 'hydration':
        return Icons.water_drop;
      case 'supplements':
        return Icons.science;
      case 'race_week':
        return Icons.flag;
      default:
        return Icons.school;
    }
  }

  void _showEducationModule(Map<String, dynamic> module) {
    final title = module['title'] as String? ?? '';
    final subtitle = module['subtitle'] as String? ?? '';
    final keyPoints =
        (module['keyPoints'] as List?)?.cast<String>() ?? const <String>[];
    final actions =
        (module['actions'] as List?)?.cast<String>() ?? const <String>[];
    final numbers = (module['numbers'] as List?)?.cast<Map>() ?? const <Map>[];

    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: (module['title'] as String?)?.trim().isNotEmpty == true
          ? (module['title'] as String).trim()
          : 'Education module'.tr(context),
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return AccessibleDraggableSheet(
          showCloseButton: false,
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: _mutedTextColor),
                        tooltip: 'Close'.tr(),
                      ),
                    ],
                  ),
                  if (subtitle.isNotEmpty) ...[
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: _mutedTextColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (keyPoints.isNotEmpty) ...[
                    Text(
                      'Key Concepts'.tr(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...keyPoints.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 16,
                              color: _isTechMode
                                  ? const Color(0xFF38BDF8)
                                  : Colors.blue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                p,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (numbers.isNotEmpty) ...[
                    Text(
                      'Numbers to Remember'.tr(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...numbers.map(
                      (n) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _bgGrouped,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  (n['label'] as String? ?? '').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                    color: _mutedTextColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                n['value'] as String? ?? '',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (actions.isNotEmpty) ...[
                    Text(
                      'Action Steps'.tr(),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...actions.map(
                      (a) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.arrow_forward,
                              size: 16,
                              color: _mutedTextColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                a,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
