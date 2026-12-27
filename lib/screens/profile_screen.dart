// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../localization/app_strings.dart';
import '../services/accessibility_announcer.dart';
import '../models/athlete_identity_profile.dart';
import '../models/equipment_intelligence_models.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import '../models/wellness_functional_age.dart';
import '../models/wellness_snapshot.dart';
import '../services/game_mode_service.dart';
import '../services/training/training_service.dart';
import '../services/training/vo2max_estimation_service.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/equipment_intelligence_service.dart';
import '../services/wellness/wellness_service.dart';
import '../services/wellness/wellness_functional_age_service.dart';
import '../widgets/personal_bests/personal_bests_progression_hub.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/profile/profile_equipment_section.dart';
import '../widgets/profile/profile_zones_section.dart';
import 'profile/device_signal_command_screen.dart';
import 'profile/recovery_center_screen.dart';
import 'profile/sensor_unlock_hub_screen.dart';
import 'profile/settings_screen.dart';
import 'profile/user_context_screen.dart';
import 'profile/wellness_detail_screen.dart';
import '../widgets/social/athlete_qr_sheet.dart';
import '../widgets/social/athlete_connections_sheet.dart';
import '../services/social/athlete_connection_service.dart';
import 'wellness/scientific_labs_screen.dart';
import 'game_mode/equipment_shop_screen.dart';
import 'training/training_plan_screen.dart';
import '../services/training/zone_auto_calibration_service.dart';

typedef _ProfileAnalyticsInput = ({
  UserProfile profile,
  List<TrainingSession> sessions,
  WellnessSnapshot? wellnessSnapshot,
  DateTime referenceDate,
});

typedef _ProfileAnalyticsOutput = ({
  UserProfile updatedProfile,
  bool didAutoCalibrate,
  EquipmentIntelligenceSnapshot equipmentSnapshot,
  WellnessFunctionalAgeInsight? functionalAgeInsight,
});

