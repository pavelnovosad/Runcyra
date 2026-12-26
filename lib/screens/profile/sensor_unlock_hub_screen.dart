import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import '../../localization/app_strings.dart';
import '../../models/sensor_unlock_models.dart';
import '../../models/user_profile.dart';
import '../../services/haptic_service.dart';
import '../../services/sync/sensor_unlock_service.dart';
import '../../widgets/effects/tactile_spring_card.dart';
import 'health_records_vault_screen.dart';
import 'sleep_command_center_screen.dart';
import '../nutrition/glucose_command_center_screen.dart';
import '../game_mode/equipment_shop_screen.dart';
import '../training/training_plan_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Minimalist modern Apple-style Sensors & Telemetry Hub.
/// Clean athletic hardware standard — zero AI sci-fi clichés, zero glow clutter.
class SensorUnlockHubScreen extends StatefulWidget {
  const SensorUnlockHubScreen({super.key, required this.profile, this.service});

  final UserProfile profile;
  final SensorUnlockService? service;

  @override
  State<SensorUnlockHubScreen> createState() => _SensorUnlockHubScreenState();
}

class _SensorUnlockHubScreenState extends State<SensorUnlockHubScreen> {
  // Apple iOS Light Surface Design Tokens
  static const Color _bgOLED = Color(0xFFF2F2F7);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _cardElevated = Color(0xFFF2F2F7);
  static const Color _cardSubtle = Color(0xFFE5E5EA);
  static const Color _borderColor = Color(0x0F000000); // 0.06 alpha hairline
  static const Color _borderActive = Color(0x1F000000);
  static const Color _textPrimary = Color(0xFF1C1C1E);
  static const Color _textSecondary = Color(0xFF6C6C70);
  static const Color _textTertiary = Color(0xFF8E8E93);

  // Semantic Apple Accents
  static const Color _accentGreen = Color(0xFF248A3D); // Apple Accessible Green
  static const Color _accentBlue = Color(0xFF007AFF); // Apple Blue
  static const Color _accentAmber = Color(0xFFD97706); // Apple Accessible Amber

