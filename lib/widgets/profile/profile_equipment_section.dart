import 'dart:async';
import '../cyra/modal_semantics_scope.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/accessibility_announcer.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../models/equipment_intelligence_models.dart';
import '../../models/user_profile.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/training_service.dart';
import '../../utils/numeric_form_validators.dart';
import '../whoop/shoe_cushioning_whoop_ring.dart';
import '../cyra/cyra_disclosure_toggle.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../theme/app_theme.dart';

/// Overhauled, high-performance, and visually stunning Equipment & Shoes section.
///
/// Features:
/// - Instant brand selection & 1-tap popular shoe presets (Vaporfly, Alphafly, Novablast, etc.)
/// - Full lifecycle management: Add, Edit, Delete, Retire, Reactivate, and Calibrate km
/// - Automatic role, plate, and wear detection with manual override
/// - Integrated WHOOP-grade foam cushioning decay & carbon plate stiffness telemetry
/// - Segmented category filtering (Road, Spikes, Bike, Retired) and smart sorting
/// - Direct navigation to Virtual Gear Analyzer and Shoe Insole Telemetry
class ProfileEquipmentSection extends StatefulWidget {
  final UserProfile profile;
  final EquipmentIntelligenceSnapshot equipmentSnapshot;
  final Map<String, EquipmentUsageSummary> equipmentStats;
  final VoidCallback onReloadProfile;
  final VoidCallback onOpenGameShop;

  const ProfileEquipmentSection({
    super.key,
    required this.profile,
    required this.equipmentSnapshot,
    required this.equipmentStats,
    required this.onReloadProfile,
    required this.onOpenGameShop,
  });

  @override
  State<ProfileEquipmentSection> createState() =>
      _ProfileEquipmentSectionState();
}

class _ProfileEquipmentSectionState extends State<ProfileEquipmentSection> {
  final UserProfileService _profileService = UserProfileService();

  // Filter & Search states
  String _selectedFilter =
      'all'; // 'all', 'shoes', 'spikes', 'bikes', 'retired'
  String _selectedSort =
      'distance_desc'; // 'distance_desc', 'distance_asc', 'health', 'recent', 'name'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;
  int _visibleEquipmentLimit = 20;

  // Rotation & Intelligence Guidelines toggle
  bool _showRotationGuidelines = false;

  // Expanded items for deep telemetry details
  final Set<String> _expandedEquipmentIds = {};

  // Unlinked external Strava gear IDs discovered on synced sessions
  List<
    ({
      String externalGearId,
      String? displayName,
      int sessionCount,
      double totalDistanceKm,
    })
  >
  _unlinkedExternalGear = const [];
  bool _dismissedUnlinkedGearBanner = false;

