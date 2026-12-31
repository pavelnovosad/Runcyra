import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../models/athlete_trophy_case_models.dart';
import '../../services/athlete/athlete_trophy_case_service.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/effects/spatial_3d_tilt_card.dart';
import '../../widgets/effects/spatial_3d_trophy_showcase.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../widgets/social/cinematic_reel_story_modal.dart';

class AthleteHolographicTrophyScreen extends StatefulWidget {
  final String? athleteName;

  const AthleteHolographicTrophyScreen({super.key, this.athleteName});

  @override
  State<AthleteHolographicTrophyScreen> createState() =>
      _AthleteHolographicTrophyScreenState();
}

class _AthleteHolographicTrophyScreenState
    extends State<AthleteHolographicTrophyScreen> {
  static const Color _bgDark = AppTheme.shellBackground;
  static const Color _cardBg = AppTheme.shellSurface;
  static const Color _neonCyan = Color(0xFF0056CC);
  static const Color _neonGold = Color(0xFFB45309);
  static const Color _neonPurple = Color(0xFF7E22CE);

  final AthleteTrophyCaseService _service = AthleteTrophyCaseService.instance;

  AthleteHolographicIdentity? _identity;
  AthleteTrophyItem? _selectedTrophy;
  TrophyMaterial _activeMaterial = TrophyMaterial.gold24K;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadIdentity();
  }

  Future<void> _loadIdentity() async {
    final identity = await _service.getAthleteIdentity(
      athleteName: widget.athleteName,
    );
    if (!mounted) return;
    setState(() {
      _identity = identity;
      _selectedTrophy = identity.trophies.isNotEmpty
          ? identity.trophies.first
          : null;
      if (_selectedTrophy != null) {
        _activeMaterial = _selectedTrophy!.material;
      }
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _identity == null) {
      return Scaffold(
        backgroundColor: _bgDark,
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              color: _neonCyan,
              semanticsLabel: 'Loading'.tr(),
            ),
          ),
        ),
      );
    }

    final identity = _identity!;
    final records = identity.records;
    final trophy = _selectedTrophy;

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back'.tr(context),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppTheme.shellText,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _neonGold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neonGold.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: _neonGold,
                    size: 14,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'HALL OF FAME',
                    style: TextStyle(
                      color: _neonGold,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Hall of Fame & 3D Card'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Share to Stories'.tr(context),
            icon: const Icon(Icons.share_rounded, color: _neonCyan),
            onPressed: () => _openStoryStudio(identity),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Interactive 3D Tilt Athlete Card
              _build3DTiltAthleteCard(identity, records),

              const SizedBox(height: 20),

              // 2. Interactive 3D Trophy Showcase
              if (trophy != null) ...[
                _build3DTrophyShowcaseCard(trophy),
                const SizedBox(height: 20),
              ],

              // 3. Trophy & Medal Cabinet Grid
              _buildTrophyCabinetSection(identity),

              const SizedBox(height: 20),

              // 4. Personal Records Grid
              _buildPersonalRecordsCard(records),

              const SizedBox(height: 24),

              // 5. 9:16 Social Story Export CTA
              _buildShareStoryCta(identity),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _build3DTiltAthleteCard(
    AthleteHolographicIdentity identity,
    AthletePersonalRecords records,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '3D HOLOGRAPHIC ATHLETE CARD'.tr(context),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
            Text(
              'Touch to tilt the card'.tr(context),
              style: TextStyle(
                color: _neonCyan.withValues(alpha: 0.7),
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Spatial3DTiltCard(
          height: 230,
          borderRadius: 24,
          elevation: 20,
          enableGlare: true,
          glareIntensity: 0.55,
          layers: [
            // Layer 1: Background Cyber Shield Hologram (depth -15)
            Spatial3DLayer(
              depth: -15,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const RadialGradient(
                    center: Alignment(-0.6, -0.6),
                    radius: 1.2,
                    colors: [
                      AppTheme.shellSurfaceAlt,
                      AppTheme.shellSurface,
                      AppTheme.shellBackground,
                    ],
                  ),
                ),
              ),
            ),

            // Layer 2: Core Identity Details (depth 10)
            Spatial3DLayer(
              depth: 10,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _neonCyan.withValues(alpha: 0.15),
                                border: Border.all(color: _neonCyan, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: _neonCyan.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: ExcludeSemantics(
                                  child: Text(
                                    '⚡',
                                    style: TextStyle(fontSize: 22),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  identity.fullName.toUpperCase(),
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                Text(
                                  identity.callsign,
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _neonGold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _neonGold.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            'LVL ${identity.athleteLevel}',
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Personal Bests Strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.shellSurfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.hairline),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildCardStat(
                            '5K PB',
                            records.formatDuration(records.fiveKm),
                          ),
                          _buildCardStat(
                            '10K PB',
                            records.formatDuration(records.tenKm),
                          ),
                          _buildCardStat(
                            '21.1K PB',
                            records.formatDuration(records.halfMarathon),
                          ),
                          _buildCardStat('VO2 MAX', '${records.vo2Max}'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Layer 3: Floating Hologram Badges & License Code (depth 30)
            Spatial3DLayer(
              depth: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 72, 20, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _neonPurple.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _neonPurple.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        identity.divisionTier,
                        style: const TextStyle(
                          color: _neonPurple,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Text(
                      identity.licenseCode,
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 9,
                        letterSpacing: 1.2,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          child: const SizedBox.expand(),
        ),
      ],
    );
  }

  Widget _buildCardStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _build3DTrophyShowcaseCard(AthleteTrophyItem trophy) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: _neonGold,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    trophy.title,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _neonGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  trophy.achievementValue,
                  style: const TextStyle(
                    color: _neonGold,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            trophy.subtitle,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),

          // Interactive 3D Trophy Showcase Canvas
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 280,
              width: double.infinity,
              color: AppTheme.shellSurfaceAlt,
              child: Spatial3DTrophyShowcase(
                design: trophy.design,
                material: _activeMaterial,
                athleteName: _identity!.fullName,
                eventTitle: trophy.title,
                achievement: trophy.achievementValue,
                height: 280,
                autoRotate: true,
                showReflection: true,
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Material Finish Switcher
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildMaterialButton(
                  '24K Gold'.tr(context),
                  TrophyMaterial.gold24K,
                  _neonGold,
                ),
                const SizedBox(width: 8),
                _buildMaterialButton(
                  'Platinum'.tr(context),
                  TrophyMaterial.cyberPlatinum,
                  const Color(0xFFE2E8F0),
                ),
                const SizedBox(width: 8),
                _buildMaterialButton(
                  'Bronze'.tr(context),
                  TrophyMaterial.olympicBronze,
                  const Color(0xFFCD7F32),
                ),
                const SizedBox(width: 8),
                _buildMaterialButton(
                  'Obsidian'.tr(context),
                  TrophyMaterial.obsidianHolo,
                  const Color(0xFFBD00FF),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            trophy.loreDescription,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMaterialButton(String label, TrophyMaterial mat, Color accent) {
    final isSelected = _activeMaterial == mat;

    return CyraFocusableTap(
      useMaterialInk: true,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        HapticService.selection();
        setState(() => _activeMaterial = mat);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.14)
              : AppTheme.shellSurfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? accent : AppTheme.hairline,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? accent : AppTheme.shellText,
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTrophyCabinetSection(AthleteHolographicIdentity identity) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SemanticHeading(
          level: 2,
          child: Text(
            'MEDAL & SEGMENT TROPHY CASE'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          role: SemanticsRole.radioGroup,
          container: true,
          explicitChildNodes: true,
          child: Column(
            children: [
              for (int i = 0; i < identity.trophies.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (context) {
                    final t = identity.trophies[i];
                    final isSelected = _selectedTrophy?.id == t.id;

                    return CyraFocusableTap(
                      useMaterialInk: true,
                      expand: true,
                      selected: isSelected,
                      checked: isSelected,
                      inMutuallyExclusiveGroup: true,
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        HapticService.selection();
                        setState(() {
                          _selectedTrophy = t;
                          _activeMaterial = t.material;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _neonGold.withValues(alpha: 0.1)
                              : _cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? _neonGold : AppTheme.hairline,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: _neonGold.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _neonGold.withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.emoji_events_rounded,
                                  color: _neonGold,
                                  size: 24,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.title,
                                    style: const TextStyle(
                                      color: AppTheme.shellText,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${t.eventCategory} • +${t.xpReward} XP',
                                    style: const TextStyle(
                                      color: AppTheme.shellMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              t.achievementValue,
                              style: const TextStyle(
                                color: _neonGold,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPersonalRecordsCard(AthletePersonalRecords records) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ALL-TIME PERSONAL RECORDS (PR)'.tr(context),
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                'Total: {dist}'
                    .tr(context)
                    .replaceAll(
                      '{dist}',
                      UnitPreferencesService.instance.formatDistance(
                        records.totalKilometersAllTime,
                        decimals: 0,
                      ),
                    ),
                style: TextStyle(
                  color: _neonCyan.withValues(alpha: 0.8),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildPrCell('1 000 m', records.formatDuration(records.oneKm)),
              _buildPrCell('5 000 m', records.formatDuration(records.fiveKm)),
              _buildPrCell(
                UnitPreferencesService.instance.isImperial ? '6.2 mi' : '10 km',
                records.formatDuration(records.tenKm),
              ),
              _buildPrCell(
                UnitPreferencesService.instance.isImperial
                    ? '13.1 mi'
                    : '21,1 km',
                records.formatDuration(records.halfMarathon),
              ),
              _buildPrCell(
                UnitPreferencesService.instance.isImperial
                    ? '26.2 mi'
                    : '42,2 km',
                records.formatDuration(records.marathon),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrCell(String distance, String time) {
    return Column(
      children: [
        Text(
          time,
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          distance,
          style: const TextStyle(color: AppTheme.shellMuted, fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildShareStoryCta(AthleteHolographicIdentity identity) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _openStoryStudio(identity),
        icon: const Icon(Icons.movie_creation_outlined, size: 20),
        label: Text('SHARE TO STORIES (9:16)'.tr(context)),
        style: ElevatedButton.styleFrom(
          backgroundColor: _neonCyan,
          foregroundColor: AppTheme.onSurfaceForBackground(_neonCyan),
          iconColor: AppTheme.onSurfaceForBackground(_neonCyan),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: 0.8,
          ),
          elevation: 5,
          shadowColor: _neonCyan.withValues(alpha: 0.4),
        ).withDualContrastFocus(),
      ),
    );
  }

  void _openStoryStudio(AthleteHolographicIdentity identity) {
    HapticService.selection();
    final trophy = _selectedTrophy ?? identity.trophies.first;
    CinematicReelStoryModal.show(
      context,
      athleteName: identity.fullName,
      activityTitle: trophy.title,
      distanceKm: 21.0975,
      paceFormatted: UnitPreferencesService.instance.formatPaceSecondsPerKm(
        241,
      ),
      durationFormatted: trophy.achievementValue,
      powerWatts: 295,
      bpm: 168,
      accentColor: _neonGold,
    );
  }
}
