import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import '../../services/screen_registry.dart';
import 'dart:async';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/haptic_service.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Professional Minimalist Unified Command Center Hub.
/// Organizes active v1 diagnostic modules and controllers
/// into clean, structured Apple-style hubs with category filtering.
class UnifiedCommandCenterHub extends StatefulWidget {
  final List<AppScreenItem> allCards;
  final List<String> pinnedCardIds;
  final Function(String) onCardTap;
  final Function(String) onCardLongPress;

  const UnifiedCommandCenterHub({
    super.key,
    required this.allCards,
    required this.pinnedCardIds,
    required this.onCardTap,
    required this.onCardLongPress,
  });

  @override
  State<UnifiedCommandCenterHub> createState() =>
      _UnifiedCommandCenterHubState();
}

class _UnifiedCommandCenterHubState extends State<UnifiedCommandCenterHub> {
  final Set<int> _expandedHubIndexes = <int>{0}; // Training expanded by default
  int _selectedCategoryFilter = 0; // 0 = All
  late Map<String, AppScreenItem> _cardMap;

  @override
  void initState() {
    super.initState();
    _cardMap = {for (final card in widget.allCards) card.onTapName: card};
  }

  @override
  void didUpdateWidget(UnifiedCommandCenterHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.allCards != widget.allCards) {
      _cardMap = {for (final card in widget.allCards) card.onTapName: card};
    }
  }

  List<({String label, int count, Color color})> _categoryTabs(
    BuildContext context,
  ) {
    final total = widget.allCards.length;
    return [
      (
        label: 'All modules'.tr(context),
        count: total,
        color: const Color(0xFF1C1C1E),
      ),
      (
        label: 'Training & Performance'.tr(context),
        count: _countIn(const [
          '_openTrainingPlan',
          '_openRecordActivity',
          '_openManualLog',
          '_openTrainingCalendar',
          '_openZoneCalibration',
          '_openChronicLoad',
          '_openCardioDrift',
          '_openSupercompensationTaper',
          '_openRacePredictor',
          '_openMapyRoutePlanner',
        ]),
        color: const Color(0xFFFF9F0A),
      ),
      (
        label: 'Nutrition & Metabolism'.tr(context),
        count: _countIn(const [
          '_openNutritionAutopilot',
          '_openFoodLog',
          '_openRecipeHub',
          '_openCustomFood',
          '_openRecipeBuilder',
          '_openBarcodeScanner',
          '_openNutritionRecommendation',
          '_openNutritionTips',
        ]),
        color: const Color(0xFF30D158),
      ),
      (
        label: 'Health & Wellness'.tr(context),
        count: _countIn(const [
          '_openWellnessDetail',
          '_openGymAnatomyAtlas',
          '_openSignals',
        ]),
        color: const Color(0xFF0A84FF),
      ),
      (
        label: 'Game & Career'.tr(context),
        count: _countIn(const [
          '_openGameWorld',
          '_openCareerHub',
          '_openGameShop',
          '_openSponsorScreen',
          '_openSeasonCalendar',
          '_openP2PWagerDuels',
          '_openEkgGuildRaid',
          '_openAiShadowDuel',
          '_openGuildFortress',
          '_openChallenges',
          '_openTalentTree',
          '_openGameTraining',
          '_openPhysioRehab',
          '_openRhythmRunner',
          '_openGameStats',
          '_openAchievementsScreen',
        ]),
        color: const Color(0xFFFFD60A),
      ),
      (
        label: 'Sharing'.tr(context),
        count: _countIn(const ['_openWeeklyAuraShare']),
        color: const Color(0xFF5856D6),
      ),
    ];
  }

  int _countIn(List<String> ids) =>
      ids.where((id) => _cardMap.containsKey(id)).length;

  @override
  Widget build(BuildContext context) {
    final categoryTabs = _categoryTabs(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Unified module hub'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFE5E5EA),
                        width: 0.8,
                      ),
                    ),
                    child: Semantics(
                      liveRegion: true,
                      container: true,
                      label: 'Category {category}: {count} shown'.trWith({
                        'category': categoryTabs[_selectedCategoryFilter].label,
                        'count': '{n} module|{n} modules|{n} modules'.trPlural(
                          _selectedCategoryFilter == 0
                              ? widget.allCards.length
                              : categoryTabs[_selectedCategoryFilter].count,
                          context,
                        ),
                      }, context),
                      child: ExcludeSemantics(
                        child: Text(
                          '{n} module|{n} modules|{n} modules'.trPlural(
                            _selectedCategoryFilter == 0
                                ? widget.allCards.length
                                : categoryTabs[_selectedCategoryFilter].count,
                            context,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'Access all diagnostic simulations, adaptive profiles, and system control units.'
                    .tr(context),
                style: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),

        // Horizontal Category Tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Semantics(
            role: SemanticsRole.tabBar,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: List.generate(categoryTabs.length, (index) {
                final tab = categoryTabs[index];
                final isSelected = _selectedCategoryFilter == index;

                return Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 12),
                  child: CyraFocusableTap(
                    semanticRole: SemanticsRole.tab,
                    selected: isSelected,
                    inMutuallyExclusiveGroup: true,
                    useMaterialInk: true,
                    enforceMinTargetSize: false,
                    onTap: () {
                      HapticService.selection();
                      setState(() {
                        _selectedCategoryFilter = index;
                        if (index > 0) {
                          _expandedHubIndexes.add(index - 1);
                        }
                      });
                      final visibleCount = index == 0
                          ? widget.allCards.length
                          : tab.count;
                      unawaited(
                        AccessibilityAnnouncer.announce(
                          context,
                          'Category {category}: {count} shown'.trWith({
                            'category': tab.label,
                            'count': '{n} module|{n} modules|{n} modules'
                                .trPlural(visibleCount, context),
                          }, context),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF1C1C1E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFE5E5EA),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (index > 0) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.white : tab.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            tab.label,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF1C1C1E),
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5.5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${tab.count}',
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF6E6E73),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),

        // Hub 0: Training & Sports Performance
        if (_shouldShowHub(0))
          _buildHubAccordion(
            index: 0,
            title: 'Training & Sports Performance'.tr(context),
            subtitle: 'Plans, recording, load, VDOT predictions, zones & pacing'
                .tr(context),
            itemCount: 13,
            icon: Icons.fitness_center_rounded,
            accent: const Color(0xFFFF9F0A),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Recording & Training Plans'.tr(context), [
                  _buildHubCardById('_openTrainingPlan'),
                  _buildHubCardById('_openActivityRecorder'),
                  _buildHubCardById('_openManualSessionEntry'),
                  _buildHubCardById('_openTrainingCalendar'),
                ]),
                _buildSubGroup('Load Analytics & Autopilot'.tr(context), [
                  _buildHubCardById('_openZoneCalibration'),
                  _buildHubCardById('_openAiAutopilot'),
                  _buildHubCardById('_openChronicLoad'),
                  _buildHubCardById('_openCardioDrift'),
                  _buildHubCardById('_openSupercompensationTaper'),
                ]),
                _buildSubGroup('Pacing & Routes'.tr(context), [
                  _buildHubCardById('_openRacePredictor'),
                  _buildHubCardById('_openAltitudeAcclimatization'),
                  _buildHubCardById('_openInteractivePacing'),
                  _buildHubCardById('_openShoewiseRoutePlanner'),
                ]),
              ],
            ),
          ),

        // Hub 1: Nutrition & Metabolism
        if (_shouldShowHub(1))
          _buildHubAccordion(
            index: 1,
            title: 'Nutrition & Metabolism'.tr(context),
            subtitle: 'Dashboard, cookbook, barcodes, CGM glucose, hydration'
                .tr(context),
            itemCount: 10,
            icon: Icons.restaurant_rounded,
            accent: const Color(0xFF30D158),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Nutrition Control & Recipes'.tr(context), [
                  _buildHubCardById('_openNutrition'),
                  _buildHubCardById('_openNutritionCategorySelector'),
                  _buildHubCardById('_openCookbook'),
                ]),
                _buildSubGroup('Custom Ingredients & Scanning'.tr(context), [
                  _buildHubCardById('_openCustomFoodBuilder'),
                  _buildHubCardById('_openRecipeBuilder'),
                  _buildHubCardById('_openBarcodeScanner'),
                ]),
                _buildSubGroup('Metabolic Telemetry & Hydration'.tr(context), [
                  _buildHubCardById('_openCgmGlucose'),
                  _buildHubCardById('_openHydrationOptimizer'),
                  _buildHubCardById('_openIntakeRecommendation'),
                  _buildHubCardById('_openNutritionTips'),
                ]),
              ],
            ),
          ),

        // Hub 2: Health, Sleep & Labs
        if (_shouldShowHub(2))
          _buildHubAccordion(
            index: 2,
            title: 'Health, Sleep & Labs'.tr(context),
            subtitle: 'Scientific Labs, sleep stages, HRV, lactate, DNA'.tr(
              context,
            ),
            itemCount: 11,
            icon: Icons.biotech_rounded,
            accent: const Color(0xFF0A84FF),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Sleep & Recovery'.tr(context), [
                  _buildHubCardById('_openSleep'),
                  _buildHubCardById('_openHrvTrendAnalysis'),
                  _buildHubCardById('_openWellnessDetail'),
                ]),
                _buildSubGroup('Scientific Simulations & Anatomy'.tr(context), [
                  _buildHubCardById('_openScientificLabs'),
                  _buildHubCardById('_openBiometricResonanceCore'),
                  _buildHubCardById('_openGymAnatomyAtlas'),
                ]),
                _buildSubGroup('Biochemistry & Metabolic Tests'.tr(context), [
                  _buildHubCardById('_openDnaGenotype'),
                  _buildHubCardById('_openLactateCortisol'),
                  _buildHubCardById('_openMuscleOxygenSimulator'),
                  _buildHubCardById('_openMetabolicZones'),
                  _buildHubCardById('_openSweatSodium'),
                ]),
              ],
            ),
          ),

        // Hub 3: Game, Career & Virtual World
        if (_shouldShowHub(3))
          _buildHubAccordion(
            index: 3,
            title: 'Game, Career & Virtual World'.tr(context),
            subtitle: '3D campus, career, P2P duels, guild raids, challenges'
                .tr(context),
            itemCount: 16,
            icon: Icons.sports_esports_rounded,
            accent: const Color(0xFFFFD60A),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Virtual World & Career'.tr(context), [
                  _buildHubCardById('_openGameWorld'),
                  _buildHubCardById('_openCareerHub'),
                  _buildHubCardById('_openGameShop'),
                  _buildHubCardById('_openSponsorScreen'),
                  _buildHubCardById('_openSeasonCalendar'),
                ]),
                _buildSubGroup('P2P Duels & Guild Arena'.tr(context), [
                  _buildHubCardById('_openP2PWagerDuels'),
                  _buildHubCardById('_openEkgGuildRaid'),
                  _buildHubCardById('_openAiShadowDuel'),
                  _buildHubCardById('_openGuildFortress'),
                ]),
                _buildSubGroup('Challenges, Skills & Stats'.tr(context), [
                  _buildHubCardById('_openChallenges'),
                  _buildHubCardById('_openTalentTree'),
                  _buildHubCardById('_openGameTraining'),
                  _buildHubCardById('_openPhysioRehab'),
                  _buildHubCardById('_openRhythmRunner'),
                  _buildHubCardById('_openGameStats'),
                  _buildHubCardById('_openAchievementsScreen'),
                ]),
              ],
            ),
          ),

        // Hub 4: Social & Community
        if (_shouldShowHub(4))
          _buildHubAccordion(
            index: 4,
            title: 'Social & Community'.tr(context),
            subtitle: 'Feed, club messages, Bio-Aura, story creator, watchlist'
                .tr(context),
            itemCount: 8,
            icon: Icons.share_rounded,
            accent: const Color(0xFF5856D6),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Community & Guild Life'.tr(context), [
                  _buildHubCardById('_openSocialFeed'),
                  _buildHubCardById('_openCommunity'),
                  _buildHubCardById('_openWeeklyAuraShare'),
                  _buildHubCardById('_openActivityStoryOverlay'),
                  _buildHubCardById('_openSocialHub'),
                ]),
                _buildSubGroup('Races & News'.tr(context), [
                  _buildHubCardById('_openRelayRace'),
                  _buildHubCardById('_openCombinedEvents'),
                  _buildHubCardById('_openNewsroom'),
                  _buildHubCardById('_openNewsWatchlist'),
                ]),
              ],
            ),
          ),

        // Hub 5: Adaptive Control, Autopilot & OS
        if (_shouldShowHub(5))
          _buildHubAccordion(
            index: 5,
            title: 'Adaptive Control, Autopilot & OS'.tr(context),
            subtitle:
                'Signals, protocols, revalidation, intervention queues, alert routing'
                    .tr(context),
            itemCount: 14,
            icon: Icons.settings_input_component_rounded,
            accent: const Color(0xFF30B0C7),
            builder: (context) => Column(
              children: [
                _buildSubGroup('Biometric Signals & Data'.tr(context), [
                  _buildHubCardById('_openSignals'),
                  _buildHubCardById('_openHealthRecords'),
                ]),
                _buildSubGroup('Decision Mechanisms & Rules'.tr(context), [
                  _buildHubCardById('_openProtocols'),
                ]),
                _buildSubGroup('Adaptive Planning & Calendar'.tr(context), [
                  _buildHubCardById('_openWeeklyOs'),
                  _buildHubCardById('_openWeeklyAutopilot'),
                  _buildHubCardById('_openDayPlanner'),
                  _buildHubCardById('_openClientPlanExport'),
                  _buildHubCardById('_openCoachWeek'),
                ]),
                _buildSubGroup('Trust & Feedback'.tr(context), [
                  _buildHubCardById('_openReviewInbox'),
                ]),
                _buildSubGroup('Experiments & Interventions'.tr(context), [
                  _buildHubCardById('_openPlanLoop'),
                ]),
                _buildSubGroup('Alerts & Global Settings'.tr(context), [
                  _buildHubCardById('_openAlertRouting'),
                  _buildHubCardById('_openAdaptiveAlerts'),
                  _buildHubCardById('_openSetup'),
                  _buildHubCardById('_openResources'),
                ]),
              ],
            ),
          ),
      ],
    );
  }

  bool _shouldShowHub(int hubIndex) {
    if (_selectedCategoryFilter == 0) return true;
    return _selectedCategoryFilter == hubIndex + 1;
  }

  Widget _buildHubAccordion({
    required int index,
    required String title,
    required String subtitle,
    required int itemCount,
    required IconData icon,
    required Color accent,
    required WidgetBuilder builder,
  }) {
    final isExpanded = _expandedHubIndexes.contains(index);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              expanded: isExpanded,
              onTap: () {
                HapticService.selection();
                setState(() {
                  if (isExpanded) {
                    _expandedHubIndexes.remove(index);
                  } else {
                    _expandedHubIndexes.add(index);
                  }
                });
              },
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                          width: 0.5,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: AppTheme.resolveLightForeground(
                          accent,
                          AppTheme.shellSurface,
                          tintAlpha: 0.12,
                          minRatio: 3.0,
                        ),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  '$itemCount',
                                  style: TextStyle(
                                    color: AppTheme.resolveLightForeground(
                                      accent,
                                      AppTheme.shellSurface,
                                      tintAlpha: 0.12,
                                      minRatio: 4.5,
                                    ),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: Color(0xFF6E6E73),
                              fontSize: 11.5,
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF6E6E73),
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: isExpanded
                  ? Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFE5E5EA), width: 0.8),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      child: builder(context),
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubGroup(String groupTitle, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 12, bottom: 8),
          child: Text(
            groupTitle.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 600 ? 2 : 1;
            final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: items
                  .map((item) => SizedBox(width: width, child: item))
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _buildHubCardById(String cardId) {
    final card =
        _cardMap[cardId] ??
        AppScreenItem(
          title: 'Unknown Module',
          subtitle: 'Could not resolve screen builder.',
          icon: Icons.error_outline_rounded,
          accent: Colors.red,
          builder: (context, _) => const SizedBox.shrink(),
          onTapName: cardId,
        );

    final isPinned = widget.pinnedCardIds.contains(cardId);

    return _HubModuleCard(
      card: card,
      isPinned: isPinned,
      onTap: () => widget.onCardTap(cardId),
      onTogglePin: () => widget.onCardLongPress(cardId),
    );
  }
}