_ProfileAnalyticsOutput _computeProfileAnalyticsIsolate(
  _ProfileAnalyticsInput input,
) {
  var updatedProfile = input.profile;
  var didAutoCalibrate = false;
  if (input.profile.zoneConfig.autoCalibrate) {
    final estimated = const ZoneAutoCalibrationService()
        .estimateConfigFromHistory(
          sessions: input.sessions,
          currentConfig: input.profile.zoneConfig,
        );
    if (estimated.maxHeartRate != input.profile.zoneConfig.maxHeartRate ||
        estimated.restingHeartRate !=
            input.profile.zoneConfig.restingHeartRate) {
      updatedProfile = input.profile.copyWith(
        zoneConfig: estimated.copyWith(autoCalibrate: true),
      );
      didAutoCalibrate = true;
    }
  }

  final equipmentSnapshot = const EquipmentIntelligenceService().build(
    equipment: updatedProfile.equipment,
    sessions: input.sessions,
    profile: updatedProfile,
    now: input.referenceDate,
  );

  WellnessFunctionalAgeInsight? functionalAgeInsight;
  if (input.wellnessSnapshot != null) {
    try {
      functionalAgeInsight = const WellnessFunctionalAgeService().build(
        profile: updatedProfile,
        snapshot: input.wellnessSnapshot!,
        sessions: input.sessions,
        referenceDate: input.referenceDate,
        vo2Service: Vo2MaxEstimationService(),
      );
    } catch (_) {
      functionalAgeInsight = null;
    }
  }

  return (
    updatedProfile: updatedProfile,
    didAutoCalibrate: didAutoCalibrate,
    equipmentSnapshot: equipmentSnapshot,
    functionalAgeInsight: functionalAgeInsight,
  );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.refreshRevision = 0});

  final int refreshRevision;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserProfileService _profileService = UserProfileService();
  final AthleteIdentityService _identityService = AthleteIdentityService();
  final GameModeService _gameModeService = GameModeService();
  final TrainingService _trainingService = TrainingService();
  final WellnessService _wellnessService = WellnessService.instance;
  UserProfile? _profile;
  AthleteIdentityProfile? _identity;
  List<TrainingSession> _sessions = const [];
  Map<String, EquipmentUsageSummary> _equipmentStats = {};
  EquipmentIntelligenceSnapshot _equipmentSnapshot =
      const EquipmentIntelligenceSnapshot.empty();
  WellnessSnapshot? _wellnessSnapshot;
  List<WellnessSourceInfo> _wellnessSources = const [];
  WellnessFunctionalAgeInsight? _functionalAgeInsight;
  bool _isLoading = true;
  bool _isActivityDataLoading = true;
  int _profileLoadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    final generation = ++_profileLoadGeneration;
    final isInitialLoad = _profile == null;
    final showActivityPlaceholders = _sessions.isEmpty;
    if (mounted) {
      setState(() {
        if (isInitialLoad) {
          _isLoading = true;
        }
        _isActivityDataLoading = showActivityPlaceholders;
      });
    }

    try {
      final results = await Future.wait([
        _profileService.getProfile(),
        _identityService.load(fallbackName: 'Athlete'),
      ]);
      final profile = results[0] as UserProfile;
      final identity = results[1] as AthleteIdentityProfile;

      final myUserId =
          'usr_${profile.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';
      unawaited(AthleteConnectionService.instance.init(myUserId));

      if (generation != _profileLoadGeneration) return;
      if (mounted) {
        setState(() {
          _profile = profile;
          _identity = identity;
          _isLoading = false;
          _isActivityDataLoading = showActivityPlaceholders;
        });
      }

      unawaited(_loadActivityBackedProfileData(profile, generation));
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isActivityDataLoading = false;
        });
      }
    }
  }

  Future<void> _loadActivityBackedProfileData(
    UserProfile profile,
    int generation,
  ) async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || generation != _profileLoadGeneration) return;

      final sessionsFuture = _trainingService.getAllTrainingSessions();
      final wellnessSnapshotFuture = _wellnessService
          .getSnapshot()
          .then<dynamic>((v) => v)
          .catchError((e) {
            debugPrint('Error loading wellness snapshot: $e');
            return null;
          });
      final wellnessSourcesFuture = _wellnessService
          .getSources()
          .then<dynamic>((v) => v)
          .catchError((e) {
            debugPrint('Error loading wellness sources: $e');
            return null;
          });
      final loaded = await Future.wait([
        sessionsFuture,
        wellnessSnapshotFuture,
        wellnessSourcesFuture,
      ]);
      final sessions = loaded[0] as List<TrainingSession>;
      final wellnessSnapshot = loaded[1] as WellnessSnapshot?;
      final wellnessSources = loaded[2] as List<WellnessSourceInfo>?;

      final now = DateTime.now();
      final analytics = sessions.length >= 10
          ? await compute(_computeProfileAnalyticsIsolate, (
              profile: profile,
              sessions: sessions,
              wellnessSnapshot: wellnessSnapshot,
              referenceDate: now,
            ))
          : _computeProfileAnalyticsIsolate((
              profile: profile,
              sessions: sessions,
              wellnessSnapshot: wellnessSnapshot,
              referenceDate: now,
            ));
      final updatedProfile = analytics.updatedProfile;
      if (analytics.didAutoCalibrate) {
        await _profileService.saveProfile(updatedProfile);
      }
      final equipmentSnapshot = analytics.equipmentSnapshot;
      final functionalAgeInsight = analytics.functionalAgeInsight;

      if (!mounted || generation != _profileLoadGeneration) return;
      setState(() {
        _profile = updatedProfile;
        _sessions = sessions;
        _equipmentStats = equipmentSnapshot.usageByEquipmentId;
        _equipmentSnapshot = equipmentSnapshot;
        if (wellnessSnapshot != null) {
          _wellnessSnapshot = wellnessSnapshot;
        }
        if (wellnessSources != null) {
          _wellnessSources = wellnessSources;
        }
        if (functionalAgeInsight != null) {
          _functionalAgeInsight = functionalAgeInsight;
        }
        _isActivityDataLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading profile activity data: $e');
      if (mounted && generation == _profileLoadGeneration) {
        setState(() {
          _isActivityDataLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: _isLoading
          ? const SafeArea(child: _ProfileBentoSkeleton())
          : _profile == null
          ? SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.danger.withValues(alpha: 0.14),
                            border: Border.all(
                              color: AppTheme.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.person_off_rounded,
                            color: AppTheme.danger,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Semantics(
                          liveRegion: true,
                          container: true,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Failed to load profile'.tr(context),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Check your connection or try reloading your profile.'
                                    .tr(context),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.blueAccent,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _loadProfile,
                            child: Text(
                              'Retry'.tr(context),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : CyraRefreshScope(
              onRefresh: () async {
                await _loadProfile();
              },
              child: CyraFocusVisibilityScope(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await _loadProfile();
                  },
                  child: CustomScrollView(
                    physics: AppMotion.bouncingScroll,
                    slivers: [
                      CyraSliverNavigationBar(
                        largeTitle: 'Profile'.tr(context),
                        onRefresh: () async {
                          await _loadProfile();
                        },
                        actions: [
                          if (_profile != null) ...[
                            IconButton(
                              icon: const Icon(Icons.qr_code_rounded, size: 20),
                              color: AppTheme.shellText,
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.black.withValues(alpha: 0.06),
                                ),
                                shape: const CircleBorder(),
                              ),
                              tooltip: 'My training QR code'.tr(context),
                              onPressed: () {
                                final myUserId =
                                    'usr_${_profile!.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';
                                AthleteQrSheet.show(
                                  context: context,
                                  userId: myUserId,
                                  name: _profile!.name,
                                  club: 'Runcyra Athletics',
                                  avatarUrl:
                                      _profile!.photoUrl ??
                                      _profile!.localPhotoPath,
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.sensors_rounded, size: 20),
                              color: AppTheme.shellText,
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.black.withValues(alpha: 0.06),
                                ),
                                shape: const CircleBorder(),
                              ),
                              tooltip: 'Telemetry & Data Unlock'.tr(context),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    settings: const RouteSettings(
                                      name: '/sensor_unlock_hub_screen',
                                    ),
                                    builder: (context) => SensorUnlockHubScreen(
                                      profile: _profile!,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                          IconButton(
                            icon: const Icon(Icons.settings_rounded, size: 20),
                            color: AppTheme.shellText,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.black.withValues(alpha: 0.06),
                              ),
                              shape: const CircleBorder(),
                            ),
                            tooltip: 'Settings'.tr(context),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  settings: const RouteSettings(
                                    name: '/settings_screen',
                                  ),
                                  builder: (context) => const SettingsScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            _buildProfileHeader(),
                            const SizedBox(height: 16),
                            _buildAppleHealthOverview(),
                            const SizedBox(height: 24),
                            _buildSectionTitle('Personal Bests'.tr(context)),
                            if (_isActivityDataLoading)
                              _buildDeferredDataCard(
                                icon: Icons.insights_rounded,
                                title: 'Personal Bests'.tr(context),
                                message: 'Loading history...'.tr(context),
                              )
                            else
                              RepaintBoundary(
                                child: PersonalBestsProgressionHub(
                                  profile: _profile!,
                                  sessions: _sessions,
                                  onAddRecord: _showAddRecordDialog,
                                  onImproveDiscipline: _addRecordEntry,
                                  onEditRecord: _editRecordEntry,
                                  onDeleteRecord: _deleteRecordEntry,
                                ),
                              ),
                            const SizedBox(height: 24),
                            _buildSectionTitle('Heart Rate Zones'.tr(context)),
                            ProfileZonesSection(
                              profile: _profile!,
                              sessions: _sessions,
                              isActivityDataLoading: _isActivityDataLoading,
                              onReloadProfile: _loadProfile,
                            ),
                            const SizedBox(height: 24),
                            _buildSectionTitle('Equipment & Shoes'.tr(context)),
                            if (_isActivityDataLoading)
                              _buildDeferredDataCard(
                                icon: Icons.directions_run_rounded,
                                title: 'Equipment & Shoes'.tr(context),
                                message: 'Loading equipment stats...'.tr(
                                  context,
                                ),
                              )
                            else
                              ProfileEquipmentSection(
                                profile: _profile!,
                                equipmentSnapshot: _equipmentSnapshot,
                                equipmentStats: _equipmentStats,
                                onReloadProfile: _loadProfile,
                                onOpenGameShop: _openGameShop,
                              ),
                            const SizedBox(height: 24),
                            _buildSectionTitle(
                              'Settings & Integrations'.tr(context),
                            ),
                            _buildAppleSettingsGroup(),
                            const SizedBox(height: 124),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildAppleHealthOverview() {
    final profile = _profile!;
    final snapshot = _wellnessSnapshot;
    final hasLiveReadiness =
        snapshot != null && snapshot.isLive && snapshot.readinessScore > 0;
    final readiness = hasLiveReadiness ? snapshot.readinessScore : null;
    final activityCount = _sessions.length;
    final activeEquipment = profile.equipment
        .where((item) => !item.isRetired)
        .length;

    double? latestRestingHr;
    if (snapshot != null) {
      for (final day in snapshot.dailySummaries.reversed) {
        final hr = day.restingHr;
        if (hr != null && hr > 0) {
          latestRestingHr = hr;
          break;
        }
      }
    }

    final String restingHrValue;
    final String restingHrSubtitle;
    if (latestRestingHr != null) {
      restingHrValue = '${latestRestingHr.round()} bpm';
      restingHrSubtitle = 'Apple Health';
    } else if (profile.zoneConfig.restingHeartRate != 60) {
      restingHrValue = '${profile.zoneConfig.restingHeartRate} bpm';
      restingHrSubtitle = 'Custom profile'.tr(context);
    } else {
      restingHrValue = '—';
      restingHrSubtitle = 'Not set'.tr(context);
    }

    return Semantics(
      container: true,
      button: true,
      label: 'Fitness & recovery, Readiness: {value}'.trWith(<String, Object?>{
        'value': readiness != null
            ? '$readiness%'
            : 'Awaiting data'.tr(context),
      }, context),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: _openWellnessDetail,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Fitness & Recovery'.tr(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111111),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFFAEAEB2),
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(
                  height: 1,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildAppleMetricTile(
                          title: 'Readiness'.tr(context),
                          value: readiness != null ? '$readiness %' : '—',
                          subtitle: readiness != null
                              ? (readiness >= 80 ? 'Optimal' : 'Recovery').tr(
                                  context,
                                )
                              : 'Awaiting data'.tr(context),
                          accentColor: const Color(0xFF111111),
                        ),
                      ),
                      const VerticalDivider(
                        width: 24,
                        thickness: 0.5,
                        color: Color(0xFFE5E5EA),
                      ),
                      Expanded(
                        child: _buildAppleMetricTile(
                          title: 'Workouts'.tr(context),
                          value: '$activityCount',
                          subtitle: 'Recorded'.tr(context),
                          accentColor: const Color(0xFF111111),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildAppleMetricTile(
                          title: 'Active Shoes'.tr(context),
                          value: '{count} pairs'.trWith(<String, Object?>{
                            'count': activeEquipment,
                          }, context),
                          subtitle: 'Tracked'.tr(context),
                          accentColor: const Color(0xFF111111),
                        ),
                      ),
                      const VerticalDivider(
                        width: 24,
                        thickness: 0.5,
                        color: Color(0xFFE5E5EA),
                      ),
                      Expanded(
                        child: _buildAppleMetricTile(
                          title: 'Resting HR'.tr(context),
                          value: restingHrValue,
                          subtitle: restingHrSubtitle,
                          accentColor: const Color(0xFF111111),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppleMetricTile({
    required String title,
    required String value,
    required String subtitle,
    required Color accentColor,
  }) {
    final spaceIndex = value.indexOf(' ');
    final String primaryPart = spaceIndex > 0
        ? value.substring(0, spaceIndex)
        : value;
    final String unitPart = spaceIndex > 0 ? value.substring(spaceIndex) : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF6C6C70),
            ),
          ),
          const SizedBox(height: 6),
          DimmedFractionMetric(
            integerPart: primaryPart,
            fractionOrUnitPart: unitPart,
            primaryColor: const Color(0xFF111111),
            dimmedColor: const Color(0xFF6C6C70),
            fontSize: 22,
            primaryWeight: FontWeight.w700,
            dimmedScale: 0.62,
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF8E8E93),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleSettingsGroup() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            _buildSettingsRow(
              glyph: IconlyGlyph.heart,
              title: 'Recovery Center'.tr(context),
              onTap: _openRecoveryCenter,
            ),
            const Divider(
              height: 1,
              thickness: 0.5,
              indent: 52,
              color: Color(0xFFE5E5EA),
            ),
            _buildSettingsRow(
              glyph: IconlyGlyph.calendar,
              title: 'Training Plan'.tr(context),
              onTap: _openTrainingPlanner,
            ),
            const Divider(
              height: 1,
              thickness: 0.5,
              indent: 52,
              color: Color(0xFFE5E5EA),
            ),
            _buildSettingsRow(
              glyph: IconlyGlyph.flask,
              title: 'Diagnostics & Tests'.tr(context),
              onTap: _openScientificLabs,
            ),
            const Divider(
              height: 1,
              thickness: 0.5,
              indent: 52,
              color: Color(0xFFE5E5EA),
            ),
            _buildSettingsRow(
              glyph: IconlyGlyph.sliders,
              title: 'Sensors & Telemetry'.tr(context),
              onTap: () {
                if (_profile != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: '/sensor_unlock_hub_screen',
                      ),
                      builder: (context) =>
                          SensorUnlockHubScreen(profile: _profile!),
                    ),
                  );
                }
              },
            ),
            const Divider(
              height: 1,
              thickness: 0.5,
              indent: 52,
              color: Color(0xFFE5E5EA),
            ),
            _buildSettingsRow(
              glyph: IconlyGlyph.sliders,
              title: 'Settings & Connected Services'.tr(context),
              onTap: _openSettings,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsRow({
    required IconlyGlyph glyph,
    required String title,
    required VoidCallback onTap,
  }) {
    final localizedTitle = title.tr(context);
    return Semantics(
      button: true,
      label: localizedTitle,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                IconlyIcon(
                  glyph: glyph,
                  style: IconlyStyle.light,
                  color: const Color(0xFF111111),
                  size: 20,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    localizedTitle,
                    style: const TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFAEAEB2),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeferredDataCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.blueAccent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppTheme.blueAccent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.shellText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 18,
            height: 18,
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: 'Loading'.tr(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    final rawName = _profile?.name.trim() ?? '';
    final displayName = (rawName.isEmpty || rawName.toLowerCase() == 'athlete')
        ? 'Runner'.tr(context)
        : rawName;
    final subtitleParts = <String>[
      if (_identity != null)
        '${_identity!.athleteType.tr(context)} · ${_identity!.primaryGoal.tr(context)}'
      else
        'Runner'.tr(context),
      if (_profile?.birthYear != null)
        '{years} yrs'.trWith(<String, Object?>{
          'years': DateTime.now().year - _profile!.birthYear!,
        }, context),
    ];

    return Semantics(
      container: true,
      label:
          '$displayName, ${_identity?.athleteType.tr(context) ?? 'Runner'.tr(context)}',
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Tooltip(
                  message: 'Change profile photo'.tr(context),
                  child: CyraFocusableTap(
                    semanticLabel: 'Change profile photo'.tr(context),
                    onTap: _pickImage,
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: const Color(0xFFF2F2F7),
                      backgroundImage: _profile?.localPhotoPath != null
                          ? ResizeImage(
                              FileImage(File(_profile!.localPhotoPath!)),
                              width: 168,
                              height: 168,
                            )
                          : (_profile?.photoUrl != null
                                ? ResizeImage(
                                    NetworkImage(_profile!.photoUrl!),
                                    width: 168,
                                    height: 168,
                                  )
                                : null),
                      child:
                          (_profile?.photoUrl == null &&
                              _profile?.localPhotoPath == null)
                          ? const IconlyIcon(
                              glyph: IconlyGlyph.user,
                              style: IconlyStyle.light,
                              size: 26,
                              color: Color(0xFF6C6C70),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 1,
                        child: Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF111111),
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      if (_profile != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _profile!.rank.name,
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  color: const Color(0xFF111111),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF2F2F7),
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  tooltip: 'Edit name'.tr(context),
                  onPressed: _showEditNameDialog,
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  color: const Color(0xFF111111),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF2F2F7),
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  tooltip: 'Profile settings'.tr(context),
                  onPressed: _showEditAthleteContextDialog,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              subtitleParts.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildConnectionsRow()),
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  label: 'Apple Health: Connected'.tr(),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: Color(0xFF248A3D),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Apple Health',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
    );
  }

  Widget _buildConnectionsRow() {
    final myUserId = _profile != null
        ? 'usr_${_profile!.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_')}'
        : 'current_user';
    return ListenableBuilder(
      listenable: AthleteConnectionService.instance,
      builder: (context, _) {
        final following = AthleteConnectionService.instance.getFollowing(
          myUserId,
        );
        final followers = AthleteConnectionService.instance.getFollowers(
          myUserId,
        );

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CyraFocusableTap(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AthleteConnectionsSheet.show(
                  context: context,
                  currentUserId: myUserId,
                  initialTabIndex: 0,
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${following.length}',
                        style: const TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Sleduji',
                        style: TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Text(
              '·',
              style: TextStyle(color: Color(0xFFAEAEB2), fontSize: 12),
            ),
            CyraFocusableTap(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                AthleteConnectionsSheet.show(
                  context: context,
                  currentUserId: myUserId,
                  initialTabIndex: 1,
                );
              },
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${followers.length}',
                      style: const TextStyle(
                        color: Color(0xFF111111),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Followers'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 12),
      child: Semantics(
        header: true,
        headingLevel: 2,
        child: Text(
          title,
          style: const TextStyle(
            color: AppTheme.shellText,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
      ),
    );
  }

  void _openWellnessDetail() {
    final snapshot = _wellnessSnapshot;
    if (snapshot == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/wellness_detail_screen'),
        builder: (context) => WellnessDetailScreen(
          snapshot: snapshot,
          sources: _wellnessSources,
          functionalAgeInsight: _functionalAgeInsight,
          onOpenSources: _openHealthConnections,
        ),
      ),
    );
  }

  void _openRecoveryCenter() {
    final profile = _profile;
    if (profile == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/recovery_center_screen'),
        builder: (context) => RecoveryCenterScreen(profile: profile),
      ),
    );
  }

  void _openTrainingPlanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/training_plan_screen'),
        builder: (context) => const TrainingPlanScreen(),
      ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/settings_screen'),
        builder: (context) => const SettingsScreen(),
      ),
    );
  }

  void _openScientificLabs() {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/scientific_labs_screen'),
        builder: (context) => const ScientificLabsScreen(),
      ),
    );
  }

  Future<void> _openGameShop() async {
    final profile = _profile;
    if (profile == null) return;
    final athlete = await _gameModeService.getAthlete(
      profileName: profile.name,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/equipment_shop_screen'),
        builder: (context) => EquipmentShopScreen(
          initialCoins: 0,
          initialPrestige: athlete.prestige,
          equippedIds: const <String>{},
        ),
      ),
    );
  }

  void _openHealthConnections() {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/device_signal_command_screen'),
        builder: (context) =>
            DeviceSignalCommandScreen(onUpdated: _loadProfile),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}.${date.month}.${date.year}';
  }

  // Dialog methods
  void _showEditNameDialog() {
    final controller = TextEditingController(text: _profile?.name ?? '');
    String? errorText;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Edit Name'.tr()),
          content: TextField(
            controller: controller,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(
              labelText: 'Name'.tr(),
              errorText: errorText,
              border: const OutlineInputBorder(),
            ),
            autofocus: true,
            onChanged: (_) {
              if (errorText != null) {
                setDialogState(() => errorText = null);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel'.tr()),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = controller.text.trim();
                if (name.isEmpty) {
                  final msg = 'Please enter a name.'.tr(dialogContext);
                  setDialogState(() => errorText = msg);
                  AccessibilityAnnouncer.announce(dialogContext, msg);
                  return;
                }
                await _profileService.saveProfile(
                  _profile!.copyWith(name: name),
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                _loadProfile();
              },
              child: Text('Save'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditAthleteContextDialog() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/user_context_screen'),
        builder: (context) => const UserContextScreen(),
      ),
    );
    if (updated == true) {
      _loadProfile();
    }
  }

  void _showAddRecordDialog() {
    String? selectedDiscipline;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Add Record'.tr()),
          content: DropdownButtonFormField<String>(
            initialValue: selectedDiscipline,
            decoration: InputDecoration(
              labelText: 'Discipline'.tr(),
              border: OutlineInputBorder(),
            ),
            items: AthleticsDisciplines.allWithCategories.map((d) {
              return DropdownMenuItem(value: d, child: Text(d));
            }).toList(),
            onChanged: (value) {
              setDialogState(() => selectedDiscipline = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel'.tr()),
            ),
            ElevatedButton(
              onPressed: selectedDiscipline != null
                  ? () {
                      Navigator.pop(dialogContext);
                      _addRecordEntry(selectedDiscipline!);
                    }
                  : null,
              child: Text('Next'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _addRecordEntry(String discipline) {
    final performanceController = TextEditingController();
    final locationController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    final isCyclingPower = discipline.startsWith('Bike Power ');
    String? performanceError;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            'Add {discipline} Record'.trWith({'discipline': discipline}),
          ),
          content: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: performanceController,
                  decoration: InputDecoration(
                    labelText: isCyclingPower
                        ? 'Power (e.g., 920 W, 318)'
                        : 'Performance (e.g., 10.5, 2:15:30)',
                    errorText: performanceError,
                    border: const OutlineInputBorder(),
                  ),
                  autofocus: true,
                  onChanged: (_) {
                    if (performanceError != null) {
                      setDialogState(() => performanceError = null);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: locationController,
                  autofillHints: const [AutofillHints.location],
                  decoration: InputDecoration(
                    labelText: 'Location (optional)'.tr(),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Date'.tr()),
                  subtitle: Text(_formatDate(selectedDate)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: selectedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel'.tr()),
            ),
            ElevatedButton(
              onPressed: () async {
                final perf = performanceController.text.trim();
                if (perf.isEmpty) {
                  final msg = isCyclingPower
                      ? 'Please enter a power value.'.tr(dialogContext)
                      : 'Please enter a performance value.'.tr(dialogContext);
                  setDialogState(() => performanceError = msg);
                  AccessibilityAnnouncer.announce(dialogContext, msg);
                  return;
                }
                final loc = locationController.text.trim();
                final entry = RecordEntry(
                  performance: perf,
                  date: selectedDate,
                  location: loc.isEmpty ? null : loc,
                );
                await _profileService.addRecordEntry(discipline, entry);
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                _loadProfile();
              },
              child: Text('Add'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _editRecordEntry(String discipline, RecordEntry entry) {
    final performanceController = TextEditingController(
      text: entry.performance,
    );
    final locationController = TextEditingController(
      text: entry.location ?? '',
    );
    DateTime selectedDate = entry.date;
    final isCyclingPower = discipline.startsWith('Bike Power ');
    String? performanceError;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            'Edit {discipline} Record'.trWith({'discipline': discipline}),
          ),
          content: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: performanceController,
                  decoration: InputDecoration(
                    labelText: isCyclingPower ? 'Power' : 'Performance',
                    errorText: performanceError,
                    border: const OutlineInputBorder(),
                  ),
                  autofocus: true,
                  onChanged: (_) {
                    if (performanceError != null) {
                      setDialogState(() => performanceError = null);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: locationController,
                  autofillHints: const [AutofillHints.location],
                  decoration: InputDecoration(
                    labelText: 'Location (optional)'.tr(),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Date'.tr()),
                  subtitle: Text(_formatDate(selectedDate)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: selectedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel'.tr()),
            ),
            ElevatedButton(
              onPressed: () async {
                final perf = performanceController.text.trim();
                if (perf.isEmpty) {
                  final msg = isCyclingPower
                      ? 'Please enter a power value.'.tr(dialogContext)
                      : 'Please enter a performance value.'.tr(dialogContext);
                  setDialogState(() => performanceError = msg);
                  AccessibilityAnnouncer.announce(dialogContext, msg);
                  return;
                }
                final loc = locationController.text.trim();
                final updatedEntry = RecordEntry(
                  performance: perf,
                  date: selectedDate,
                  location: loc.isEmpty ? null : loc,
                );
                await _profileService.updateRecordEntry(
                  discipline,
                  entry,
                  updatedEntry,
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                _loadProfile();
              },
              child: Text('Save'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteRecordEntry(String discipline, RecordEntry entry) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete Record'.tr()),
        content: Text(
          'Delete "{performance}" from {discipline}?'.trWith({
            'performance': entry.performance,
            'discipline': discipline,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel'.tr()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await _profileService.deleteRecordEntry(discipline, entry);
              Navigator.pop(dialogContext);
              _loadProfile();
            },
            child: Text('Delete'.tr()),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Choose Photo Source'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            child: Row(
              children: [
                Icon(Icons.camera_alt),
                SizedBox(width: 8),
                Text('Camera'.tr()),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            child: Row(
              children: [
                Icon(Icons.photo_library),
                SizedBox(width: 8),
                Text('Gallery'.tr()),
              ],
            ),
          ),
        ],
      ),
    );

    if (source != null) {
      final image = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (image != null) {
        final updated = _profile!.copyWith(localPhotoPath: image.path);
        await _profileService.saveProfile(updated);
        _loadProfile();
      }
    }
  }
}

class _ProfileBentoSkeleton extends StatelessWidget {
  const _ProfileBentoSkeleton();

  Widget _box({required double height, double radius = 18}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.shellBorder),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _box(height: 156, radius: 24),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _box(height: 88)),
              const SizedBox(width: 10),
              Expanded(child: _box(height: 88)),
            ],
          ),
          const SizedBox(height: 16),
          _box(height: 190, radius: 22),
          const SizedBox(height: 16),
          _box(height: 140, radius: 22),
        ],
      ),
    );
  }
}
