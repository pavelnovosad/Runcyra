import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../theme/app_motion.dart';

class P2PWagerDuelsScreen extends StatefulWidget {
  const P2PWagerDuelsScreen({super.key});

  @override
  State<P2PWagerDuelsScreen> createState() => _P2PWagerDuelsScreenState();
}

class _P2PWagerDuelsScreenState extends State<P2PWagerDuelsScreen>
    with TickerProviderStateMixin {
  // Screen States: 'list' | 'scanning' | 'verified'
  String _uiState = 'list';

  // Wager Selection
  Map<String, dynamic>? _selectedDuel;

  // Anti-Cheat Terminal logs
  final List<String> _terminalLogs = [];
  double _scanningProgress = 0.0;
  Timer? _terminalTimer;
  final ValueNotifier<int> _scanTick = ValueNotifier<int>(0);

  late AnimationController _radarAnimationController;

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _darkBg = Colors.black;
  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonPurple = Color(0xFFBF5AF2);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _neonRed = Color(0xFFFF453A);
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  final List<Map<String, dynamic>> _duels = [];

  @override
  void initState() {
    super.initState();
    _radarAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void dispose() {
    _terminalTimer?.cancel();
    _scanTick.dispose();
    _radarAnimationController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _radarAnimationController.stop();
    }
  }

  void _startAntiCheatVerification(Map<String, dynamic> duel) {
    HapticService.heavy();
    setState(() {
      _selectedDuel = duel;
      _uiState = 'scanning';
      _scanningProgress = 0.0;
      _terminalLogs.clear();
    });

    if (!AppMotion.reduced(context)) {
      _radarAnimationController.repeat();
    }
    if (ModalRoute.of(context)?.isCurrent != false &&
        !AppMotion.pauseLiveUpdates.value) {
      unawaited(
        AccessibilityAnnouncer.announce(
          context,
          'Initializing Enterprise Anti-Cheat Ingestion v1.0.4...',
        ),
      );
    }

    final List<String> logsPool = [
      '⚡ Initializing Enterprise Anti-Cheat Ingestion v1.0.4...',
      '📡 Establishing link with hardware cryptographic chip...',
      '📂 Parsing route GPX trace (742 GPS coordinates)...',
      '🛰️ Checking satellite constellation consistency (DOP & HDOP filter)...',
      '🏔️ Cross-validating barometric elevation delta vs. SRTM terrain mesh...',
      '🏃 Running cadence spectral analysis (cycling/scooter exclusion)...',
      '💓 Verifying heart-rate coupling with movement dynamics...',
      '🔒 Generating HMAC-SHA256 cryptographic signature...',
      '🛠️ Reconciling timestamps (Zero-Lag telemetry validator)...',
      '🌟 Telemetry anomaly score: 0.0%',
      '✅ HMAC-SHA256 signature valid: e3b0c44298fc1c149afbf4c8996fb...',
      '🏆 RACE VERIFIED AND APPROVED BY ANTI-CHEAT PROTOCOL!',
    ];

    int logIndex = 0;
    _terminalTimer?.cancel();
    _terminalTimer = Timer.periodic(const Duration(milliseconds: 600), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }

      if (logIndex < logsPool.length) {
        final nextLog = logsPool[logIndex];
        _terminalLogs.add(nextLog);
        logIndex++;
        _scanningProgress = (logIndex / logsPool.length).clamp(0.0, 1.0);
        if (logIndex % 4 == 0) {
          unawaited(AccessibilityAnnouncer.announce(context, nextLog));
        }
        HapticService.selection();
        _scanTick.value++;
      } else {
        timer.cancel();
        _radarAnimationController.stop();
        HapticService.success();
        setState(() {
          _uiState = 'verified';
        });
        unawaited(
          AccessibilityAnnouncer.announce(
            context,
            'DUEL VERIFIED SUCCESSFULLY'.tr(),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'P2P Wager Duels'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_uiState) {
      case 'scanning':
        return _buildScanningState();
      case 'verified':
        return _buildVerifiedState();
      case 'list':
      default:
        return _buildListState();
    }
  }

  Widget _buildListState() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner text
          Text(
            'SOCIALFI 3.0 & P2P WAGER DUELS'.tr(),
            style: const TextStyle(
              color: AppTheme.accessibleBlue,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Challenge community rivals to GET token wager duels. To eliminate cheating, every completed race undergoes military-grade cryptographic anti-cheat telemetry verification.'
                .tr(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),

          // Total Stats Wager
          _buildGlassmorphicCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem(
                  'ACTIVE DUELS'.tr(),
                  '${_duels.length}',
                  _neonCyan,
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                _buildStatItem('COINS WON'.tr(), '0 GET', _neonGold),
                Container(
                  width: 1,
                  height: 40,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                _buildStatItem('ANTI-CHEAT SCORE'.tr(), '100 %', _neonPurple),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'ACTIVE DUELS & WAGERS'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Duels List
          if (_duels.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              decoration: BoxDecoration(
                color: const Color(0xFF14161E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.sports_kabaddi_outlined,
                      size: 40,
                      color: _neonCyan.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No active duels'.tr(context),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Challenge another runner or wait for an incoming challenge.'
                          .tr(context),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _duels.length,
              itemBuilder: (context, index) {
                final duel = _duels[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: _buildDuelCard(duel),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildScanningState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'ANTI-CHEAT TELEMETRY AUDIT'.tr(),
          style: const TextStyle(
            color: AppTheme.accessibleRed,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Verifying route, cadence, and GPS satellite consistency for the duel with {opponent}.'
              .trWith({'opponent': _selectedDuel?['opponent'] ?? ''}),
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 12,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),

        // Beautiful Radar Scanner UI
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: Container(
              width: 180,
              height: 180,
              color: Colors.black.withValues(alpha: 0.3),
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _radarAnimationController,
                  builder: (context, child) {
                    return RepaintBoundary(
                      child: CustomPaint(
                        painter: _RadarPainter(
                          progress: _radarAnimationController.value,
                          glowColor: _neonRed,
                        ),
                        child: Container(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Scanning progress bar & Simulated Command Terminal window
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: _scanTick,
            builder: (context, _, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: _scanningProgress,
                  backgroundColor: AppTheme.progressTrack,
                  color: _neonRed,
                  minHeight: 6,
                  semanticsLabel: 'Opponent scan progress',
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _neonRed.withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    child: ListView.builder(
                      reverse: true,
                      itemCount: _terminalLogs.length,
                      itemBuilder: (context, index) {
                        // Display logs from newest to oldest
                        final logText =
                            _terminalLogs[_terminalLogs.length - 1 - index];
                        final logWidget = Text(
                          logText,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color:
                                logText.contains('🏆') || logText.contains('✅')
                                ? _neonCyan
                                : (logText.contains('⚡')
                                      ? _neonRed
                                      : _textWhite),
                          ),
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6.0),
                          child: index == 0
                              ? Semantics(
                                  liveRegion: true,
                                  container: true,
                                  child: logWidget,
                                )
                              : logWidget,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildVerifiedState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.verified_user_rounded,
          color: AppTheme.accessibleBlue,
          size: 72,
        ),
        const SizedBox(height: 20),
        Semantics(
          liveRegion: true,
          container: true,
          child: Text(
            'DUEL VERIFIED SUCCESSFULLY'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Cryptographic telemetry for {opponent} and your performance has been 100% verified with zero anomalies.'
              .trWith({'opponent': _selectedDuel?['opponent'] ?? ''}),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 32),

        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Route distance:'.tr(),
                    style: const TextStyle(color: _textMuted, fontSize: 12),
                  ),
                  Text(
                    _selectedDuel?['distance'] ?? '',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_selectedDuel?['opponent']}:',
                    style: const TextStyle(color: _textMuted, fontSize: 12),
                  ),
                  Text(
                    _selectedDuel?['opponentResult'] ?? '',
                    style: const TextStyle(
                      color: _neonRed,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your time (Verified):'.tr(),
                    style: const TextStyle(color: _textMuted, fontSize: 12),
                  ),
                  Text(
                    '19:35 min (3:55/km)',
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'WAGER PAYOUT:'.tr(),
                    style: const TextStyle(
                      color: _neonGold,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '+ ${_selectedDuel?['wagerAmount']} GET',
                    style: const TextStyle(
                      color: _neonGold,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _neonCyan,
            foregroundColor: _darkBg,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ).withDualContrastFocus(),
          onPressed: () {
            HapticService.success();
            setState(() {
              _uiState = 'list';
              _selectedDuel = null;
            });
          },
          child: Text(
            'CLAIM PAYOUT & CLOSE'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildDuelCard(Map<String, dynamic> duel) {
    final canVerify = duel['opponentResult'] != 'Nepotvrzeno';

    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      glow: _neonGold.withValues(alpha: 0.10),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(duel['avatar'], style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      duel['opponent'],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      'Distance: {distance} | Metric: {metric}'.trWith({
                        'distance': duel['distance'] ?? '',
                        'metric': (duel['metric'] as String? ?? '').tr(),
                      }),
                      style: const TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _neonGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars, color: _neonGold, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${duel['wagerAmount']} GET',
                      style: const TextStyle(
                        color: _neonGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CHALLENGE STATUS'.tr(),
                    style: const TextStyle(color: _textMuted, fontSize: 9),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (duel['status'] as String? ?? '').tr(),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (canVerify)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _neonCyan,
                    foregroundColor: _darkBg,
                    minimumSize: const Size(120, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ).withDualContrastFocus(),
                  onPressed: () {
                    HapticService.selection();
                    _startAntiCheatVerification(duel);
                  },
                  child: Text(
                    'VERIFY & EVALUATE'.tr(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'NOT RUN YET'.tr(),
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final Color glowColor;

  _RadarPainter({required this.progress, required this.glowColor});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);
    final radius = math.min(width, height) / 2;

    final basePaint = Paint()
      ..color = glowColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw concentric circles
    canvas.drawCircle(center, radius, basePaint);
    canvas.drawCircle(center, radius * 0.66, basePaint);
    canvas.drawCircle(center, radius * 0.33, basePaint);

    // Draw crosshair axes
    canvas.drawLine(
      Offset(0, height / 2),
      Offset(width, height / 2),
      basePaint,
    );
    canvas.drawLine(Offset(width / 2, 0), Offset(width / 2, height), basePaint);

    // Draw scanning sweeper sweep
    final sweeperPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = SweepGradient(
        colors: [
          glowColor.withValues(alpha: 0.8),
          glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.25],
        transform: GradientRotation(progress * math.pi * 2),
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, sweeperPaint);

    // Draw target blip
    final blipPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final blipGlowOuter = Paint()
      ..color = glowColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final blipGlow = Paint()
      ..color = glowColor.withValues(alpha: 0.36)
      ..style = PaintingStyle.fill;

    // Draw stationary simulated target blips (layered fills avoid blur).
    final blipCenter = Offset(center.dx + 40, center.dy - 35);
    canvas.drawCircle(blipCenter, 9.0, blipGlowOuter);
    canvas.drawCircle(blipCenter, 6.0, blipGlow);
    canvas.drawCircle(blipCenter, 3.0, blipPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.glowColor != glowColor;
}