/// Tactile Executive Module Card with Concentric Geometry & Micro-Feedback
class _HubModuleCard extends StatefulWidget {
  final AppScreenItem card;
  final bool isPinned;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  const _HubModuleCard({
    required this.card,
    required this.isPinned,
    required this.onTap,
    required this.onTogglePin,
  });

  @override
  State<_HubModuleCard> createState() => _HubModuleCardState();
}

class _HubModuleCardState extends State<_HubModuleCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final isPinned = widget.isPinned;

    return AnimatedScale(
      scale: _isPressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPinned
                ? card.accent.withValues(alpha: 0.45)
                : const Color(0xFFE5E5EA),
            width: isPinned ? 1.0 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: CyraFocusableTap(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) {
                  HapticService.selection();
                  setState(() => _isPressed = true);
                },
                onTapUp: (_) => setState(() => _isPressed = false),
                onTapCancel: () => setState(() => _isPressed = false),
                onTap: widget.onTap,
                onLongPress: () {
                  HapticService.medium();
                  widget.onTogglePin();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: card.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          card.icon,
                          color: AppTheme.resolveLightForeground(
                            card.accent,
                            AppTheme.shellBackground,
                            tintAlpha: 0.12,
                            minRatio: 3.0,
                          ),
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              card.title.tr(context),
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              card.subtitle.tr(context),
                              style: const TextStyle(
                                color: Color(0xFF6E6E73),
                                fontSize: 11,
                                letterSpacing: -0.1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Semantics(
              toggled: isPinned,
              child: IconButton(
                icon: Icon(
                  isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  color: isPinned
                      ? AppTheme.resolveLightForeground(
                          card.accent,
                          AppTheme.shellBackground,
                          minRatio: 3.0,
                        )
                      : AppTheme.lightDisclosureChevronColor,
                  size: 16,
                ),
                onPressed: () {
                  HapticService.selection();
                  widget.onTogglePin();
                },
                tooltip:
                    '${isPinned ? 'Unpin'.tr(context) : 'Pin'.tr(context)} ${card.title.tr(context)}',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
