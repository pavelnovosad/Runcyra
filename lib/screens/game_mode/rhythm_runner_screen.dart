import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../widgets/common/light_surface_accents.dart';
import 'package:flutter/semantics.dart';
import '../../models/game_mode_athlete.dart';
import '../../services/game_mode_service.dart';
import '../../services/haptic_service.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/effects/celebration_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/effects/particle_explosion_painter.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

class AudioAdventureStory {
  final String id;
  final String title;
  final String description;
  final int durationMinutes;
  final int targetBpm;
  final String difficulty;

  const AudioAdventureStory({
    required this.id,
    required this.title,
    required this.description,
    required this.durationMinutes,
    required this.targetBpm,
    required this.difficulty,
  });
}

class RhythmBeat {
  final double yPosition; // 0.0 to 1.0 (top to bottom)
  final int lane; // 0 (Left), 1 (Hold-Release Obstacle), 2 (Right)
  final bool isObstacle; // True if hold-release obstacle
  bool isHit = false;
  bool isMissed = false;

  RhythmBeat({
    required this.yPosition,
    required this.lane,
    this.isObstacle = false,
  });
}

class RhythmRunnerScreen extends StatefulWidget {
  const RhythmRunnerScreen({
    super.key,
    required this.athlete,
    this.onAthleteUpdated,
  });

  final GameModeAthlete athlete;
  final ValueChanged<GameModeAthlete>? onAthleteUpdated;

  @override
  State<RhythmRunnerScreen> createState() => _RhythmRunnerScreenState();
}