  late final SensorUnlockService _service;
  List<TelemetryUnlockFeature> _features = [];
  List<ConnectedDeviceSignal> _devices = [];
  bool _isLoading = true;
  bool _isScanning = false;
  int _selectedFilterIndex = 0; // 0: Vše, 1: Čeká na data, 2: Kalibrováno

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? SensorUnlockService();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final snapshot = await _service.buildSnapshot(widget.profile);
    if (!mounted) return;
    setState(() {
      _features = snapshot.features;
      _devices = snapshot.devices;
      _isLoading = false;
    });
  }

  Future<void> _syncSignals() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    HapticService.light();

    // Re-evaluate features and live snapshot
    final snapshot = await _service.buildSnapshot(widget.profile);
    if (!mounted) return;

    setState(() {
      _features = snapshot.features;
      _devices = snapshot.devices;
      _isScanning = false;
    });
    HapticService.success();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _cardElevated,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _borderColor, width: 0.5),
        ),
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: _accentGreen,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Diagnostika dokončena. ${snapshot.unlockedCount} z ${snapshot.totalCount} toků synchronizováno.',
                style: const TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w500,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<TelemetryUnlockFeature> get _filteredFeatures {
    if (_selectedFilterIndex == 1) {
      return _features
          .where((f) => f.status != SensorUnlockStatus.unlocked)
          .toList();
    } else if (_selectedFilterIndex == 2) {
      return _features
          .where((f) => f.status == SensorUnlockStatus.unlocked)
          .toList();
    }
    return _features;
  }

  TelemetryUnlockFeature? get _nextRecommendedFeature {
    final locked = _features
        .where((f) => f.status != SensorUnlockStatus.unlocked)
        .toList();
    if (locked.isEmpty) return null;
    locked.sort((a, b) => b.progress.compareTo(a.progress));
    return locked.first;
  }

  void _handleAction(TelemetryUnlockFeature feature) {
    HapticService.light();
    switch (feature.id) {
      case 'blood_biomarkers_vault':
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/health_records_vault_screen'),
            builder: (context) =>
                HealthRecordsVaultScreen(profile: widget.profile),
          ),
        );
        break;
      case 'cgm_stream':
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(
              name: '/glucose_command_center_screen',
            ),
            builder: (context) => const GlucoseCommandCenterScreen(),
          ),
        );
        break;
      case 'night_hrv_baseline':
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/sleep_command_center_screen'),
            builder: (context) => const SleepCommandCenterScreen(),
          ),
        );
        break;
      case 'carbon_plate_wear':
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/equipment_shop_screen'),
            builder: (context) => const EquipmentShopScreen(),
          ),
        );
        break;
      case 'lactate_threshold_turnpoint':
      case 'vo2_max_calibrated':
      default:
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/training_plan_screen'),
            builder: (context) => const TrainingPlanScreen(),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlockedCount = _features
        .where((f) => f.status == SensorUnlockStatus.unlocked)
        .length;
    final totalCount = _features.length;
    final unlockedRatio = totalCount > 0 ? unlockedCount / totalCount : 0.0;

    return CyraRefreshScope(
      onRefresh: _load,
      child: Scaffold(
        backgroundColor: _bgOLED,
        appBar: AppBar(
          backgroundColor: _bgOLED,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          leading: IconButton(
            tooltip: 'Back'.tr(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: _textPrimary,
            ),
            onPressed: () {
              HapticService.light();
              Navigator.of(context).pop();
            },
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TELEMETRIE A SENZORY'.tr(),
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Sensors & Telemetry'.tr(),
                  style: const TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh'.tr(),
              icon: _isScanning
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading'.tr(),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _accentBlue,
                          ),
                        ),
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
                      size: 22,
                      color: _textSecondary,
                    ),
              onPressed: _isScanning ? null : _syncSignals,
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? _buildLoadingSkeleton()
              : RefreshIndicator(
                  color: _accentBlue,
                  backgroundColor: _cardElevated,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      // Top Telemetry Overview Card
                      _buildOverviewCard(
                        unlockedCount: unlockedCount,
                        totalCount: totalCount,
                        unlockedRatio: unlockedRatio,
                      ),
                      const SizedBox(height: 16),

                      // Next Recommended Unlock Spotlight Card
                      if (_nextRecommendedFeature != null) ...[
                        _buildRecommendedSpotlightCard(
                          _nextRecommendedFeature!,
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Connected Sources Card
                      if (_devices.isNotEmpty) ...[
                        _buildConnectedSourcesCard(),
                        const SizedBox(height: 16),
                      ],

                      // Segmented Filter Control
                      _buildFilterSegmentedControl(
                        totalCount: totalCount,
                        unlockedCount: unlockedCount,
                      ),
                      const SizedBox(height: 14),

                      // Features List
                      ..._filteredFeatures.map(
                        (feature) => _buildFeatureCard(feature),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildSkeletonPlaceholder(height: 170),
        const SizedBox(height: 16),
        _buildSkeletonPlaceholder(height: 140),
        const SizedBox(height: 16),
        _buildSkeletonPlaceholder(height: 180),
      ],
    );
  }

  Widget _buildSkeletonPlaceholder({required double height}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Loading'.tr(),
              valueColor: AlwaysStoppedAnimation<Color>(
                _textTertiary.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard({
    required int unlockedCount,
    required int totalCount,
    required double unlockedRatio,
  }) {
    final percentage = (unlockedRatio * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'STAV TELEMETRIE'.tr(),
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: _accentGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _accentGreen.withValues(alpha: 0.25),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: _accentGreen,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$unlockedCount / $totalCount aktivních',
                      style: const TextStyle(
                        color: _accentGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Central Gauging Row
          Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: unlockedRatio,
                      semanticsLabel: 'Progress'.tr(),
                      strokeWidth: 6,
                      strokeCap: StrokeCap.round,
                      backgroundColor: Colors.black.withValues(alpha: 0.08),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        _accentGreen,
                      ),
                    ),
                    Text(
                      '$percentage%',
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Biometric Signals Overview'.tr(),
                      style: const TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16.5,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Přehled kalibrace datových toků z hodinek a senzorů pro přesnou analýzu tréninku a regenerace.',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Hairline separator
          Container(height: 0.5, color: Colors.black.withValues(alpha: 0.08)),
          const SizedBox(height: 14),

          // 3-Column Stats Strip
          Row(
            children: [
              _buildStatColumn(
                label: 'Kalibrováno',
                value: '$unlockedCount',
                sublabel: 'aktivní toky',
                color: _accentGreen,
              ),
              Container(
                width: 0.5,
                height: 28,
                color: Colors.black.withValues(alpha: 0.08),
              ),
              _buildStatColumn(
                label: 'Čeká na data',
                value: '${totalCount - unlockedCount}',
                sublabel: 'k ověření',
                color: _accentAmber,
              ),
              Container(
                width: 0.5,
                height: 28,
                color: Colors.black.withValues(alpha: 0.08),
              ),
              _buildStatColumn(
                label: 'Zdroje',
                value: '${_devices.length}',
                sublabel: 'zařízení',
                color: _textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Diagnostic / Sync Trigger
          TactileSpringCard(
            onTap: _isScanning ? null : _syncSignals,
            borderRadius: 12,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor, width: 0.5),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isScanning ? Icons.sync_rounded : Icons.sensors_rounded,
                    size: 16,
                    color: _accentBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isScanning
                        ? 'Scanning sensor signals...'.tr()
                        : 'Ověřit a synchronizovat signály',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn({
    required String label,
    required String value,
    required String sublabel,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendedSpotlightCard(TelemetryUnlockFeature feature) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _accentAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: _accentAmber,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recommended Next Step'.tr().toUpperCase(),
                      style: const TextStyle(
                        color: _accentAmber,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      feature.title,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TactileSpringCard(
                onTap: () => _handleAction(feature),
                borderRadius: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7.5,
                  ),
                  decoration: BoxDecoration(
                    color: _accentAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _accentAmber.withValues(alpha: 0.25),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        feature.actionButtonLabel ?? 'Train'.tr(),
                        style: const TextStyle(
                          color: _accentAmber,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: _accentAmber,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            feature.requirementExplanation,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectedSourcesCard() {
    final activeDevicesCount = _devices
        .where((d) => d.quality == DeviceSignalQuality.connected)
        .length;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'PŘIPOJENÉ ZDROJE SENZORŮ',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '$activeDevicesCount aktivní',
                  style: const TextStyle(
                    color: _accentGreen,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < _devices.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 60),
                child: Container(
                  height: 0.5,
                  color: Colors.black.withValues(alpha: 0.08),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _cardElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor, width: 0.5),
                    ),
                    child: Icon(
                      _devices[i].icon,
                      size: 18,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _devices[i].deviceName,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            letterSpacing: -0.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _devices[i].providedSignals.join(' · '),
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  _devices[i].quality ==
                                      DeviceSignalQuality.connected
                                  ? _accentGreen
                                  : _accentAmber,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _devices[i].quality == DeviceSignalQuality.connected
                                ? 'Aktivní'
                                : 'Čeká na data',
                            style: TextStyle(
                              color:
                                  _devices[i].quality ==
                                      DeviceSignalQuality.connected
                                  ? _accentGreen
                                  : _accentAmber,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _devices[i].lastSyncTimeFormatted,
                        style: const TextStyle(
                          color: _textTertiary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterSegmentedControl({
    required int totalCount,
    required int unlockedCount,
  }) {
    final pendingCount = totalCount - unlockedCount;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Row(
        children: [
          _buildSegmentButton(0, 'Vše ($totalCount)'),
          _buildSegmentButton(1, 'Čeká na data ($pendingCount)'),
          _buildSegmentButton(2, 'Kalibrováno ($unlockedCount)'),
        ],
      ),
    );
  }

  Widget _buildSegmentButton(int index, String label) {
    final isSelected = _selectedFilterIndex == index;

    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        key: Key('segment_filter_$index'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticService.selection();
          setState(() => _selectedFilterIndex = index);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7.5),
          decoration: BoxDecoration(
            color: isSelected ? _cardSubtle : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: isSelected
                ? Border.all(color: _borderActive, width: 0.5)
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? _textPrimary : _textSecondary,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard(TelemetryUnlockFeature feature) {
    final bool isUnlocked = feature.status == SensorUnlockStatus.unlocked;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Icon, Title, Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _cardElevated,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: _borderColor, width: 0.5),
                  ),
                  child: Icon(
                    feature.icon,
                    color: isUnlocked ? _accentGreen : _textSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        feature.category.toUpperCase(),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        feature.title,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? _accentGreen.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isUnlocked
                          ? _accentGreen.withValues(alpha: 0.25)
                          : _borderColor,
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isUnlocked
                            ? Icons.check_circle_rounded
                            : Icons.hourglass_empty_rounded,
                        size: 12,
                        color: isUnlocked ? _accentGreen : _textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isUnlocked ? 'Unlocked'.tr() : 'Waiting for data'.tr(),
                        style: TextStyle(
                          color: isUnlocked ? _accentGreen : _textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              feature.description,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),

            // Progress bar if in progress or waiting
            if (!isUnlocked && feature.progress > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: feature.progress,
                  minHeight: 4,
                  backgroundColor: Colors.black.withValues(alpha: 0.08),
                  valueColor: const AlwaysStoppedAnimation<Color>(_accentBlue),
                  semanticsLabel: feature.title,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                feature.progressLabel,
                style: const TextStyle(color: _textTertiary, fontSize: 11.5),
              ),
              const SizedBox(height: 10),
            ],

            // Requirement explanation card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 13,
                        color: _textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isUnlocked
                            ? 'Signal Status'.tr().toUpperCase()
                            : 'Required Data'.tr().toUpperCase(),
                        style: const TextStyle(
                          color: _textTertiary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    feature.requirementExplanation,
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.watch_rounded,
                        size: 13,
                        color: _textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          feature.hardwareNote,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (feature.actionButtonLabel != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TactileSpringCard(
                  onTap: () => _handleAction(feature),
                  borderRadius: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: _cardElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor, width: 0.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          feature.actionButtonLabel!,
                          style: const TextStyle(
                            color: _accentBlue,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: _accentBlue,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