  // Memoized filtered/sorted equipment lists (recomputed only when inputs change)
  List<EquipmentItem>? _cachedSourceEquipment;
  Map<String, EquipmentUsageSummary>? _cachedEquipmentStats;
  String? _cachedFilter;
  String? _cachedSort;
  String? _cachedQuery;
  List<EquipmentItem> _cachedActiveEquipment = const [];
  List<EquipmentItem> _cachedRetiredEquipment = const [];
  List<EquipmentItem> _cachedDisplayedList = const [];

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    unawaited(_loadUnlinkedExternalGear());
  }

  Future<void> _loadUnlinkedExternalGear() async {
    try {
      final summaries = await TrainingService()
          .getUnlinkedExternalGearSummaries();
      if (!mounted) return;
      setState(() {
        _unlinkedExternalGear = summaries;
      });
    } catch (e) {
      debugPrint('[ProfileEquipmentSection] Failed to load unlinked gear: $e');
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _searchDebounceTimer?.cancel();
    if (val.trim().isEmpty) {
      if (_searchQuery.isEmpty) return;
      setState(() {
        _searchQuery = '';
        _visibleEquipmentLimit = 20;
      });
      return;
    }
    _searchDebounceTimer = Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _searchQuery == val) return;
      setState(() {
        _searchQuery = val;
        _visibleEquipmentLimit = 20;
      });
    });
  }

  void _ensureFilteredListsCached() {
    final allEquipment = widget.profile.equipment;
    final stats = widget.equipmentStats;
    final query = _searchQuery.trim().toLowerCase();
    if (identical(_cachedSourceEquipment, allEquipment) &&
        identical(_cachedEquipmentStats, stats) &&
        _cachedFilter == _selectedFilter &&
        _cachedSort == _selectedSort &&
        _cachedQuery == query) {
      return;
    }

    final activeEquipment = allEquipment
        .where((e) => !e.isRetired)
        .toList(growable: false);
    final retiredEquipment = allEquipment
        .where((e) => e.isRetired)
        .toList(growable: false);

    List<EquipmentItem> displayedList;
    switch (_selectedFilter) {
      case 'shoes':
        displayedList = activeEquipment
            .where((e) => e.category == EquipmentCategory.runningShoes)
            .toList();
        break;
      case 'spikes':
        displayedList = activeEquipment
            .where((e) => e.category == EquipmentCategory.spikes)
            .toList();
        break;
      case 'bikes':
        displayedList = activeEquipment
            .where((e) => e.category == EquipmentCategory.bike)
            .toList();
        break;
      case 'retired':
        displayedList = List<EquipmentItem>.from(retiredEquipment);
        break;
      case 'all':
      default:
        displayedList = List<EquipmentItem>.from(activeEquipment);
        break;
    }

    if (query.isNotEmpty) {
      displayedList = displayedList.where((item) {
        final nameMatch = item.name.toLowerCase().contains(query);
        final brandMatch =
            item.brand?.displayName.toLowerCase().contains(query) ?? false;
        final notesMatch = item.notes?.toLowerCase().contains(query) ?? false;
        return nameMatch || brandMatch || notesMatch;
      }).toList();
    }

    displayedList.sort((a, b) {
      final statsA = _getUsageSummary(a);
      final statsB = _getUsageSummary(b);

      switch (_selectedSort) {
        case 'distance_asc':
          return statsA.displayDistanceKm.compareTo(statsB.displayDistanceKm);
        case 'health':
          return statsB.cushioningIntegrity.compareTo(
            statsA.cushioningIntegrity,
          );
        case 'recent':
          final dateA = statsA.lastUsedAt ?? a.addedAt;
          final dateB = statsB.lastUsedAt ?? b.addedAt;
          return dateB.compareTo(dateA);
        case 'name':
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'distance_desc':
        default:
          return statsB.displayDistanceKm.compareTo(statsA.displayDistanceKm);
      }
    });

    _cachedSourceEquipment = allEquipment;
    _cachedEquipmentStats = stats;
    _cachedFilter = _selectedFilter;
    _cachedSort = _selectedSort;
    _cachedQuery = query;
    _cachedActiveEquipment = activeEquipment;
    _cachedRetiredEquipment = retiredEquipment;
    _cachedDisplayedList = List<EquipmentItem>.unmodifiable(displayedList);
  }

  @override
  Widget build(BuildContext context) {
    final allEquipment = widget.profile.equipment;
    if (allEquipment.isEmpty) {
      return _buildEmptyLockerCard();
    }

    _ensureFilteredListsCached();
    final activeEquipment = _cachedActiveEquipment;
    final retiredEquipment = _cachedRetiredEquipment;
    final displayedList = _cachedDisplayedList;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Premium Summary & Intelligence Hub
        _buildLockerOverviewHub(
          activeEquipment: activeEquipment,
          retiredEquipment: retiredEquipment,
        ),
        const SizedBox(height: 18),

        // 2. Intelligence Signals & Rotation Guidelines
        _buildIntelligenceAndGuidelinesSection(),
        const SizedBox(height: 18),

        // 2b. Dismissible Unlinked Strava Gear Banner
        if (_unlinkedExternalGear.isNotEmpty &&
            !_dismissedUnlinkedGearBanner) ...[
          _buildUnlinkedExternalGearBanner(),
          const SizedBox(height: 16),
        ],

        // 3. Category Filter Tabs & Search / Sort Bar
        _buildFilterAndSortBar(
          activeEquipment: activeEquipment,
          retiredEquipment: retiredEquipment,
        ),
        const SizedBox(height: 16),

        // 4. Equipment List (bounded initial batch to avoid eager layout of large lockers)
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': _selectedFilter,
            'count': '{n} item|{n} items|{n} items'.trPlural(
              displayedList.length,
              context,
            ),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
        if (displayedList.isEmpty)
          _buildNoFilteredResults()
        else ...[
          for (final item in displayedList.take(_visibleEquipmentLimit))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildEquipmentTile(item),
            ),
          if (displayedList.length > _visibleEquipmentLimit)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Center(
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _visibleEquipmentLimit += 20;
                  }),
                  icon: const Icon(Icons.expand_more_rounded),
                  label: Text(
                    'Show more ({count})'.trWith({
                      'count':
                          '${displayedList.length - _visibleEquipmentLimit}',
                    }, context),
                  ),
                ),
              ),
            ),
        ],

        const SizedBox(height: 12),

        // 5. Quick Add Button at bottom of list
        _buildBottomAddButton(),
      ],
    );
  }

  // ===========================================================================
  // SUMMARY OVERVIEW HUB
  // ===========================================================================

  Widget _buildLockerOverviewHub({
    required List<EquipmentItem> activeEquipment,
    required List<EquipmentItem> retiredEquipment,
  }) {
    final totalTrackedDistance =
        widget.equipmentSnapshot.totalTrackedDistanceKm;
    final gearInRotation = widget.equipmentSnapshot.gearInRotation;
    final runningShoesCount = activeEquipment
        .where(
          (e) =>
              e.category == EquipmentCategory.runningShoes ||
              e.category == EquipmentCategory.spikes,
        )
        .length;

    // Calculate average foam health for active shoes
    double avgCushioning = 1.0;
    final activeShoes = activeEquipment.where(
      (e) =>
          e.category == EquipmentCategory.runningShoes ||
          e.category == EquipmentCategory.spikes,
    );
    if (activeShoes.isNotEmpty) {
      double sum = 0;
      for (final shoe in activeShoes) {
        final stats = _getUsageSummary(shoe);
        sum += stats.cushioningIntegrity;
      }
      avgCushioning = sum / activeShoes.length;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFF2563EB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.inventory_2_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Equipment & Shoes'.tr(),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1C1C1E),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Mileage tracking, foam fatigue & shoe rotation'.tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 4 Main Metric Counters
          Row(
            children: [
              Expanded(
                child: _buildMetricMiniCard(
                  label: 'Active pairs',
                  value: '$runningShoesCount',
                  icon: Icons.directions_run_rounded,
                  accentColor: const Color(0xFF007AFF),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricMiniCard(
                  label: UnitPreferencesService.instance.isImperial
                      ? 'Total mi'
                      : 'Total km',
                  value: UnitPreferencesService.instance.formatDistance(
                    totalTrackedDistance,
                    decimals: 0,
                  ),
                  icon: Icons.straighten_rounded,
                  accentColor: const Color(0xFF34C759),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMetricMiniCard(
                  label: 'In rotation',
                  value: '{n} pair|{n} pairs|{n} pairs'.trPlural(
                    gearInRotation,
                  ),
                  icon: Icons.autorenew_rounded,
                  accentColor: const Color(0xFFFF9500),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricMiniCard(
                  label: 'Avg cushioning',
                  value: '${(avgCushioning * 100).toStringAsFixed(0)}%',
                  icon: Icons.speed_rounded,
                  accentColor: avgCushioning > 0.65
                      ? const Color(0xFF34C759)
                      : (avgCushioning > 0.40
                            ? const Color(0xFFFF9500)
                            : const Color(0xFFFF3B30)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Action Shortcuts Strip
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: _showAddEquipmentSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFF007AFF),
                  ),
                  iconColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFF007AFF),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ).withDualContrastFocus(),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(
                  'Add gear'.tr(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              CyraDisclosureToggle(
                isExpanded: _showRotationGuidelines,
                child: IconButton.outlined(
                  tooltip: 'Shoe rotation guidelines'.tr(),
                  onPressed: () {
                    setState(() {
                      _showRotationGuidelines = !_showRotationGuidelines;
                    });
                  },
                  icon: Icon(
                    _showRotationGuidelines
                        ? Icons.lightbulb_rounded
                        : Icons.lightbulb_outline_rounded,
                    color: AppTheme.resolveLightStatusTone(
                      const Color(0xFFFF9500),
                      surface: AppTheme.shellBackground,
                      isNonText: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricMiniCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: AppTheme.resolveLightStatusTone(
                accentColor,
                surface: AppTheme.shellBackground,
                tintAlpha: 0.14,
                isNonText: true,
              ),
              size: 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.tr(),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // INTELLIGENCE & GUIDELINES
  // ===========================================================================

  Widget _buildIntelligenceAndGuidelinesSection() {
    final signals = widget.equipmentSnapshot.signals;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_showRotationGuidelines) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF5856D6).withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.science_rounded,
                      color: Color(0xFF5856D6),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Science-based shoe rotation'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close'.tr(context),
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                        color: Color(0xFF6C6C70),
                      ),
                      onPressed: () =>
                          setState(() => _showRotationGuidelines = false),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildGuidelineRow(
                  icon: Icons.shield_outlined,
                  title: 'Up to 39% fewer injuries'.tr(),
                  detail:
                      'Rotating 2+ different shoe models varies loading on the plantar fascia, knees, and Achilles tendons.'
                          .tr(),
                ),
                const SizedBox(height: 10),
                _buildGuidelineRow(
                  icon: Icons.hourglass_empty_rounded,
                  title: 'Foam decompression (24–48 h recovery)'.tr(),
                  detail:
                      'PEBAX and EVA foams need time to decompress between runs, extending lifespan by up to {distance}.'
                          .trWith({
                            'distance': UnitPreferencesService.instance
                                .formatDistance(150, decimals: 0),
                          }),
                ),
                const SizedBox(height: 10),
                _buildGuidelineRow(
                  icon: Icons.bolt_outlined,
                  title: 'Save carbon-plated shoes for races'.tr(),
                  detail:
                      'Stiff carbon plates put extra load on calves and feet. Use cushioned non-plated trainers for easy miles.'
                          .tr(),
                ),
              ],
            ),
          ),
        ],

        // Signals list
        if (signals.isNotEmpty) ...[
          ...signals.take(3).map((signal) {
            final accent = _getSignalAccent(signal.tone);
            final icon = _getSignalIcon(signal.tone);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: accent.withValues(alpha: 0.25),
                  width: 0.8,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      color: AppTheme.resolveLightStatusTone(
                        accent,
                        surface: AppTheme.shellSurface,
                        tintAlpha: 0.14,
                        isNonText: true,
                      ),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          signal.title.tr(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          signal.detail.tr(),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildGuidelineRow({
    required IconData icon,
    required String title,
    required String detail,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF5856D6), size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getSignalAccent(EquipmentIntelligenceSignalTone tone) {
    switch (tone) {
      case EquipmentIntelligenceSignalTone.stable:
        return const Color(0xFF10B981);
      case EquipmentIntelligenceSignalTone.opportunity:
        return const Color(0xFF38BDF8);
      case EquipmentIntelligenceSignalTone.warning:
        return const Color(0xFFF59E0B);
    }
  }

  IconData _getSignalIcon(EquipmentIntelligenceSignalTone tone) {
    switch (tone) {
      case EquipmentIntelligenceSignalTone.stable:
        return Icons.verified_rounded;
      case EquipmentIntelligenceSignalTone.opportunity:
        return Icons.auto_graph_rounded;
      case EquipmentIntelligenceSignalTone.warning:
        return Icons.warning_amber_rounded;
    }
  }

  // ===========================================================================
  // FILTER, SEARCH & SORT BAR
  // ===========================================================================

  Widget _buildFilterAndSortBar({
    required List<EquipmentItem> activeEquipment,
    required List<EquipmentItem> retiredEquipment,
  }) {
    final shoesCount = activeEquipment
        .where((e) => e.category == EquipmentCategory.runningShoes)
        .length;
    final spikesCount = activeEquipment
        .where((e) => e.category == EquipmentCategory.spikes)
        .length;
    final bikesCount = activeEquipment
        .where((e) => e.category == EquipmentCategory.bike)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Pill Buttons (Horizontal Scroll)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: [
                _buildFilterChip(
                  'all',
                  '${'All'.tr()} (${activeEquipment.length})',
                ),
                const SizedBox(width: 8),
                if (shoesCount > 0 || _selectedFilter == 'shoes') ...[
                  _buildFilterChip(
                    'shoes',
                    '👟 ${'Running'.tr()} ($shoesCount)',
                  ),
                  const SizedBox(width: 8),
                ],
                if (spikesCount > 0 || _selectedFilter == 'spikes') ...[
                  _buildFilterChip(
                    'spikes',
                    '⚡ ${'Spikes'.tr()} ($spikesCount)',
                  ),
                  const SizedBox(width: 8),
                ],
                if (bikesCount > 0 || _selectedFilter == 'bikes') ...[
                  _buildFilterChip('bikes', '🚲 ${'Bikes'.tr()} ($bikesCount)'),
                  const SizedBox(width: 8),
                ],
                if (retiredEquipment.isNotEmpty || _selectedFilter == 'retired')
                  _buildFilterChip(
                    'retired',
                    '📦 ${'Retired'.tr()} (${retiredEquipment.length})',
                    isMuted: true,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Search Field and Sort Action Row
        Row(
          children: [
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.inputBorderColor),
                ),
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Search model, brand, notes'.tr(),
                    labelStyle: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 11.5,
                    ),
                    hintText: '${'Search model, brand, notes'.tr()}...',
                    hintStyle: AppTheme.lightHintStyle(fontSize: 12.5),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: Color(0xFF8E8E93),
                    ),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (context, value, _) {
                        if (value.text.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return IconButton(
                          tooltip: 'Clear'.tr(context),
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchDebounceTimer?.cancel();
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _visibleEquipmentLimit = 20;
                            });
                            unawaited(
                              AccessibilityAnnouncer.announce(
                                context,
                                'Selection cleared'.tr(context),
                              ),
                            );
                          },
                        );
                      },
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Sort equipment'.tr(context),
              initialValue: _selectedSort,
              icon: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.inputBorderColor),
                ),
                child: const Icon(
                  Icons.sort_rounded,
                  color: AppTheme.accessibleBlue,
                  size: 20,
                ),
              ),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
              ),
              onSelected: (val) {
                setState(() => _selectedSort = val);
                unawaited(
                  AccessibilityAnnouncer.announce(
                    context,
                    'Sorted by {sort}'.trWith({'sort': val}, context),
                  ),
                );
              },
              itemBuilder: (context) {
                final du = UnitPreferencesService.instance.distanceUnit;
                return [
                  PopupMenuItem(
                    value: 'distance_desc',
                    child: Text('${'Highest mileage'.tr()} ($du ↓)'),
                  ),
                  PopupMenuItem(
                    value: 'distance_asc',
                    child: Text('${'Lowest mileage'.tr()} ($du ↑)'),
                  ),
                  PopupMenuItem(
                    value: 'health',
                    child: Text('Cushioning / foam health'.tr()),
                  ),
                  PopupMenuItem(
                    value: 'recent',
                    child: Text('Recently used'.tr()),
                  ),
                  PopupMenuItem(
                    value: 'name',
                    child: Text('Alphabetical (A–Z)'.tr()),
                  ),
                ];
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilterChip(
    String filterId,
    String label, {
    bool isMuted = false,
  }) {
    final isSelected = _selectedFilter == filterId;
    return CyraFocusableTap(
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      useMaterialInk: true,
      enforceMinTargetSize: false,
      onTap: () => setState(() => _selectedFilter = filterId),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accessibleBlue : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppTheme.accessibleBlue
                : AppTheme.inputBorderColor,
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? Colors.white
                : (isMuted ? AppTheme.shellMuted : const Color(0xFF1C1C1E)),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // EQUIPMENT TILE CARD
  // ===========================================================================

  Widget _buildEquipmentTile(EquipmentItem item) {
    final stats = _getUsageSummary(item);
    final isExpanded = _expandedEquipmentIds.contains(item.id);
    final brandDesign = _getBrandDesign(item.brand);

    // Mileage & progress calculation
    final maxDist = item.effectiveMaxDistanceKm;
    final displayKm = stats.displayDistanceKm;
    final wearRatio = (displayKm / maxDist).clamp(0.0, 1.5);
    final remainingKm = math.max(0.0, maxDist - displayKm);

    // Progress bar color based on wear
    final Color rawProgressColor;
    if (wearRatio >= 1.0) {
      rawProgressColor = const Color(0xFFFF3B30);
    } else if (wearRatio >= 0.80) {
      rawProgressColor = const Color(0xFFFF9500);
    } else if (wearRatio >= 0.50) {
      rawProgressColor = const Color(0xFF007AFF);
    } else {
      rawProgressColor = const Color(0xFF34C759);
    }
    final Color progressColor = AppTheme.resolveLightStatusTone(
      rawProgressColor,
      surface: AppTheme.shellBackground,
      isNonText: true,
    );
    final Color progressTextColor = AppTheme.resolveLightStatusTone(
      rawProgressColor,
      surface: AppTheme.shellBackground,
    );

    final isPlated = item.isCarbonPlated == true || stats.isCarbonPlated;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isDefault
              ? const Color(0xFFFF9500).withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.06),
          width: item.isDefault ? 1.4 : 0.8,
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
          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Branded Avatar
                _buildBrandBadgeAvatar(item, brandDesign),
                const SizedBox(width: 14),

                // Name & Brand & Badges
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Model name
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),

                      // Brand & Subtitle
                      Text(
                        item.brand?.displayName ?? 'Custom model'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Badges Wrap
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          // Role Badge
                          _buildBadgePill(
                            label: item.roleDisplayName,
                            color: brandDesign.accentColor,
                            icon: item.category == EquipmentCategory.bike
                                ? Icons.directions_bike_rounded
                                : (item.category == EquipmentCategory.spikes
                                      ? Icons.bolt_rounded
                                      : Icons.directions_run_rounded),
                          ),

                          // Carbon Plate Badge
                          if (isPlated)
                            _buildBadgePill(
                              label: '⚡ Karbon',
                              color: const Color(0xFF38BDF8),
                              isSubtle: true,
                            ),

                          // 1-Tap Default Toggle
                          if (!item.isRetired)
                            CyraFocusableTap(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                if (item.isDefault) {
                                  _removeDefault(item);
                                } else {
                                  _setDefault(item);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: item.isDefault
                                      ? const Color(
                                          0xFFFF9500,
                                        ).withValues(alpha: 0.16)
                                      : const Color(0xFFF2F2F7),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: item.isDefault
                                        ? AppTheme.accessibleAmber
                                        : AppTheme.inputBorderColor,
                                    width: item.isDefault ? 1.0 : 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      item.isDefault
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 13,
                                      color: AppTheme.accessibleAmber,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      item.isDefault
                                          ? 'Default'.tr()
                                          : 'Set default'.tr(),
                                      style: const TextStyle(
                                        color: AppTheme.accessibleAmber,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // Retired Badge
                          if (item.isRetired)
                            _buildBadgePill(
                              label: 'Retired'.tr(),
                              color: const Color(0xFF6C6C70),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Actions Menu Button
                PopupMenuButton<String>(
                  tooltip: 'Equipment item actions'.tr(context),
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: Color(0xFF6C6C70),
                  ),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case 'quick_km':
                        _showQuickAddDistanceSheet(item);
                        break;
                      case 'edit':
                        _showEditEquipmentSheet(item);
                        break;
                      case 'toggle_default':
                        if (item.isDefault) {
                          _removeDefault(item);
                        } else {
                          _setDefault(item);
                        }
                        break;
                      case 'retire':
                        _retireItem(item);
                        break;
                      case 'reactivate':
                        _reactivateItem(item);
                        break;
                      case 'delete':
                        _confirmDelete(item);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'quick_km',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.add_road_rounded,
                            size: 18,
                            color: AppTheme.accessibleBlue,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${'Add distance'.tr()} (+ ${UnitPreferencesService.instance.distanceUnit})',
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: const [
                          Icon(
                            Icons.edit_rounded,
                            size: 18,
                            color: Color(0xFF6C6C70),
                          ),
                          SizedBox(width: 10),
                          Text('Upravit parametry'),
                        ],
                      ),
                    ),
                    if (!item.isRetired)
                      PopupMenuItem(
                        value: 'toggle_default',
                        child: Row(
                          children: [
                            Icon(
                              item.isDefault
                                  ? Icons.star_border_rounded
                                  : Icons.star_rounded,
                              size: 18,
                              color: AppTheme.accessibleAmber,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              item.isDefault
                                  ? 'Remove Default'.tr()
                                  : 'Set as Default'.tr(),
                            ),
                          ],
                        ),
                      ),
                    if (!item.isRetired)
                      PopupMenuItem(
                        value: 'retire',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.archive_outlined,
                              size: 18,
                              color: AppTheme.accessibleAmber,
                            ),
                            const SizedBox(width: 10),
                            Text('Retire to archive'.tr()),
                          ],
                        ),
                      )
                    else
                      PopupMenuItem(
                        value: 'reactivate',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.unarchive_rounded,
                              size: 18,
                              color: AppTheme.accessibleGreen,
                            ),
                            const SizedBox(width: 10),
                            Text('Restore to active'.tr()),
                          ],
                        ),
                      ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppTheme.resolveLightStatusTone(
                              const Color(0xFFEF4444),
                              surface: AppTheme.shellSurface,
                              isNonText: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Delete gear'.tr(),
                            style: TextStyle(
                              color: AppTheme.resolveLightStatusTone(
                                const Color(0xFFEF4444),
                                surface: AppTheme.shellSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Mileage Progress Section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      UnitPreferencesService.instance.formatDistance(
                        displayKm,
                        decimals: 1,
                      ),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      wearRatio >= 1.0
                          ? 'Recommended to retire ({pct}%)'.trWith({
                              'pct': (wearRatio * 100).toStringAsFixed(0),
                            })
                          : '{distance} left (approx. {weeks} weeks)'.trWith({
                              'distance': UnitPreferencesService.instance
                                  .formatDistance(remainingKm, decimals: 0),
                              'weeks': (remainingKm / 35.0)
                                  .clamp(0.5, 52)
                                  .toStringAsFixed(1),
                            }),
                      style: TextStyle(
                        color: wearRatio >= 1.0
                            ? AppTheme.resolveLightStatusTone(
                                const Color(0xFFFF3B30),
                                surface: AppTheme.shellSurface,
                              )
                            : const Color(0xFF6C6C70),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),

                // Smooth Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: wearRatio.clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppTheme.progressTrackColor,
                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                    semanticsLabel: item.name,
                  ),
                ),
                const SizedBox(height: 12),

                // 4-Phase Lifecycle Track
                if (item.category == EquipmentCategory.runningShoes ||
                    item.category == EquipmentCategory.spikes)
                  _buildLifespanTrack(displayKm: displayKm, maxDist: maxDist),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Foam & Carbon Plate Telemetry Panel
          if (item.category == EquipmentCategory.runningShoes ||
              item.category == EquipmentCategory.spikes) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.05),
                  ),
                ),
                child: Row(
                  children: [
                    ShoeCushioningWhoopRing(
                      cushioningIntegrity: stats.cushioningIntegrity,
                      effectiveDistanceKm: stats.effectiveDistanceKm,
                      size: 68,
                      shoeName: item.name,
                      showBadge: false,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'FOAM CUSHIONING HEALTH'.tr(),
                                style: TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${(stats.cushioningIntegrity * 100).toStringAsFixed(0)}%',
                                style: TextStyle(
                                  color: progressTextColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            stats.effectiveDistanceKm > 750 ||
                                    stats.cushioningIntegrity < 0.40
                                ? 'Foam is worn out. Increased risk of tendon and shin overload.'
                                      .tr()
                                : (stats.effectiveDistanceKm >= 450 ||
                                          stats.cushioningIntegrity < 0.65
                                      ? 'Mild foam fatigue. Consider rotating with another pair.'
                                            .tr()
                                      : 'Peak shock absorption and full responsiveness.'
                                            .tr()),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF1C1C1E),
                              height: 1.3,
                            ),
                          ),
                          if (isPlated &&
                              stats.carbonPlateIntegrity != null) ...[
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 13,
                                  color: AppTheme.accessibleBlue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Carbon plate snap: {pct}%'.trWith({
                                    'pct': (stats.carbonPlateIntegrity! * 100)
                                        .toStringAsFixed(0),
                                  }),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.accessibleBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Expandable Activity Breakdown & Specs
          if (isExpanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Physical Specs (if entered)
                  if (item.weightGrams != null ||
                      item.heelToeDropMm != null ||
                      item.notes != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          if (item.weightGrams != null)
                            _buildSpecChip(
                              Icons.scale_rounded,
                              '${item.weightGrams!.toStringAsFixed(0)} g',
                            ),
                          if (item.heelToeDropMm != null)
                            _buildSpecChip(
                              Icons.height_rounded,
                              'Drop ${item.heelToeDropMm!.toStringAsFixed(0)} mm',
                            ),
                          if (item.notes != null && item.notes!.isNotEmpty)
                            _buildSpecChip(
                              Icons.note_alt_outlined,
                              item.notes!,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Activity breakdown
                  if (stats.activityBreakdown.isNotEmpty) ...[
                    Text(
                      'BREAKDOWN BY ACTIVITY'.tr(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF6C6C70),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: stats.activityBreakdown.map((e) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${e.label}: ${UnitPreferencesService.instance.formatDistance(e.distanceKm, decimals: 1)}',
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Bottom Quick Actions Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(20),
              ),
              border: Border(
                top: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
              ),
            ),
            child: Row(
              children: [
                // Quick + Km Button
                TextButton.icon(
                  onPressed: () => _showQuickAddDistanceSheet(item),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.accessibleBlue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(
                    '+ ${UnitPreferencesService.instance.distanceUnit}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),

                const SizedBox(width: 4),

                // Set / Remove default quick button
                if (!item.isRetired)
                  Semantics(
                    toggled: item.isDefault,
                    child: TextButton.icon(
                      onPressed: () {
                        if (item.isDefault) {
                          _removeDefault(item);
                        } else {
                          _setDefault(item);
                        }
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: item.isDefault
                            ? AppTheme.accessibleAmber
                            : const Color(0xFF6C6C70),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: Icon(
                        item.isDefault
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 16,
                      ),
                      label: Text(
                        item.isDefault ? 'Default'.tr() : 'Set default'.tr(),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),

                const Spacer(),

                // Expand / Collapse Details Button
                Semantics(
                  expanded: isExpanded,
                  child: IconButton(
                    tooltip: isExpanded ? 'Collapse' : 'Expand details',
                    icon: Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFF6C6C70),
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedEquipmentIds.remove(item.id);
                        } else {
                          _expandedEquipmentIds.add(item.id);
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandBadgeAvatar(EquipmentItem item, _BrandDesignInfo design) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: design.gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: design.accentColor.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: design.accentColor.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              design.shortCode,
              style: TextStyle(
                color: design.accentColor,
                fontWeight: FontWeight.w900,
                fontSize: design.shortCode.length > 4 ? 9.5 : 12,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 2),
            Icon(
              item.category == EquipmentCategory.bike
                  ? Icons.directions_bike_rounded
                  : (item.category == EquipmentCategory.spikes
                        ? Icons.bolt_rounded
                        : Icons.directions_run_rounded),
              color: Colors.white.withValues(alpha: 0.75),
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgePill({
    required String label,
    required Color color,
    IconData? icon,
    bool isSubtle = false,
  }) {
    final tintAlpha = isSubtle ? 0.12 : 0.18;
    final foreground = AppTheme.resolveLightForeground(
      color,
      AppTheme.shellSurface,
      tintAlpha: tintAlpha,
      minRatio: 4.5,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: tintAlpha),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: foreground.withValues(alpha: isSubtle ? 0.40 : 0.50),
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF6C6C70)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildLifespanTrack({
    required double displayKm,
    required double maxDist,
  }) {
    final p1 = maxDist * 0.3; // Záběh
    final p2 = maxDist * 0.8; // Optimální
    final p3 = maxDist; // Opotřebení

    int activePhase = 0;
    if (displayKm >= p3) {
      activePhase = 3; // Důchod
    } else if (displayKm >= p2) {
      activePhase = 2; // Opotřebení
    } else if (displayKm >= p1) {
      activePhase = 1; // Optimální
    } else {
      activePhase = 0; // Záběh
    }

    return Row(
      children: [
        _buildLifespanPill(
          'Break-in'.tr(),
          '0–${p1.toStringAsFixed(0)}',
          activePhase == 0,
          const Color(0xFF007AFF),
        ),
        const SizedBox(width: 4),
        _buildLifespanPill(
          'Optimal'.tr(),
          '${p1.toStringAsFixed(0)}–${p2.toStringAsFixed(0)}',
          activePhase == 1,
          const Color(0xFF34C759),
        ),
        const SizedBox(width: 4),
        _buildLifespanPill(
          'Wearing'.tr(),
          '${p2.toStringAsFixed(0)}–${p3.toStringAsFixed(0)}',
          activePhase == 2,
          const Color(0xFFFF9500),
        ),
        const SizedBox(width: 4),
        _buildLifespanPill(
          'Retired'.tr(),
          '${p3.toStringAsFixed(0)}+',
          activePhase == 3,
          const Color(0xFFFF3B30),
        ),
      ],
    );
  }

  Widget _buildLifespanPill(
    String label,
    String range,
    bool isActive,
    Color color,
  ) {
    final activeTextColor = AppTheme.resolveLightStatusTone(
      color,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.14,
    );
    final activeBorderColor = AppTheme.resolveLightStatusTone(
      color,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.14,
      isNonText: true,
    );
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: isActive
              ? color.withValues(alpha: 0.14)
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive
                ? activeBorderColor
                : Colors.black.withValues(alpha: 0.05),
            width: isActive ? 1.0 : 0.5,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isActive ? activeTextColor : const Color(0xFF6C6C70),
                fontSize: 9.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              range,
              style: TextStyle(
                color: isActive ? const Color(0xFF1C1C1E) : AppTheme.shellMuted,
                fontSize: 8.5,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoFilteredResults() {
    return Container(
      padding: const EdgeInsets.all(28),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_rounded,
            color: AppTheme.shellMuted,
            size: 36,
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(
              'No gear matches your filter'.tr(),
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () {
              _searchDebounceTimer?.cancel();
              final resetCount = widget.profile.equipment
                  .where((e) => !e.isRetired)
                  .length;
              setState(() {
                _selectedFilter = 'all';
                _searchQuery = '';
                _visibleEquipmentLimit = 20;
                _searchController.clear();
              });
              unawaited(
                AccessibilityAnnouncer.announce(
                  context,
                  'Filters cleared: {count} shown'.trWith({
                    'count': '{n} item|{n} items|{n} items'.trPlural(
                      resetCount,
                      context,
                    ),
                  }, context),
                ),
              );
            },
            child: Text('Clear filters'.tr()),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAddButton() {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: _showAddEquipmentSheet,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.accentBorderColor(
              AppTheme.accessibleBlue,
              surface: AppTheme.shellSurface,
            ),
            style: BorderStyle.solid,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_circle_outline_rounded,
              color: AppTheme.accessibleBlue,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'Add more shoes or gear'.tr(),
              style: const TextStyle(
                color: AppTheme.accessibleBlue,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // EMPTY STATE CARD
  // ===========================================================================

  Widget _buildEmptyLockerCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.directions_run_rounded,
                color: Color(0xFF007AFF),
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Build your equipment locker'.tr(),
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add your running shoes and bikes. The app automatically tracks mileage, foam fatigue, and suggests optimal rotation to protect your joints and tendons.'
                  .tr(),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                height: 1.45,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _showAddEquipmentSheet,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF007AFF),
                foregroundColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF007AFF),
                ),
                iconColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF007AFF),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withDualContrastFocus(),
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: Text(
                'Add first shoes'.tr(),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // ADD & EDIT MODAL SHEETS (WORLD-CLASS DESIGN)
  // ===========================================================================

  void _showAddEquipmentSheet() {
    _openEquipmentFormSheet(itemToEdit: null);
  }

  Widget _buildUnlinkedExternalGearBanner() {
    final unitPrefs = UnitPreferencesService.instance;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF007AFF).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.link_rounded,
                color: Color(0xFF007AFF),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Unlinked Strava gear'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss'.tr(context),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: Color(0xFF6C6C70),
                ),
                onPressed: () =>
                    setState(() => _dismissedUnlinkedGearBanner = true),
              ),
            ],
          ),
          for (final gear in _unlinkedExternalGear.take(5))
            Builder(
              builder: (rowContext) {
                final gearLabel = gear.displayName ?? gear.externalGearId;
                final textScale = MediaQuery.textScalerOf(rowContext).scale(1);
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$gearLabel • ${gear.sessionCount} • ${unitPrefs.formatDistance(gear.totalDistanceKm, decimals: 1)}',
                          style: const TextStyle(
                            color: Color(0xFF3A3A3C),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: textScale >= 1.35 ? 3 : 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        excludeSemantics: true,
                        label: 'Link {gear}'.trWith({
                          'gear': gearLabel,
                        }, rowContext),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => _showLinkExternalGearSheet(
                            externalGearId: gear.externalGearId,
                            displayName: gear.displayName,
                          ),
                          child: Text('Link'.tr(rowContext)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _showLinkExternalGearSheet({
    required String externalGearId,
    String? displayName,
  }) async {
    final activeShoes = widget.profile.equipment
        .where((e) => !e.isRetired)
        .toList(growable: false);
    if (activeShoes.isEmpty) return;

    final selectedId = await showCyraModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      semanticLabel: 'Link Strava gear'.tr(context),
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Link Strava gear'.tr(sheetContext),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayName ?? externalGearId,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6C6C70),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final shoe in activeShoes)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.directions_run_rounded,
                                color: Color(0xFF007AFF),
                              ),
                              title: Text(
                                shoe.name,
                                style: const TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                UnitPreferencesService.instance.formatDistance(
                                  shoe.totalDistance,
                                  decimals: 1,
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () =>
                                  Navigator.of(sheetContext).pop(shoe.id),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selectedId == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final result = await TrainingService().linkExternalGearToEquipment(
      externalGearId: externalGearId,
      equipmentId: selectedId,
    );
    if (!mounted) return;
    widget.onReloadProfile();
    await _loadUnlinkedExternalGear();
    if (!mounted) return;
    messenger.showSnackBar(
      CyraSnackBar.build(
        message: 'Linked Strava gear ({n} runs updated).'.trWith({
          'n': result.updatedSessions,
        }, context),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  void _showEditEquipmentSheet(EquipmentItem item) {
    _openEquipmentFormSheet(itemToEdit: item);
  }

  void _openEquipmentFormSheet({EquipmentItem? itemToEdit}) {
    final isEditing = itemToEdit != null;

    EquipmentCategory selectedCategory =
        itemToEdit?.category ?? EquipmentCategory.runningShoes;
    EquipmentBrand? selectedBrand = itemToEdit?.brand;

    final nameController = TextEditingController(text: itemToEdit?.name ?? '');
    final unitPrefs = UnitPreferencesService.instance;
    final initialKmController = TextEditingController(
      text: itemToEdit != null
          ? unitPrefs
                .distanceInPreferredUnit(
                  itemToEdit.initialDistance > 0
                      ? itemToEdit.initialDistance
                      : itemToEdit.totalDistance,
                )
                .toStringAsFixed(1)
          : '0.0',
    );
    final maxKmController = TextEditingController(
      text: itemToEdit?.maxDistanceKm != null
          ? unitPrefs
                .distanceInPreferredUnit(itemToEdit!.maxDistanceKm!)
                .toStringAsFixed(0)
          : unitPrefs
                .distanceInPreferredUnit(
                  selectedCategory == EquipmentCategory.bike
                      ? 5000
                      : (selectedCategory == EquipmentCategory.spikes
                            ? 250
                            : 700),
                )
                .toStringAsFixed(0),
    );
    final weightController = TextEditingController(
      text: itemToEdit?.weightGrams != null
          ? itemToEdit!.weightGrams!.toStringAsFixed(0)
          : '',
    );
    final dropController = TextEditingController(
      text: itemToEdit?.heelToeDropMm != null
          ? itemToEdit!.heelToeDropMm!.toStringAsFixed(0)
          : '',
    );
    final notesController = TextEditingController(
      text: itemToEdit?.notes ?? '',
    );
    final nameFocus = FocusNode();
    final initialKmFocus = FocusNode();
    final maxKmFocus = FocusNode();
    final weightFocus = FocusNode();
    final dropFocus = FocusNode();
    String? nameError;
    String? initialKmError;
    String? maxKmError;
    String? weightError;
    String? dropError;

    bool isCarbon = itemToEdit?.isCarbonPlated ?? false;
    String selectedRole = itemToEdit?.shoeRole ?? 'daily';
    bool setAsDefault = itemToEdit?.isDefault ?? false;
    DateTime selectedAddedAt = itemToEdit?.addedAt ?? DateTime.now();

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Shoe editor'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setModalState) {
          final brands = selectedCategory == EquipmentCategory.bike
              ? EquipmentBrand.getBikeBrands()
              : EquipmentBrand.getRunningBrands();

          final brandDesign = _getBrandDesign(selectedBrand);

          void applyPresetModel(String modelName) {
            nameController.text = modelName;
            final lower = modelName.toLowerCase();

            // Auto-detect carbon plate
            final hasCarbon =
                lower.contains('vaporfly') ||
                lower.contains('alphafly') ||
                lower.contains('adios pro') ||
                lower.contains('metaspeed') ||
                lower.contains('endorphin pro') ||
                lower.contains('sc elite') ||
                lower.contains('rocket x') ||
                lower.contains('cielo') ||
                lower.contains('prime x') ||
                lower.contains('rebellion pro');

            if (hasCarbon) {
              isCarbon = true;
              selectedRole = 'race';
              maxKmController.text = '350';
            } else if (lower.contains('speed') ||
                lower.contains('tempo') ||
                lower.contains('mach') ||
                lower.contains('boston') ||
                lower.contains('rebel') ||
                lower.contains('magic speed')) {
              isCarbon = false;
              selectedRole = 'tempo';
              maxKmController.text = '600';
            } else if (lower.contains('spike') ||
                lower.contains('maxfly') ||
                lower.contains('superfly') ||
                lower.contains('prime sp')) {
              selectedCategory = EquipmentCategory.spikes;
              selectedRole = 'track';
              maxKmController.text = '250';
            } else {
              isCarbon = false;
              selectedRole = 'daily';
              maxKmController.text = '750';
            }

            setModalState(() {});
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.90,
            ),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Column(
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 6),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Sheet Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                  child: Row(
                    children: [
                      Icon(
                        isEditing
                            ? Icons.edit_rounded
                            : Icons.add_circle_rounded,
                        color: const Color(0xFF007AFF),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          isEditing
                              ? 'Edit gear'.tr(sheetContext)
                              : 'Add to locker'.tr(sheetContext),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Close'.tr(sheetContext),
                        icon: const Icon(Icons.close, color: Color(0xFF1C1C1E)),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.black.withValues(alpha: 0.08)),

                // Scrollable Form Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Category Switcher
                        _buildFormLabel('GEAR CATEGORY'.tr(sheetContext)),
                        Semantics(
                          role: SemanticsRole.radioGroup,
                          container: true,
                          explicitChildNodes: true,
                          child: Row(
                            children: [
                              _buildCategoryOption(
                                title: 'Running shoes'.tr(sheetContext),
                                icon: Icons.directions_run_rounded,
                                isSelected:
                                    selectedCategory ==
                                    EquipmentCategory.runningShoes,
                                onTap: () {
                                  setModalState(() {
                                    selectedCategory =
                                        EquipmentCategory.runningShoes;
                                    maxKmController.text = '700';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _buildCategoryOption(
                                title: 'Tretry',
                                icon: Icons.bolt_rounded,
                                isSelected:
                                    selectedCategory ==
                                    EquipmentCategory.spikes,
                                onTap: () {
                                  setModalState(() {
                                    selectedCategory = EquipmentCategory.spikes;
                                    maxKmController.text = '250';
                                    selectedRole = 'track';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _buildCategoryOption(
                                title: 'Bike'.tr(sheetContext),
                                icon: Icons.directions_bike_rounded,
                                isSelected:
                                    selectedCategory == EquipmentCategory.bike,
                                onTap: () {
                                  setModalState(() {
                                    selectedCategory = EquipmentCategory.bike;
                                    maxKmController.text = '5000';
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 2. Brand Selector
                        _buildFormLabel('BRAND'.tr(sheetContext)),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: brands.map((brand) {
                              final isBrandSelected = selectedBrand == brand;
                              final design = _getBrandDesign(brand);
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(brand.displayName),
                                  selected: isBrandSelected,
                                  onSelected: (selected) {
                                    setModalState(() {
                                      selectedBrand = selected ? brand : null;
                                    });
                                  },
                                  selectedColor: design.accentColor.withValues(
                                    alpha: 0.16,
                                  ),
                                  backgroundColor: Colors.white,
                                  labelStyle: TextStyle(
                                    color: isBrandSelected
                                        ? const Color(0xFF1C1C1E)
                                        : const Color(0xFF48484A),
                                    fontWeight: isBrandSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                  side: BorderSide(
                                    color: isBrandSelected
                                        ? AppTheme.resolveLightForeground(
                                            design.accentColor,
                                            AppTheme.shellBackground,
                                            tintAlpha: 0.16,
                                            minRatio: 3.0,
                                          )
                                        : AppTheme.inputBorderColor,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Quick Popular Models for selected brand
                        if (brandDesign.popularModels.isNotEmpty) ...[
                          Row(
                            children: [
                              _buildFormLabel(
                                'POPULAR MODELS (1-TAP FILL)'.tr(sheetContext),
                              ),
                              const Spacer(),
                              Text(
                                'Tap to autofill'.tr(sheetContext),
                                style: TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: brandDesign.popularModels.map((model) {
                              return ActionChip(
                                label: Text(model),
                                onPressed: () => applyPresetModel(model),
                                backgroundColor: AppTheme.accessibleBlue
                                    .withValues(alpha: 0.10),
                                side: BorderSide(
                                  color: AppTheme.accentBorderColor(
                                    AppTheme.accessibleBlue,
                                    surface: AppTheme.shellSurface,
                                  ),
                                ),
                                labelStyle: const TextStyle(
                                  color: AppTheme.accessibleBlue,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),
                        ],

                        // 4. Model Name Input
                        _buildFormLabel('${'MODEL NAME'.tr(sheetContext)} *'),
                        TextField(
                          controller: nameController,
                          focusNode: nameFocus,
                          style: const TextStyle(color: Color(0xFF1C1C1E)),
                          onChanged: (_) {
                            if (nameError != null) {
                              setModalState(() => nameError = null);
                            }
                          },
                          decoration: InputDecoration(
                            labelText: '${'Model name'.tr(sheetContext)} *',
                            errorText: nameError,
                            errorMaxLines: 2,
                            hintText: selectedBrand != null
                                ? 'e.g. Vaporfly 3'.tr(sheetContext)
                                : 'e.g. Nike Vaporfly 3'.tr(sheetContext),
                            filled: true,
                            fillColor: Colors.white,
                            prefixIcon: const Icon(
                              Icons.directions_run_rounded,
                              color: Color(0xFF007AFF),
                              size: 20,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xFF007AFF),
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 5. Shoe Role / Rotation Purpose
                        if (selectedCategory != EquipmentCategory.bike) ...[
                          _buildFormLabel('ROTATION ROLE'.tr(sheetContext)),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildRoleChoice(
                                'daily',
                                '🏃 ${'Daily trainer'.tr(sheetContext)}',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                              _buildRoleChoice(
                                'race',
                                '⚡ ${'Race'.tr(sheetContext)}',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                              _buildRoleChoice(
                                'tempo',
                                '🚀 Tempo & Intervaly',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                              _buildRoleChoice(
                                'recovery',
                                '🛡️ Regenerace',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                              _buildRoleChoice(
                                'trail',
                                '🌲 Trail',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                              _buildRoleChoice(
                                'track',
                                '⏱️ ${'Track'.tr(sheetContext)}',
                                selectedRole,
                                (r) => setModalState(() => selectedRole = r),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Carbon Plate Switch
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isCarbon
                                    ? const Color(
                                        0xFF007AFF,
                                      ).withValues(alpha: 0.45)
                                    : Colors.black.withValues(alpha: 0.08),
                              ),
                            ),
                            child: SwitchListTile(
                              title: Text(
                                'Carbon plate'.tr(sheetContext),
                                style: TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                'Stiff racing plate with snappy return and shorter lifespan (approx. {distance}).'
                                    .trWith({
                                      'distance': UnitPreferencesService
                                          .instance
                                          .formatDistance(350, decimals: 0),
                                    }, sheetContext),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 11.5,
                                ),
                              ),
                              value: isCarbon,
                              activeThumbColor: const Color(0xFF007AFF),
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                setModalState(() {
                                  isCarbon = val;
                                  if (val && maxKmController.text == '700') {
                                    maxKmController.text = '350';
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],

                        // 6. Mileage & Target Lifespan
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildFormLabel(
                                    'STARTING DISTANCE ({unit})'.trWith({
                                      'unit': UnitPreferencesService
                                          .instance
                                          .distanceUnit
                                          .toUpperCase(),
                                    }, sheetContext),
                                  ),
                                  TextField(
                                    controller: initialKmController,
                                    focusNode: initialKmFocus,
                                    onChanged: (_) {
                                      if (initialKmError != null) {
                                        setModalState(
                                          () => initialKmError = null,
                                        );
                                      }
                                    },
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    style: const TextStyle(
                                      color: Color(0xFF1C1C1E),
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'Starting distance ({unit})'
                                          .trWith({
                                            'unit': UnitPreferencesService
                                                .instance
                                                .distanceUnit,
                                          }, sheetContext),
                                      errorText: initialKmError,
                                      hintText: '0.0',
                                      suffixText: UnitPreferencesService
                                          .instance
                                          .distanceUnit,
                                      suffixStyle: const TextStyle(
                                        color: Color(0xFF6C6C70),
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: AppTheme.inputBorderColor,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: AppTheme.inputBorderColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildFormLabel(
                                    'TARGET LIMIT ({unit})'.trWith({
                                      'unit': UnitPreferencesService
                                          .instance
                                          .distanceUnit
                                          .toUpperCase(),
                                    }, sheetContext),
                                  ),
                                  TextField(
                                    controller: maxKmController,
                                    focusNode: maxKmFocus,
                                    onChanged: (_) {
                                      if (maxKmError != null) {
                                        setModalState(() => maxKmError = null);
                                      }
                                    },
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    style: const TextStyle(
                                      color: Color(0xFF1C1C1E),
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'Target limit ({unit})'
                                          .trWith({
                                            'unit': UnitPreferencesService
                                                .instance
                                                .distanceUnit,
                                          }, sheetContext),
                                      errorText: maxKmError,
                                      hintText: UnitPreferencesService.instance
                                          .distanceInPreferredUnit(700)
                                          .toStringAsFixed(0),
                                      suffixText: UnitPreferencesService
                                          .instance
                                          .distanceUnit,
                                      suffixStyle: const TextStyle(
                                        color: Color(0xFF6C6C70),
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: AppTheme.inputBorderColor,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: AppTheme.inputBorderColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // 7. Optional Physical Specs (Weight & Drop)
                        if (selectedCategory != EquipmentCategory.bike) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildFormLabel(
                                      'WEIGHT (OPTIONAL)'.tr(sheetContext),
                                    ),
                                    TextField(
                                      controller: weightController,
                                      focusNode: weightFocus,
                                      onChanged: (_) {
                                        if (weightError != null) {
                                          setModalState(
                                            () => weightError = null,
                                          );
                                        }
                                      },
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      style: const TextStyle(
                                        color: Color(0xFF1C1C1E),
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Weight (optional)'.tr(
                                          sheetContext,
                                        ),
                                        errorText: weightError,
                                        hintText: 'e.g. 210'.tr(sheetContext),
                                        suffixText: 'g',
                                        suffixStyle: const TextStyle(
                                          color: Color(0xFF6C6C70),
                                        ),
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide(
                                            color: AppTheme.inputBorderColor,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide(
                                            color: AppTheme.inputBorderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildFormLabel(
                                      'HEEL-TO-TOE DROP'.tr(sheetContext),
                                    ),
                                    TextField(
                                      controller: dropController,
                                      focusNode: dropFocus,
                                      onChanged: (_) {
                                        if (dropError != null) {
                                          setModalState(() => dropError = null);
                                        }
                                      },
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      style: const TextStyle(
                                        color: Color(0xFF1C1C1E),
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Heel-to-toe drop'.tr(
                                          sheetContext,
                                        ),
                                        errorText: dropError,
                                        hintText: 'e.g. 8'.tr(sheetContext),
                                        suffixText: 'mm',
                                        suffixStyle: const TextStyle(
                                          color: Color(0xFF6C6C70),
                                        ),
                                        filled: true,
                                        fillColor: Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide(
                                            color: AppTheme.inputBorderColor,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: BorderSide(
                                            color: AppTheme.inputBorderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                        ],

                        // 8. Notes / Nickname
                        _buildFormLabel('NOTES / NICKNAME'.tr(sheetContext)),
                        TextField(
                          controller: notesController,
                          style: const TextStyle(color: Color(0xFF1C1C1E)),
                          decoration: InputDecoration(
                            labelText: 'Notes / nickname'.tr(sheetContext),
                            hintText: 'e.g. Marathon race-day shoe'.tr(
                              sheetContext,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 8b. Start / Purchase Date Picker
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.calendar_today_rounded,
                              color: Color(0xFF007AFF),
                              size: 20,
                            ),
                            title: Text(
                              'Start date'.tr(sheetContext),
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${selectedAddedAt.year}-${selectedAddedAt.month.toString().padLeft(2, '0')}-${selectedAddedAt.day.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 12,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: selectedAddedAt,
                                  firstDate: DateTime(2010),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedAddedAt = picked);
                                }
                              },
                              child: Text('Change'.tr(sheetContext)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 9. Default Switch
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: setAsDefault
                                  ? AppTheme.accessibleAmber
                                  : AppTheme.inputBorderColor,
                            ),
                          ),
                          child: SwitchListTile(
                            title: Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: AppTheme.accessibleAmber,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Set as default gear'.tr(sheetContext),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              'Automatically assigned to newly recorded activities.'
                                  .tr(sheetContext),
                              style: TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 11.5,
                              ),
                            ),
                            value: setAsDefault,
                            activeThumbColor: AppTheme.accessibleAmber,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (val) =>
                                setModalState(() => setAsDefault = val),
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final rawName = nameController.text.trim();
                              if (rawName.isEmpty) {
                                setModalState(() {
                                  nameError =
                                      'Enter a model name (e.g., Vaporfly 3).'
                                          .tr(sheetContext);
                                });
                                nameFocus.requestFocus();
                                return;
                              }

                              // Cleanly format full name
                              String fullName = rawName;
                              if (selectedBrand != null) {
                                final brandName = selectedBrand!.displayName;
                                if (!fullName.toLowerCase().startsWith(
                                  brandName.toLowerCase(),
                                )) {
                                  fullName = '$brandName $fullName';
                                }
                              }

                              final du =
                                  UnitPreferencesService.instance.distanceUnit;
                              final errInitial =
                                  NumericFormValidators.nonNegativeDecimal(
                                    initialKmController.text,
                                    fieldLabel:
                                        '${'Starting distance'.tr(sheetContext)} ($du)',
                                    unit: du,
                                    context: sheetContext,
                                  );
                              final errMax = NumericFormValidators.positiveDecimal(
                                maxKmController.text,
                                fieldLabel:
                                    '${'Target limit'.tr(sheetContext)} ($du)',
                                unit: du,
                                context: sheetContext,
                              );
                              final errWeight =
                                  selectedCategory != EquipmentCategory.bike
                                  ? NumericFormValidators.optionalPositiveDecimal(
                                      weightController.text,
                                      fieldLabel: 'Weight (optional)'.tr(
                                        sheetContext,
                                      ),
                                      unit: 'g',
                                      context: sheetContext,
                                    )
                                  : null;
                              final errDrop =
                                  selectedCategory != EquipmentCategory.bike
                                  ? NumericFormValidators.optionalNonNegativeDecimal(
                                      dropController.text,
                                      fieldLabel: 'Heel-to-toe drop'.tr(
                                        sheetContext,
                                      ),
                                      unit: 'mm',
                                      context: sheetContext,
                                    )
                                  : null;
                              if (errInitial != null ||
                                  errMax != null ||
                                  errWeight != null ||
                                  errDrop != null) {
                                setModalState(() {
                                  initialKmError = errInitial;
                                  maxKmError = errMax;
                                  weightError = errWeight;
                                  dropError = errDrop;
                                });
                                if (errInitial != null) {
                                  NumericFormValidators.reportError(
                                    sheetContext,
                                    errInitial,
                                    focusNode: initialKmFocus,
                                  );
                                } else if (errMax != null) {
                                  NumericFormValidators.reportError(
                                    sheetContext,
                                    errMax,
                                    focusNode: maxKmFocus,
                                  );
                                } else if (errWeight != null) {
                                  NumericFormValidators.reportError(
                                    sheetContext,
                                    errWeight,
                                    focusNode: weightFocus,
                                  );
                                } else if (errDrop != null) {
                                  NumericFormValidators.reportError(
                                    sheetContext,
                                    errDrop,
                                    focusNode: dropFocus,
                                  );
                                }
                                return;
                              }

                              final initialKm = UnitPreferencesService.instance
                                  .distanceToKm(
                                    NumericFormValidators.parseDecimal(
                                      initialKmController.text,
                                    )!,
                                  );
                              final maxKm = UnitPreferencesService.instance
                                  .distanceToKm(
                                    NumericFormValidators.parseDecimal(
                                      maxKmController.text,
                                    )!,
                                  );
                              final weight =
                                  weightController.text.trim().isEmpty
                                  ? null
                                  : NumericFormValidators.parseDecimal(
                                      weightController.text,
                                    );
                              final drop = dropController.text.trim().isEmpty
                                  ? null
                                  : NumericFormValidators.parseDecimal(
                                      dropController.text,
                                    );

                              final defaultForType = setAsDefault
                                  ? (selectedCategory == EquipmentCategory.bike
                                        ? EquipmentDefaultFor.cycling
                                        : EquipmentDefaultFor.running)
                                  : EquipmentDefaultFor.none;

                              if (isEditing) {
                                final updated = itemToEdit.copyWith(
                                  name: fullName,
                                  category: selectedCategory,
                                  brand: selectedBrand,
                                  addedAt: selectedAddedAt,
                                  initialDistance: initialKm,
                                  totalDistance: math.max(
                                    itemToEdit.totalDistance,
                                    initialKm,
                                  ),
                                  maxDistanceKm: maxKm,
                                  isCarbonPlated: isCarbon,
                                  weightGrams: weight,
                                  heelToeDropMm: drop,
                                  shoeRole: selectedRole,
                                  notes: notesController.text.trim(),
                                  isDefault: setAsDefault,
                                  defaultFor: defaultForType,
                                );
                                await _profileService.updateEquipment(updated);
                                if (setAsDefault) {
                                  await _profileService.setDefaultEquipment(
                                    updated.id,
                                    defaultForType,
                                  );
                                } else if (itemToEdit.isDefault &&
                                    !setAsDefault) {
                                  await _profileService.removeDefaultEquipment(
                                    updated.id,
                                  );
                                }
                              } else {
                                final newItem = EquipmentItem(
                                  id: DateTime.now().millisecondsSinceEpoch
                                      .toString(),
                                  name: fullName,
                                  category: selectedCategory,
                                  brand: selectedBrand,
                                  addedAt: selectedAddedAt,
                                  initialDistance: initialKm,
                                  totalDistance: initialKm,
                                  maxDistanceKm: maxKm,
                                  isCarbonPlated: isCarbon,
                                  weightGrams: weight,
                                  heelToeDropMm: drop,
                                  shoeRole: selectedRole,
                                  notes: notesController.text.trim(),
                                  isDefault: setAsDefault,
                                  defaultFor: defaultForType,
                                );
                                await _profileService.addEquipment(newItem);
                                if (setAsDefault) {
                                  await _profileService.setDefaultEquipment(
                                    newItem.id,
                                    defaultForType,
                                  );
                                }
                              }

                              await TrainingService()
                                  .recalculateEquipmentMileage();
                              if (!context.mounted) return;
                              Navigator.pop(sheetContext);
                              widget.onReloadProfile();
                              unawaited(_loadUnlinkedExternalGear());
                              messenger.showSnackBar(
                                CyraSnackBar.build(
                                  message: isEditing
                                      ? 'Gear updated successfully.'.tr()
                                      : 'New gear added to locker.'.tr(),
                                  backgroundColor: const Color(0xFF10B981),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ).withDualContrastFocus(),
                            child: Text(
                              isEditing
                                  ? 'Save Changes'.tr(sheetContext)
                                  : 'Add to locker'.tr(sheetContext),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFormLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF6C6C70),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildCategoryOption({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        checked: isSelected,
        inMutuallyExclusiveGroup: true,
        useMaterialInk: true,
        expand: true,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.accessibleBlue : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? AppTheme.accessibleBlue
                  : AppTheme.inputBorderColor,
              width: isSelected ? 1.2 : 0.8,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : const Color(0xFF48484A),
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF1C1C1E),
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleChoice(
    String roleId,
    String label,
    String currentRole,
    ValueChanged<String> onSelected,
  ) {
    final isSelected = currentRole == roleId;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) => onSelected(roleId),
      selectedColor: AppTheme.accessibleBlue.withValues(alpha: 0.14),
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected
            ? AppTheme.resolveLightForeground(
                AppTheme.accessibleBlue,
                AppTheme.shellBackground,
                tintAlpha: 0.14,
                minRatio: 4.5,
              )
            : const Color(0xFF48484A),
        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
        fontSize: 11.5,
      ),
      side: BorderSide(
        color: isSelected ? AppTheme.accessibleBlue : AppTheme.inputBorderColor,
      ),
    );
  }

  // ===========================================================================
  // QUICK ADD KM & CALIBRATION SHEET
  // ===========================================================================

  void _showQuickAddDistanceSheet(EquipmentItem item) {
    final stats = _getUsageSummary(item);
    final distanceController = TextEditingController();
    final distanceFocus = FocusNode();
    String? distanceError;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Quick add distance'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.add_road_rounded,
                      color: Color(0xFF007AFF),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Add distance to: {name}'.trWith({
                            'name': item.name,
                          }, sheetContext),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Current total: {distance}'.trWith({
                    'distance': UnitPreferencesService.instance.formatDistance(
                      stats.displayDistanceKm,
                      decimals: 1,
                    ),
                  }, sheetContext),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),

                // Quick Preset Chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [5.0, 10.0, 15.0, 21.1, 42.2].map((km) {
                    return ActionChip(
                      label: Text(
                        '+ ${UnitPreferencesService.instance.formatDistance(km, decimals: km == km.roundToDouble() ? 0 : 1)}',
                      ),
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: AppTheme.accentBorderColor(
                          AppTheme.accessibleBlue,
                          surface: AppTheme.shellSurface,
                        ),
                      ),
                      labelStyle: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontWeight: FontWeight.w700,
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await _profileService.addDistanceToEquipment(
                          item.id,
                          km,
                        );
                        if (!sheetContext.mounted) return;
                        Navigator.pop(sheetContext);
                        widget.onReloadProfile();
                        messenger.showSnackBar(
                          CyraSnackBar.build(
                            message: 'Added +{distance} to {name}.'.trWith({
                              'distance': UnitPreferencesService.instance
                                  .formatDistance(km, decimals: 0),
                              'name': item.name,
                            }),
                            backgroundColor: const Color(0xFF248A3D),
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Custom Input
                TextField(
                  controller: distanceController,
                  focusNode: distanceFocus,
                  onChanged: (_) {
                    if (distanceError != null) {
                      setSheetState(() => distanceError = null);
                    }
                  },
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(color: Color(0xFF1C1C1E)),
                  decoration: InputDecoration(
                    labelText: 'Custom {unit}'.trWith({
                      'unit': UnitPreferencesService.instance.distanceUnit,
                    }, sheetContext),
                    errorText: distanceError,
                    hintText: 'Or enter custom {unit}'.trWith({
                      'unit': UnitPreferencesService.instance.distanceUnit,
                    }, sheetContext),
                    suffixText: UnitPreferencesService.instance.distanceUnit,
                    suffixStyle: const TextStyle(color: Color(0xFF6C6C70)),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppTheme.inputBorderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppTheme.inputBorderColor),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: Text('Cancel'.tr(sheetContext)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          final du =
                              UnitPreferencesService.instance.distanceUnit;
                          final err = NumericFormValidators.positiveDecimal(
                            distanceController.text,
                            fieldLabel: 'Custom {unit}'.trWith({
                              'unit': du,
                            }, sheetContext),
                            unit: du,
                            context: sheetContext,
                          );
                          if (err != null) {
                            setSheetState(() => distanceError = err);
                            NumericFormValidators.reportError(
                              sheetContext,
                              err,
                              focusNode: distanceFocus,
                            );
                            return;
                          }
                          final addKm = UnitPreferencesService.instance
                              .distanceToKm(
                                NumericFormValidators.parseDecimal(
                                  distanceController.text,
                                )!,
                              );
                          await _profileService.addDistanceToEquipment(
                            item.id,
                            addKm,
                          );
                          if (!sheetContext.mounted) return;
                          Navigator.pop(sheetContext);
                          widget.onReloadProfile();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                        ),
                        child: Text(
                          'Add {unit}'.trWith({
                            'unit':
                                UnitPreferencesService.instance.distanceUnit,
                          }, sheetContext),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // RETIRE, REACTIVATE, DELETE & DEFAULT LOGIC
  // ===========================================================================

  void _setDefault(EquipmentItem item) async {
    EquipmentDefaultFor defaultFor;
    switch (item.category) {
      case EquipmentCategory.runningShoes:
      case EquipmentCategory.spikes:
        defaultFor = EquipmentDefaultFor.running;
        break;
      case EquipmentCategory.bike:
        defaultFor = EquipmentDefaultFor.cycling;
        break;
    }
    await _profileService.setDefaultEquipment(item.id, defaultFor);
    widget.onReloadProfile();
  }

  void _removeDefault(EquipmentItem item) async {
    await _profileService.removeDefaultEquipment(item.id);
    widget.onReloadProfile();
  }

  void _retireItem(EquipmentItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    await _profileService.retireEquipment(item.id);
    if (!mounted) return;
    widget.onReloadProfile();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '{name} moved to retired archive.'.trWith({'name': item.name}),
        ),
        duration: const Duration(days: 1),
        showCloseIcon: true,
        action: SnackBarAction(
          label: 'Undo'.tr(),
          onPressed: () => _reactivateItem(item),
        ),
      ),
    );
  }

  void _reactivateItem(EquipmentItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    await _profileService.reactivateEquipment(item.id);
    if (!mounted) return;
    widget.onReloadProfile();
    messenger.showSnackBar(
      CyraSnackBar.build(
        message: '{name} restored to active gear.'.trWith({'name': item.name}),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  void _confirmDelete(EquipmentItem item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        backgroundColor: const Color(0xFF1E2330),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFEF4444), width: 1.0),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete gear?'.tr(dialogContext),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        content: Text(
          'Permanently delete "{name}"?\n\nHistory of previously recorded workouts will be kept.'
              .trWith({'name': item.name}, dialogContext),
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel'.tr(dialogContext),
              style: const TextStyle(color: Colors.white60),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: AppTheme.onSurfaceForBackground(
                const Color(0xFFEF4444),
              ),
              iconColor: AppTheme.onSurfaceForBackground(
                const Color(0xFFEF4444),
              ),
            ),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await _profileService.deleteEquipment(item.id);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              widget.onReloadProfile();
              messenger.showSnackBar(
                CyraSnackBar.build(
                  message: '{name} was deleted.'.trWith({'name': item.name}),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            },
            child: Text('Delete permanently'.tr(dialogContext)),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  EquipmentUsageSummary _getUsageSummary(EquipmentItem item) {
    return widget.equipmentStats[item.id] ??
        EquipmentUsageSummary(
          equipmentId: item.id,
          linkedDistanceKm: 0,
          displayDistanceKm: math.max(item.totalDistance, item.initialDistance),
          activityCount: 0,
          lastUsedAt: null,
          activityBreakdown: const <EquipmentActivityBreakdownEntry>[],
        );
  }

  _BrandDesignInfo _getBrandDesign(EquipmentBrand? brand) {
    if (brand == null) {
      return const _BrandDesignInfo(
        shortCode: 'CUSTOM',
        gradientColors: [Color(0xFF1E293B), Color(0xFF161618)],
        accentColor: Color(0xFF94A3B8),
        popularModels: [],
      );
    }

    switch (brand) {
      case EquipmentBrand.nike:
        return const _BrandDesignInfo(
          shortCode: 'NIKE',
          gradientColors: [Color(0xFF161618), Color(0xFF1E293B)],
          accentColor: Color(0xFFE2E8F0),
          popularModels: [
            'Vaporfly 3',
            'Alphafly 3',
            'Pegasus 41',
            'Invincible 3',
            'Zoom Fly 6',
            'Streakfly',
          ],
        );
      case EquipmentBrand.adidas:
        return const _BrandDesignInfo(
          shortCode: 'ADI',
          gradientColors: [Color(0xFF161618), Color(0xFF0284C7)],
          accentColor: Color(0xFF38BDF8),
          popularModels: [
            'Adizero Adios Pro 3',
            'Boston 12',
            'Takumi Sen 10',
            'Adizero SL 2',
            'Supernova Rise',
          ],
        );
      case EquipmentBrand.asics:
        return const _BrandDesignInfo(
          shortCode: 'ASICS',
          gradientColors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
          accentColor: Color(0xFF818CF8),
          popularModels: [
            'Novablast 4',
            'Superblast 2',
            'Metaspeed Sky Paris',
            'Gel-Kayano 31',
            'Gel-Nimbus 26',
          ],
        );
      case EquipmentBrand.hoka:
        return const _BrandDesignInfo(
          shortCode: 'HOKA',
          gradientColors: [Color(0xFF0C4A6E), Color(0xFF0284C7)],
          accentColor: Color(0xFF38BDF8),
          popularModels: [
            'Clifton 9',
            'Mach 6',
            'Bondi 8',
            'Rocket X 2',
            'Cielo X1',
            'Speedgoat 5',
          ],
        );
      case EquipmentBrand.saucony:
        return const _BrandDesignInfo(
          shortCode: 'SAUC',
          gradientColors: [Color(0xFF451A03), Color(0xFF9A3412)],
          accentColor: Color(0xFFFB923C),
          popularModels: [
            'Endorphin Pro 4',
            'Endorphin Speed 4',
            'Triumph 22',
            'Kinvara 14',
            'Ride 17',
          ],
        );
      case EquipmentBrand.newBalance:
        return const _BrandDesignInfo(
          shortCode: 'NB',
          gradientColors: [Color(0xFF450A0A), Color(0xFF991B1B)],
          accentColor: Color(0xFFF87171),
          popularModels: [
            'SC Elite v4',
            'Fresh Foam X 1080v13',
            'FuelCell Rebel v4',
            'SC Trainer v2',
          ],
        );
      case EquipmentBrand.onRunning:
        return const _BrandDesignInfo(
          shortCode: 'ON',
          gradientColors: [Color(0xFF18181B), Color(0xFF27272A)],
          accentColor: Color(0xFFE4E4E7),
          popularModels: [
            'Cloudmonster 2',
            'Cloudsurfer',
            'Cloudboom Echo 3',
            'Cloudrunner 2',
          ],
        );
      case EquipmentBrand.brooks:
        return const _BrandDesignInfo(
          shortCode: 'BRKS',
          gradientColors: [Color(0xFF064E3B), Color(0xFF047857)],
          accentColor: Color(0xFF34D399),
          popularModels: [
            'Ghost 16',
            'Glycerin 21',
            'Hyperion Max 2',
            'Hyperion Elite 4',
          ],
        );
      case EquipmentBrand.puma:
        return const _BrandDesignInfo(
          shortCode: 'PUMA',
          gradientColors: [Color(0xFF18181B), Color(0xFF3F3F46)],
          accentColor: Color(0xFFFACC15),
          popularModels: [
            'Deviate Nitro 3',
            'Velocity Nitro 3',
            'Fast-R Nitro Elite 2',
          ],
        );
      case EquipmentBrand.mizuno:
        return const _BrandDesignInfo(
          shortCode: 'MIZ',
          gradientColors: [Color(0xFF172554), Color(0xFF1D4ED8)],
          accentColor: Color(0xFF60A5FA),
          popularModels: [
            'Wave Rider 28',
            'Wave Rebellion Pro 2',
            'Wave Sky 7',
          ],
        );
      // Bikes
      case EquipmentBrand.trek:
        return const _BrandDesignInfo(
          shortCode: 'TREK',
          gradientColors: [Color(0xFF450A0A), Color(0xFF7F1D1D)],
          accentColor: Color(0xFFEF4444),
          popularModels: [
            'Madone SLR',
            '\u00c9monda SLR',
            'Domane SLR',
            'Speed Concept',
          ],
        );
      case EquipmentBrand.specialized:
        return const _BrandDesignInfo(
          shortCode: 'SPEC',
          gradientColors: [Color(0xFF18181B), Color(0xFF374151)],
          accentColor: Color(0xFFEF4444),
          popularModels: ['Tarmac SL8', 'Aethos', 'Roubaix SL8', 'Shiv TT'],
        );
      case EquipmentBrand.canyon:
        return const _BrandDesignInfo(
          shortCode: 'CYN',
          gradientColors: [Color(0xFF18181B), Color(0xFF374151)],
          accentColor: Color(0xFFFB923C),
          popularModels: ['Aeroad CFR', 'Ultimate CFR', 'Endurace CFR'],
        );
      case EquipmentBrand.giant:
        return const _BrandDesignInfo(
          shortCode: 'GIANT',
          gradientColors: [Color(0xFF064E3B), Color(0xFF0F766E)],
          accentColor: Color(0xFF2DD4BF),
          popularModels: [
            'TCR Advanced SL',
            'Propel Advanced SL',
            'Defy Advanced',
          ],
        );
      default:
        return _BrandDesignInfo(
          shortCode: brand.displayName.length > 5
              ? brand.displayName.substring(0, 4).toUpperCase()
              : brand.displayName.toUpperCase(),
          gradientColors: [const Color(0xFF1E293B), const Color(0xFF161618)],
          accentColor: brand.color,
          popularModels: [],
        );
    }
  }
}

class _BrandDesignInfo {
  final String shortCode;
  final List<Color> gradientColors;
  final Color accentColor;
  final List<String> popularModels;

  const _BrandDesignInfo({
    required this.shortCode,
    required this.gradientColors,
    required this.accentColor,
    required this.popularModels,
  });
}