class _RhythmRunnerScreenState extends State<RhythmRunnerScreen>
    with TickerProviderStateMixin {
  static const List<AudioAdventureStory> _stories = [
    AudioAdventureStory(
      id: 'escape',
      title: 'Escape from Abel Settlement',
      description:
          'Sci-fi interval sprint. Escape from a pack of cybernetic wolves in a radioactive wasteland.',
      durationMinutes: 20,
      targetBpm: 180,
      difficulty: 'Hard',
    ),
    AudioAdventureStory(
      id: 'mars',
      title: 'Marsonaut 2026',
      description:
          'Rhythm run on Mars. Maintain a steady cadence to optimize exoskeleton oxygen reserves.',
      durationMinutes: 15,
      targetBpm: 172,
      difficulty: 'Medium',
    ),
    AudioAdventureStory(
      id: 'shadow',
      title: 'Lactate Shadow',
      description:
          'Endurance pursuit race. Run at the fatigue threshold and shake off the ghost of your own personal record.',
      durationMinutes: 30,
      targetBpm: 165,
      difficulty: 'Easy',
    ),
  ];

  late AudioAdventureStory _selectedStory = _stories[0];
  bool _isPlaying = false;

  // Metronome & Audio timers
  int _secondsRemaining = 0;
  Timer? _audioTimer;
  Timer? _metronomePulseTimer;
  bool _isMetronomePulse = false;

  // Exergame Loop
  late AnimationController _gameController;
  final List<RhythmBeat> _beats = <RhythmBeat>[];
  final math.Random _random = math.Random();

  // Game scores
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  String _lastJudgment = '';
  Color _judgmentColor = Colors.transparent;
  String _lastAnnouncedJudgment = '';
  DateTime? _lastJudgmentAnnouncedAt;
  String? _lastChaseThresholdKey;
  static const Duration _judgmentAnnounceCooldown = Duration(milliseconds: 600);

  void _announceStatus(String message, {bool assertive = false}) {
    final trimmed = message.trim();
    if (!mounted || trimmed.isEmpty) return;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        trimmed,
        assertiveness: assertive
            ? Assertiveness.assertive
            : Assertiveness.polite,
      ),
    );
  }

  void _announceChaseThreshold(double distance) {
    final String key;
    final String message;
    var assertive = false;
    if (distance < 30.0) {
      key = 'danger';
      message = 'Danger! Cyber-wolves closing in below 30 meters.'.tr();
      assertive = true;
    } else if (distance >= 120.0) {
      key = 'near_escape';
      message = 'Nearing escape! Almost clear.'.tr();
    } else if (_lastChaseThresholdKey == 'danger') {
      key = 'recover';
      message = 'Distance recovered above 30 meters.'.tr();
    } else {
      return;
    }
    if (key == _lastChaseThresholdKey) return;
    _lastChaseThresholdKey = key;
    _announceStatus(message, assertive: assertive);
  }

  // Chase status
  bool _isChaseActive = false;
  double _chaseDistance = 100.0; // meters from chaser
  double _chaseSpeed = 4.5;
  double _playerSpeed = 5.0;
  final ValueNotifier<({double distance, double speed})> _chaseHudNotifier =
      ValueNotifier<({double distance, double speed})>((
        distance: 100.0,
        speed: 5.0,
      ));
  final ValueNotifier<int> _secondsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _metronomePulseNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<int> _beatsRevisionNotifier = ValueNotifier<int>(0);
  Timer? _chaseProgressTimer;

  // Active explosion type for loops/high-combos
  CelebrationType? _activeCelebration;
  bool _rewardApplied = false;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = _selectedStory.durationMinutes * 60;
    _secondsNotifier.value = _secondsRemaining;

    _gameController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2000),
        )..addListener(() {
          _updateBeats();
        });
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (!_isPlaying || _isPaused || AppMotion.shouldPauseContinuous(context)) {
      _gameController.stop();
    } else if (!_gameController.isAnimating) {
      _gameController.repeat();
    }
  }

  void _togglePause() {
    if (!_isPlaying) return;
    HapticService.selection();
    setState(() {
      _isPaused = !_isPaused;
    });
    _syncContinuousMotion();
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
    _audioTimer?.cancel();
    _metronomePulseTimer?.cancel();
    _chaseProgressTimer?.cancel();
    _chaseHudNotifier.dispose();
    _secondsNotifier.dispose();
    _metronomePulseNotifier.dispose();
    _beatsRevisionNotifier.dispose();
    _gameController.dispose();
    super.dispose();
  }

  void _startAdventure() {
    _audioTimer?.cancel();
    _metronomePulseTimer?.cancel();
    setState(() {
      _isPlaying = true;
      _isPaused = false;
    });
    _syncContinuousMotion();

    _audioTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          _isPaused ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      if (_secondsRemaining > 0) {
        _secondsRemaining--;
        _secondsNotifier.value = _secondsRemaining;

        // Randomly trigger interval chase (1% chance every 10 seconds)
        if (_secondsRemaining % 20 == 0 &&
            !_isChaseActive &&
            _random.nextDouble() < 0.25) {
          _triggerIntervalChase();
        }
      } else {
        _stopAdventure(completed: true);
      }
    });

    // Metronome pulse timer based on BPM (BPM -> ms intervals: 60000 / BPM)
    final intervalMs = (60000 / _selectedStory.targetBpm).round();
    _metronomePulseTimer = Timer.periodic(Duration(milliseconds: intervalMs), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          _isPaused ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      _isMetronomePulse = !_isMetronomePulse;
      _metronomePulseNotifier.value = _isMetronomePulse;
      if (_isMetronomePulse) {
        HapticService.light();
      }
    });
  }

  void _stopAdventure({bool completed = false}) {
    _audioTimer?.cancel();
    _metronomePulseTimer?.cancel();
    _chaseProgressTimer?.cancel();

    setState(() {
      _isPlaying = false;
      _isChaseActive = false;
    });

    if (!_rewardApplied && (completed || _score > 0)) {
      _rewardApplied = true;
      final updated = widget.athlete.applyRhythmDrillSession(
        score: _score,
        maxCombo: _maxCombo,
        completed: completed,
      );
      widget.onAthleteUpdated?.call(updated);
      unawaited(GameModeService().saveAthlete(updated));
    }

    if (completed) {
      HapticService.heavy();
      setState(() {
        _activeCelebration = CelebrationType.challengeClaim;
      });

      // Award XP or Morale increase
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.shellText,
          content: Text(
            'Adventure completed! You earned +250 XP and +15 Morale!'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }
  }

  // Trigger interval chase! (predator close sprint)
  void _triggerIntervalChase() async {
    setState(() {
      _isChaseActive = true;
      _chaseDistance = 80.0 + _random.nextDouble() * 40.0;
      _playerSpeed = 4.8;
      _chaseSpeed = 5.2;
      _chaseHudNotifier.value = (distance: _chaseDistance, speed: _playerSpeed);
    });

    await HapticService.heavy();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await HapticService.heavy();

    // Game announcement toast
    if (mounted) {
      _lastChaseThresholdKey = 'start';
      _announceStatus(
        'CRISIS! CYBER-WOLVES ARE CLOSING IN! Keep cadence above {targetBpm} and sprint!'
            .trWith({'targetBpm': (_selectedStory.targetBpm + 10).toString()}),
        assertive: true,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message:
              'CRISIS! CYBER-WOLVES ARE CLOSING IN! Keep cadence above {targetBpm} and sprint!'
                  .trWith({
                    'targetBpm': (_selectedStory.targetBpm + 10).toString(),
                  }),
          icon: Icons.warning_amber_rounded,
          backgroundColor: const Color(0xFFEF4444),
          duration: const Duration(seconds: 4),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
    }

    _chaseProgressTimer?.cancel();
    _chaseProgressTimer = Timer.periodic(const Duration(milliseconds: 200), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          _isPaused ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }

      // Player speed is determined by accuracy & combo
      final speedMultiplier = 1.0 + (_combo * 0.01).clamp(0.0, 0.5);
      final baseSpeed = 4.5 + (_secondsRemaining % 2 == 0 ? 0.3 : 0.0);
      _playerSpeed = baseSpeed * speedMultiplier;

      // Chaser speed slowly increments
      _chaseSpeed += 0.015;

      // Update distance
      _chaseDistance += (_playerSpeed - _chaseSpeed) * 0.2;

      if (_chaseDistance <= 0.0) {
        // Player caught! Ends chase with penalty
        _chaseDistance = 0.0;
        _chaseProgressTimer?.cancel();
        _chaseHudNotifier.value = (
          distance: _chaseDistance,
          speed: _playerSpeed,
        );
        setState(() {
          _isChaseActive = false;
          _combo = 0;
        });
        HapticService.heavy();
        _lastChaseThresholdKey = 'captured';
        _announceStatus(
          'You were captured! Combo multiplier lost.'.tr(),
          assertive: true,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF7F1D1D),
            content: Text('You were captured! Combo multiplier lost.'.tr()),
          ),
        );
      } else if (_chaseDistance >= 150.0) {
        // Escape successful!
        _chaseProgressTimer?.cancel();
        _chaseHudNotifier.value = (
          distance: _chaseDistance,
          speed: _playerSpeed,
        );
        setState(() {
          _isChaseActive = false;
          _score += 1500;
          _activeCelebration = CelebrationType.personalRecord;
        });
        _lastChaseThresholdKey = 'escaped';
        _announceStatus(
          'Escape successful! Bonus +1500 points!'.tr(),
          assertive: true,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF065F46),
            content: Text('Escape successful! Bonus +1500 points!'.tr()),
          ),
        );
      } else {
        _chaseHudNotifier.value = (
          distance: _chaseDistance,
          speed: _playerSpeed,
        );
        _announceChaseThreshold(_chaseDistance);
      }
    });
  }

  void _tapSprintBurst() {
    if (!_isChaseActive) return;
    _chaseDistance += 4.5; // manually escape a little on tap
    _chaseHudNotifier.value = (distance: _chaseDistance, speed: _playerSpeed);
    HapticService.medium();
  }

  void _updateBeats() {
    if (!_isPlaying ||
        _isPaused ||
        AppMotion.pauseLiveUpdates.value ||
        !mounted) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;

    const double speedFactor = 0.016; // Speed beats scroll down
    final double delta = _isChaseActive ? speedFactor * 1.45 : speedFactor;

    for (var i = 0; i < _beats.length; i++) {
      final beat = _beats[i];
      if (!beat.isHit) {
        beat.isMissed = beat.yPosition >= 0.95;
      }
    }

    // Remove offscreen missed beats
    _beats.removeWhere((beat) => beat.yPosition > 1.05);

    // Generate new beats deterministically
    if (_beats.isEmpty ||
        (_beats.last.yPosition > 0.35 && _random.nextDouble() < 0.12)) {
      final lane = _random.nextInt(3);
      final isObstacle = _random.nextDouble() < 0.15; // hold-release jumps
      _beats.add(
        RhythmBeat(yPosition: 0.0, lane: lane, isObstacle: isObstacle),
      );
    }

    // Update yPosition in O(N) without indexOf scans
    for (var i = 0; i < _beats.length; i++) {
      final beat = _beats[i];
      _beats[i] =
          RhythmBeat(
              yPosition: beat.yPosition + delta,
              lane: beat.lane,
              isObstacle: beat.isObstacle,
            )
            ..isHit = beat.isHit
            ..isMissed = beat.isMissed;
    }
    _beatsRevisionNotifier.value++;
  }

  void _triggerHit(int lane) {
    if (!_isPlaying) return;

    // Search for closest unhit beat in this lane around the timing window (0.75 to 0.92)
    RhythmBeat? targetBeat;
    double minDistance = 999.0;

    for (final beat in _beats) {
      if (beat.lane == lane && !beat.isHit && !beat.isMissed) {
        final dist = (beat.yPosition - 0.84).abs();
        if (dist < minDistance) {
          minDistance = dist;
          targetBeat = beat;
        }
      }
    }

    if (targetBeat == null || minDistance > 0.16) {
      // Miss trigger
      _handleJudgment('MISS!'.tr(), const Color(0xFFEF4444));
      _combo = 0;
      HapticService.light();
      return;
    }

    // Success hit! Determine judgment based on closeness
    setState(() {
      targetBeat!.isHit = true;
    });

    if (minDistance <= 0.04) {
      _score += 150 * (_combo ~/ 10 + 1);
      _combo++;
      _handleJudgment('PERFECT!'.tr(), const Color(0xFF10B981));
      HapticService.heavy();
    } else if (minDistance <= 0.09) {
      _score += 100 * (_combo ~/ 10 + 1);
      _combo++;
      _handleJudgment('GREAT!'.tr(), const Color(0xFF38BDF8));
      HapticService.medium();
    } else {
      _score += 50 * (_combo ~/ 10 + 1);
      _combo++;
      _handleJudgment('GOOD!'.tr(), const Color(0xFFFBBF24));
      HapticService.light();
    }

    if (_combo > _maxCombo) {
      _maxCombo = _combo;
    }

    // Explode sparks on 50/100 combos
    if (_combo > 0 && _combo % 50 == 0) {
      setState(() {
        _activeCelebration = CelebrationType.streakMilestone;
      });
      _announceStatus('$_combo combo milestone!');
    }
  }

  void _handleJudgment(String label, Color color) {
    setState(() {
      _lastJudgment = label;
      _judgmentColor = color;
    });
    final now = DateTime.now();
    if (label == _lastAnnouncedJudgment &&
        _lastJudgmentAnnouncedAt != null &&
        now.difference(_lastJudgmentAnnouncedAt!) < _judgmentAnnounceCooldown) {
      return;
    }
    _lastAnnouncedJudgment = label;
    _lastJudgmentAnnouncedAt = now;
    _announceStatus(label);
  }

  String _formatDuration(int seconds) =>
      RunCyraFormatters.formatDuration(Duration(seconds: seconds));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                _buildHeaderHud(),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: _buildStoryAudioDashboard()),
                      Expanded(flex: 4, child: _buildRhythmExergameTrack()),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_activeCelebration != null)
            Positioned.fill(
              child: ParticleExplosionOverlay(
                type: _activeCelebration!,
                onFinished: () => setState(() => _activeCelebration = null),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderHud() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Back'.tr(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppTheme.shellText,
              ),
              onPressed: () {
                _stopAdventure();
                Navigator.of(context).pop();
              },
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFB45309),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Score: {score}'.trWith({'score': _score.toString()}),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 14),
                  const VerticalDivider(color: AppTheme.hairline, width: 1),
                  const SizedBox(width: 14),
                  Text(
                    'Combo: x{count}'.trWith({'count': _combo}),
                    style: TextStyle(
                      color: AppTheme.resolveLightStatusTone(
                        const Color(0xFF0284C7),
                        surface: AppTheme.shellSurface,
                      ),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            _buildHudStoryTimer(),
          ],
        ),
      ),
    );
  }

  Widget _buildHudStoryTimer() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _isChaseActive
            ? const Color(0xFFEF4444).withValues(alpha: 0.14)
            : AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isChaseActive
              ? const Color(0xFFEF4444)
              : AppTheme.shellBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(
            _isChaseActive ? Icons.warning_amber_rounded : Icons.timer_rounded,
            color: _isChaseActive
                ? const Color(0xFFDC2626)
                : AppTheme.shellMuted,
            size: 16,
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<int>(
            valueListenable: _secondsNotifier,
            builder: (context, secs, _) => Text(
              _formatDuration(secs),
              style: TextStyle(
                color: _isChaseActive
                    ? const Color(0xFFDC2626)
                    : AppTheme.shellText,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoryAudioDashboard() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LightSurfaceAccentPill(
            label: 'EXERGAMING & AUDIO ADVENTURE'.tr(),
            accent: const Color(0xFFFFB703),
            surface: AppTheme.shellBackground,
            tintAlpha: 0.14,
            borderRadius: 10,
            showBorder: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            textStyle: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'Select Story'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: ListView.builder(
                itemCount: _stories.length,
                itemBuilder: (context, idx) {
                  final story = _stories[idx];
                  final isSelected = _selectedStory.id == story.id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CyraFocusableTap(
                      checked: isSelected,
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      exposeDisabledSemantics: true,
                      useMaterialInk: true,
                      expand: true,
                      onTap: _isPlaying
                          ? null
                          : () {
                              HapticService.selection();
                              setState(() {
                                _selectedStory = story;
                                _secondsRemaining = story.durationMinutes * 60;
                                _secondsNotifier.value = _secondsRemaining;
                              });
                            },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.shellSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF007AFF)
                                : AppTheme.shellBorder,
                            width: isSelected ? 1.5 : 0.9,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Semantics(
                                  header: true,
                                  headingLevel: 2,
                                  child: Text(
                                    story.title.tr(),
                                    style: const TextStyle(
                                      color: AppTheme.shellText,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    story.difficulty.tr(),
                                    style: TextStyle(
                                      color: AppTheme.resolveLightStatusTone(
                                        story.difficulty == 'Hard'
                                            ? const Color(0xFFEF4444)
                                            : (story.difficulty == 'Medium'
                                                  ? const Color(0xFFF59E0B)
                                                  : const Color(0xFF10B981)),
                                        surface: AppTheme.shellBackground,
                                      ),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              story.description.tr(),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.directions_run_rounded,
                                  size: 13,
                                  color: AppTheme.shellMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${story.targetBpm} BPM',
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Icon(
                                  Icons.timer_rounded,
                                  size: 13,
                                  color: AppTheme.shellMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '{duration} min'.trWith({
                                    'duration': story.durationMinutes
                                        .toString(),
                                  }),
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildPlayControlDeck(),
        ],
      ),
    );
  }

  Widget _buildPlayControlDeck() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  color: Color(0xFF007AFF),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isPlaying
                          ? 'Story broadcast active'.tr()
                          : 'Player ready'.tr(),
                      style: TextStyle(
                        color: _isPlaying
                            ? AppTheme.resolveLightStatusTone(
                                const Color(0xFF007AFF),
                                surface: AppTheme.shellSurface,
                              )
                            : AppTheme.shellMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selectedStory.title.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isPlaying)
                Container(
                  width: 14,
                  height: 14,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF10B981),
                  ),
                ),
            ],
          ),
          if (_isChaseActive) ...[
            const SizedBox(height: 14),
            const Divider(color: AppTheme.hairline),
            const SizedBox(height: 10),
            _buildChaseSurvivalProgress(),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (_isPlaying) ...[
                Expanded(
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    onTap: _togglePause,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF334155), Color(0xFF475569)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isPaused
                                ? 'RESUME'.tr(context)
                                : 'PAUSE'.tr(context),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  expand: true,
                  onTap: _isPlaying ? () => _stopAdventure() : _startAdventure,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: _isPlaying
                          ? const LinearGradient(
                              colors: [Color(0xFF7F1D1D), Color(0xFFDC2626)],
                            )
                          : const LinearGradient(
                              colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                            ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _isPlaying
                              ? const Color(0xFFDC2626).withValues(alpha: 0.3)
                              : const Color(0xFF0284C7).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isPlaying
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isPlaying ? 'STOP RUN'.tr() : 'START ADVENTURE'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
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

  Widget _buildChaseSurvivalProgress() {
    return ValueListenableBuilder<({double distance, double speed})>(
      valueListenable: _chaseHudNotifier,
      builder: (context, chase, _) {
        final distancePct = (chase.distance / 150.0).clamp(0.0, 1.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              container: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CYBER-WOLVES IN RANGE!'.tr(),
                    style: TextStyle(
                      color: AppTheme.resolveLightStatusTone(
                        const Color(0xFFEF4444),
                        surface: AppTheme.shellSurface,
                      ),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    '{distance}m from you'.trWith({
                      'distance': chase.distance.toStringAsFixed(1),
                    }),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: distancePct,
                minHeight: 6,
                backgroundColor: SovereignColors.progressTrack,
                valueColor: AlwaysStoppedAnimation<Color>(
                  chase.distance < 30.0
                      ? const Color(0xFFEF4444)
                      : const Color(0xFFFBBF24),
                ),
                semanticsLabel:
                    'Chase distance: ${chase.distance.toStringAsFixed(1)} m',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your speed: {speed} m/s'.trWith({
                    'speed': chase.speed.toStringAsFixed(1),
                  }),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                CyraFocusableTap(
                  useMaterialInk: true,
                  onTap: _tapSprintBurst,
                  borderRadius: BorderRadius.circular(10),
                  child: LightSurfaceAccentPill(
                    label: 'SPRINT! Quick Tap'.tr(),
                    accent: const Color(0xFFEF4444),
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.15,
                    showBorder: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildRhythmExergameTrack() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF090D1A).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          container: true,
          child: Stack(
            children: [
              // Vertical Track Lanes
              ExcludeFocus(
                excluding: !_isPlaying,
                child: ExcludeSemantics(
                  excluding: !_isPlaying,
                  child: IgnorePointer(
                    ignoring: !_isPlaying,
                    child: Row(
                      children: [
                        Expanded(child: _buildLaneTrack(0)),
                        const VerticalDivider(color: Colors.white10, width: 1),
                        Expanded(child: _buildLaneTrack(1)),
                        const VerticalDivider(color: Colors.white10, width: 1),
                        Expanded(child: _buildLaneTrack(2)),
                      ],
                    ),
                  ),
                ),
              ),
              // Timing Target Line at 84% height
              Positioned(
                left: 0,
                right: 0,
                top:
                    MediaQuery.of(context).size.height *
                    0.58, // approximate 0.84 position
                height: 2,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.6),
                        blurRadius: 8,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
              // Render scrolling Beats inside an isolated RepaintBoundary layer
              if (_isPlaying)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _beatsRevisionNotifier,
                      builder: (context, _, _) => Stack(
                        children: [
                          for (final beat in _beats) _buildBeatWidget(beat),
                        ],
                      ),
                    ),
                  ),
                ),
              // Judgment Label Overlay
              if (_lastJudgment.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 80,
                  child: Semantics(
                    liveRegion: true,
                    container: true,
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 160),
                        builder: (context, value, child) {
                          return Transform.scale(
                            scale: 0.7 + (value * 0.4),
                            child: Opacity(
                              opacity: (1.0 - value).clamp(0.0, 1.0),
                              child: Text(
                                _lastJudgment,
                                style: TextStyle(
                                  color: _judgmentColor,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  shadows: [
                                    BoxShadow(
                                      color: _judgmentColor.withValues(
                                        alpha: 0.6,
                                      ),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              // Play overlay if not started
              if (!_isPlaying)
                Positioned.fill(
                  child: BlockSemantics(
                    blocking: true,
                    child: Container(
                      color: Colors.black45,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(
                                  0xFF38BDF8,
                                ).withValues(alpha: 0.12),
                              ),
                              child: const Icon(
                                Icons.music_note_rounded,
                                size: 48,
                                color: Color(0xFF38BDF8),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'CADENCE EXERGAMING TRACK'.tr(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Start the adventure and tap to the rhythm of your strides!'
                                  .tr(),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.54),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLaneTrack(int lane) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Active visual metronome pulse
        if (_isPlaying && lane != 1)
          ValueListenableBuilder<bool>(
            valueListenable: _metronomePulseNotifier,
            builder: (context, pulse, _) {
              if (!pulse) return const SizedBox.shrink();
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF38BDF8).withValues(alpha: 0.05),
                      Colors.transparent,
                    ],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                ),
              );
            },
          ),
        // Interactive hit button below timing target
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Semantics(
              container: true,
              button: true,
              label: '${'Lane'.tr()} ${lane + 1}',
              child: InkWell(
                onTap: () => _triggerHit(lane),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.04),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      lane == 0
                          ? Icons.directions_walk_rounded
                          : (lane == 1
                                ? Icons.double_arrow_rounded
                                : Icons.directions_run_rounded),
                      color: Colors.white60,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBeatWidget(RhythmBeat beat) {
    final screenSize = MediaQuery.sizeOf(context);
    return Positioned(
      left: screenSize.width * 0.4 * (beat.lane / 3) + 12,
      top: screenSize.height * 0.62 * beat.yPosition,
      width: 48,
      height: 48,
      child: Opacity(
        opacity: beat.isHit ? 0.0 : (beat.isMissed ? 0.3 : 1.0),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: beat.isObstacle
                ? const Color(0xFFEF4444).withValues(alpha: 0.85)
                : const Color(0xFF38BDF8).withValues(alpha: 0.85),
            border: Border.all(color: Colors.white, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: beat.isObstacle
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF38BDF8),
                blurRadius: 10,
              ),
            ],
          ),
          child: Center(
            child: Icon(
              beat.isObstacle
                  ? Icons.warning_amber_rounded
                  : Icons.flash_on_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}
