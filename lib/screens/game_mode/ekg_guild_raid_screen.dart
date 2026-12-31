import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_motion.dart';

class EkgGuildRaidScreen extends StatefulWidget {
  const EkgGuildRaidScreen({super.key});

  @override
  State<EkgGuildRaidScreen> createState() => _EkgGuildRaidScreenState();
}

class _EkgGuildRaidScreenState extends State<EkgGuildRaidScreen>
    with TickerProviderStateMixin {
  // Boss Data
  final double _bossMaxHp = 10000.0;
  double _bossCurrentHp = 7840.0;
  final String _bossNameKey = 'SMOG DRAGON (CYBERNETIC)';
  DateTime? _lastCritAnnouncement;

  // Guild members list with dynamic telemetry
  final List<Map<String, dynamic>> _guildMembers = [
    {
      'nameKey': 'Me (Runner)',
      'name': 'Me (Runner)',
      'hr': 142,
      'speed': '12.4 km/h',
      'damage': 1240,
      'zone': 3,
      'avatar': '⚡',
    },
  ];

  Timer? _raidTimer;
  late AnimationController _bossGlowController;
  late final Animation<double> _dragonOpacityAnimation;
  late AnimationController _ekgWaveController;

  // Floating damage indicators list
  final List<Map<String, dynamic>> _floatingHits = [];
  final math.Random _random = math.Random();

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _darkBg = Colors.black;
  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonPurple = Color(0xFFBF5AF2);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _neonPink = Color(0xFFFF453A);
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);
  final ValueNotifier<int> _raidTickNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _bossGlowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _dragonOpacityAnimation = _bossGlowController.drive(
      Tween<double>(begin: 0.35, end: 0.50),
    );

    _ekgWaveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
    _startRaidSimulation();
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _bossGlowController.stop();
      _ekgWaveController.stop();
    } else {
      if (!_bossGlowController.isAnimating) {
        _bossGlowController.repeat(reverse: true);
      }
      if (!_ekgWaveController.isAnimating) {
        _ekgWaveController.repeat();
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.removeListener(_syncContinuousMotion);
    _raidTimer?.cancel();
    _raidTickNotifier.dispose();
    _bossGlowController.dispose();
    _ekgWaveController.dispose();
    super.dispose();
  }

  void _startRaidSimulation() {
    _raidTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final route = ModalRoute.of(context);
      if ((route != null && !route.isCurrent) ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      // Boss takes periodic damage from guild members
      for (var member in _guildMembers) {
        // Adjust HR slightly
        final change = _random.nextInt(7) - 3;
        member['hr'] = (member['hr'] + change).clamp(90, 195);

        // Re-classify zone
        final hr = member['hr'] as int;
        if (hr < 120) {
          member['zone'] = 2;
        } else if (hr < 145) {
          member['zone'] = 3;
        } else if (hr < 170) {
          member['zone'] = 4;
        } else {
          member['zone'] = 5;
        }

        // Damage multiplier by zone
        double multiplier = 1.0;
        bool isCrit = false;
        if (member['zone'] == 5) {
          multiplier = 2.5; // Zone 5 is anaerobic, critical strike!
          isCrit = true;
        } else if (member['zone'] == 4) {
          multiplier = 1.8;
        } else if (member['zone'] == 3) {
          multiplier = 1.3;
        }

        double dmgDelta = (15 + _random.nextInt(25)) * multiplier;
        member['damage'] = (member['damage'] as int) + dmgDelta.round();
        _bossCurrentHp -= dmgDelta;

        // Add floating damage indicator for Zone 5
        if (isCrit && _random.nextDouble() > 0.4) {
          final String memberName = member.containsKey('nameKey')
              ? (member['nameKey'] as String).tr()
              : (member['name'] as String);
          final critText = '{name} CRIT! -{dmg}'.trWith({
            'name': memberName,
            'dmg': dmgDelta.round().toString(),
          });
          _spawnFloatingHit(critText, _neonPink);
          final now = DateTime.now();
          if (_lastCritAnnouncement == null ||
              now.difference(_lastCritAnnouncement!) >=
                  const Duration(seconds: 4)) {
            _lastCritAnnouncement = now;
            unawaited(AccessibilityAnnouncer.announce(context, critText));
          }
        }
      }

      if (_bossCurrentHp <= 0) {
        HapticService.success();
        _bossCurrentHp = _bossMaxHp; // auto-revive for testing
        final revivedText = 'BOSS RESET - REVIVED!'.tr();
        _spawnFloatingHit(revivedText, _neonGold);
        unawaited(AccessibilityAnnouncer.announce(context, revivedText));
      }
      _raidTickNotifier.value++;
    });
  }

  void _spawnFloatingHit(String text, Color color) {
    _floatingHits.add({
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'text': text,
      'color': color,
      'x': 50 + _random.nextDouble() * 150,
      'y': 60 + _random.nextDouble() * 50,
      'opacity': 1.0,
    });
    _raidTickNotifier.value++;

    // Remove hit after 1s
    Timer(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      _floatingHits.removeWhere((h) => h['opacity'] <= 0.0);
      _raidTickNotifier.value++;
    });
  }

  void _performManualStrike() {
    HapticService.heavy();
    double dmg = 350.0;
    _bossCurrentHp -= dmg;
    _guildMembers[0]['damage'] =
        (_guildMembers[0]['damage'] as int) + dmg.round();
    final strikeText = 'YOUR RUN STRIKE! -{dmg}'.trWith({
      'dmg': dmg.round().toString(),
    });
    _spawnFloatingHit(strikeText, _neonCyan);
    if (ModalRoute.of(context)?.isCurrent != false &&
        !AppMotion.pauseLiveUpdates.value) {
      unawaited(AccessibilityAnnouncer.announce(context, strikeText));
    }
  }

  Color _getZoneColor(int zone) {
    switch (zone) {
      case 5:
        return _neonPink;
      case 4:
        return _neonGold;
      case 3:
        return _neonCyan;
      case 2:
      default:
        return Color(0xFF30D158);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'EKG Guild Boss Raid'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header brief
                    Text(
                      'CARDIO GUILD RAID ARENA'.tr(),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Defeat cybernetic bosses with cooperative training. Zone 5 running (anaerobic threshold) triggers Critical Strikes. Monitor live ECG telemetry from guild runners.'
                          .tr(),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 1. Boss graphics card
                    ValueListenableBuilder<int>(
                      valueListenable: _raidTickNotifier,
                      builder: (context, _, _) {
                        final liveHpPercent = (_bossCurrentHp / _bossMaxHp)
                            .clamp(0.0, 1.0);
                        return _buildBossCard(liveHpPercent);
                      },
                    ),
                    const SizedBox(height: 16),

                    // Quick action to trigger manual runner attack (mock)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _neonCyan,
                        foregroundColor: _darkBg,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 8,
                      ).withDualContrastFocus(),
                      onPressed: _performManualStrike,
                      icon: const Icon(Icons.fitness_center_rounded),
                      label: Text(
                        'EXECUTE MANUAL RUNNER STRIKE'.tr(),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 2. Guild members live telemetry section
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'GUILD LIVE TELEMETRY (ECG PULSES)'.tr(),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
              sliver: SliverList.builder(
                itemCount: _guildMembers.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: ValueListenableBuilder<int>(
                      valueListenable: _raidTickNotifier,
                      builder: (context, _, _) {
                        return _buildMemberTelemetryCard(_guildMembers[index]);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBossCard(double hpPercent) {
    final bossContent = SizedBox(
      height: 190,
      child: Stack(
        children: [
          // Matrix space background
          Positioned.fill(
            child: RepaintBoundary(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                ),
                itemCount: 32,
                itemBuilder: (context, index) => Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.03),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Dragon character art silhouette (styled container representation)
          Positioned(
            bottom: 10,
            right: 20,
            child: FadeTransition(
              opacity: _dragonOpacityAnimation,
              child: const ExcludeSemantics(
                child: Text('🐉', style: TextStyle(fontSize: 96)),
              ),
            ),
          ),

          // Boss status details
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _neonPink.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'WEEKEND GUILD RAID'.tr(),
                        style: const TextStyle(
                          color: _neonPink,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _bossNameKey.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Remaining HP: {curr} / {max}'.trWith({
                        'curr': _bossCurrentHp.round().toString(),
                        'max': _bossMaxHp.round().toString(),
                      }),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),

                // Neon HP Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'BOSS HEALTH POOL:'.tr(),
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${(hpPercent * 100).toStringAsFixed(1)}%',
                          style: const TextStyle(
                            color: _neonPink,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label: 'BOSS HEALTH POOL:'.tr(),
                      value:
                          '${(hpPercent.clamp(0.0, 1.0) * 100).toStringAsFixed(1)}%',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Stack(
                              children: [
                                Container(
                                  height: 12,
                                  color: AppTheme.progressTrack,
                                ),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  height: 12,
                                  width:
                                      constraints.maxWidth *
                                      hpPercent.clamp(0.0, 1.0),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [_neonPurple, _neonPink],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _neonPink.withValues(alpha: 0.5),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Floating damage hits representation
          ..._floatingHits.map((hit) {
            return Positioned(
              left: hit['x'] as double,
              top: hit['y'] as double,
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Text(
                  hit['text'] as String,
                  style: TextStyle(
                    color: hit['color'] as Color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    shadows: const [
                      Shadow(
                        color: Colors.black,
                        blurRadius: 4,
                        offset: Offset(1, 1),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _bossGlowController,
        child: bossContent,
        builder: (context, child) {
          final double glowVal = _bossGlowController.value;
          return CyraCard(
            tone: CyraCardTone.dark,
            radius: 28,
            glow: _neonPink.withValues(alpha: 0.25 + glowVal * 0.2),
            padding: EdgeInsets.zero,
            child: child!,
          );
        },
      ),
    );
  }

  Widget _buildMemberTelemetryCard(Map<String, dynamic> member) {
    final int zone = member['zone'] as int;
    final int hr = member['hr'] as int;
    final Color zoneColor = _getZoneColor(zone);
    final isCritZone = zone == 5;

    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      borderRadius: BorderRadius.circular(22),
      onTap: () => HapticService.selection(),
      child: CyraCard(
        tone: CyraCardTone.dark,
        radius: 22,
        glow: isCritZone
            ? _neonPink.withValues(alpha: 0.3)
            : zoneColor.withValues(alpha: 0.1),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Avatar with zone ring
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: zoneColor, width: 2.0),
                    color: Colors.white.withValues(alpha: 0.02),
                  ),
                  alignment: Alignment.center,
                  child: ExcludeSemantics(
                    child: Text(
                      member['avatar'],
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
                if (isCritZone)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _neonPink,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'CRIT'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 7,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),

            // Name and damage stats
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        member.containsKey('nameKey')
                            ? (member['nameKey'] as String).tr()
                            : (member['name'] as String),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: zoneColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'ZONE {zone}'.trWith({'zone': zone.toString()}),
                          style: TextStyle(
                            color: zoneColor,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Speed: {speed}'.trWith({
                          'speed': member['speed'].toString(),
                        }),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 10,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'Damage: {dmg} DMG'.trWith({
                          'dmg': member['damage'].toString(),
                        }),
                        style: TextStyle(
                          color: isCritZone ? _neonPink : _textWhite,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),

            // Live EKG Pulse representation
            SizedBox(
              width: 70,
              height: 40,
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _ekgWaveController,
                  builder: (context, child) {
                    return RepaintBoundary(
                      child: CustomPaint(
                        painter: _EkgPulsePainter(
                          animationVal: _ekgWaveController.value,
                          color: zoneColor,
                          isCrit: isCritZone,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Heart rate digits
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$hr',
                  style: TextStyle(
                    color: zoneColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
                const Text(
                  'BPM',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EkgPulsePainter extends CustomPainter {
  final double animationVal;
  final Color color;
  final bool isCrit;

  _EkgPulsePainter({
    required this.animationVal,
    required this.color,
    required this.isCrit,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final double midY = height / 2;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = isCrit ? 2.0 : 1.5
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(0, midY);

    // Dynamic EKG QRS Wave formula
    for (double x = 0; x <= width; x += 1) {
      final double normalizedX = x / width;
      // create a single localized EKG pulse peak moving left-to-right
      final double dist = (normalizedX - animationVal).abs();
      double waveVal = 0.0;

      if (dist < 0.15) {
        // High spike QRS simulation
        final double phase = (normalizedX - animationVal) / 0.15;
        if (phase < -0.5) {
          waveVal = math.sin((phase + 1) * math.pi) * 4; // P wave
        } else if (phase < 0) {
          waveVal = -math.sin(-phase * math.pi) * 16; // S dip
        } else if (phase < 0.5) {
          waveVal =
              math.sin(phase * 2 * math.pi) * (isCrit ? 26 : 18); // R peak!
        } else {
          waveVal = -math.sin((1 - phase) * math.pi) * 8; // T wave
        }
      }

      path.lineTo(x, midY - waveVal);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EkgPulsePainter oldDelegate) {
    return oldDelegate.animationVal != animationVal ||
        oldDelegate.color != color ||
        oldDelegate.isCrit != isCrit;
  }
}
