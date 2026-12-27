import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';

/// Represents a stage inside a contrast therapy session
class ContrastStage {
  final String name; // Ice Plunge, Hot Sauna, Rest
  final int durationSeconds;
  final double targetTempCelsius;
  final bool isCold;

  const ContrastStage({
    required this.name,
    required this.durationSeconds,
    required this.targetTempCelsius,
    required this.isCold,
  });
}

/// Represents a pre-built deliberate contrast therapy protocol
class ContrastProtocol {
  final String title;
  final String subtitle;
  final String description;
  final List<ContrastStage> stages;
  final String physiologicalFocus;
  final String benefitSummary;

  const ContrastProtocol({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.stages,
    required this.physiologicalFocus,
    required this.benefitSummary,
  });
}

class CryoThermalRecoveryScreen extends StatefulWidget {
  const CryoThermalRecoveryScreen({super.key});

  @override
  State<CryoThermalRecoveryScreen> createState() =>
      _CryoThermalRecoveryScreenState();
}

class _CryoThermalRecoveryScreenState extends State<CryoThermalRecoveryScreen>
    with TickerProviderStateMixin {
  WebViewController? _webViewController;
  bool _isModelLoaded = false;

  bool get _supportsEmbeddedModels {
    if (kIsWeb) {
      return true;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  void _updateModelVisuals() {
    final controller = _webViewController;
    if (controller == null || !_isModelLoaded) return;

    final stage = _selectedProtocol.stages[_currentStageIndex];
    final js =
        """
      window.coreTemp = $_coreTemp;
      window.skinTemp = $_skinTemp;
      window.vasoconstriction = $_vasoconstriction;
      window.isColdActive = ${stage.isCold && _isSessionActive};
      window.isSessionActive = $_isSessionActive;
    """;
    controller.runJavaScript(js);
  }

  // Pre-defined Protocols in Czech
  static const List<ContrastProtocol> _protocols = [
    ContrastProtocol(
      title: 'Soberg Metabolic Shock',
      subtitle: 'Maximum fat burning and brown fat activation',
      description:
          'Based on the Soberg principle (Dr. Susanna Soberg). Alternates hot Finnish sauna with an ice bath and always finishes cold to maximize thermogenic energy demand.',
      physiologicalFocus: 'UCP1 activation, thermogenesis, insulin sensitivity',
      benefitSummary: 'Dopamine +250%, metabolic rate +15%, recovery',
      stages: [
        ContrastStage(
          name: 'Finnish Sauna',
          durationSeconds: 600,
          targetTempCelsius: 85.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Cold Plunge',
          durationSeconds: 120,
          targetTempCelsius: 6.0,
          isCold: true,
        ),
        ContrastStage(
          name: 'Rest',
          durationSeconds: 180,
          targetTempCelsius: 22.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Finnish Sauna',
          durationSeconds: 480,
          targetTempCelsius: 90.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Cold Plunge (Finish)',
          durationSeconds: 180,
          targetTempCelsius: 4.0,
          isCold: true,
        ),
      ],
    ),
    ContrastProtocol(
      title: 'Attia Cardiovascular Pumping',
      subtitle: 'Maximum vasodilation & vasoconstriction',
      description:
          'Inspired by Dr. Peter Attia for cardiovascular health and growth hormone support. Alternates deep sauna vasodilation with ice-bath vasoconstriction across repeated cycles.',
      physiologicalFocus: 'Vascular elasticity, HSP70 proteins, growth hormone',
      benefitSummary: 'Cardiovascular resilience, muscle protein synthesis',
      stages: [
        ContrastStage(
          name: 'Infrared/Finnish Sauna',
          durationSeconds: 900,
          targetTempCelsius: 82.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Ice Bath',
          durationSeconds: 180,
          targetTempCelsius: 8.0,
          isCold: true,
        ),
        ContrastStage(
          name: 'Active Recovery',
          durationSeconds: 300,
          targetTempCelsius: 20.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Infrared/Finnish Sauna',
          durationSeconds: 900,
          targetTempCelsius: 85.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Ice Bath',
          durationSeconds: 180,
          targetTempCelsius: 6.0,
          isCold: true,
        ),
        ContrastStage(
          name: 'Active Recovery',
          durationSeconds: 300,
          targetTempCelsius: 20.0,
          isCold: false,
        ),
      ],
    ),
    ContrastProtocol(
      title: 'Huberman Dopamine Booster',
      subtitle: 'Sustained dopamine and norepinephrine boost',
      description:
          'Based on Dr. Andrew Huberman protocols. Deliberate uninterrupted cold-water exposure under 10 °C for a sustained dopamine elevation without a sharp crash.',
      physiologicalFocus:
          'Noradrenalin, dopamin, aktivace sympatiku, CNS resilience',
      benefitSummary: 'Mental clarity, 4+ hours of focus, cortisol modulation',
      stages: [
        ContrastStage(
          name: 'Adaptive Prep',
          durationSeconds: 60,
          targetTempCelsius: 18.0,
          isCold: true,
        ),
        ContrastStage(
          name: 'Cold Plunge (Dopamine)',
          durationSeconds: 300,
          targetTempCelsius: 7.0,
          isCold: true,
        ),
        ContrastStage(
          name: 'Natural Rewarm (Wim Hof)',
          durationSeconds: 240,
          targetTempCelsius: 22.0,
          isCold: false,
        ),
      ],
    ),
    ContrastProtocol(
      title: 'Custom Contrast Protocol',
      subtitle: 'Fully customizable chrono-thermal cycle',
      description:
          'Manual contrast cycles tailored to an individual runner recovery plan.',
      physiologicalFocus: 'Adjustable metabolic stress',
      benefitSummary: 'Custom cold and heat cycle balance',
      stages: [
        ContrastStage(
          name: 'Infrasauna',
          durationSeconds: 300,
          targetTempCelsius: 65.0,
          isCold: false,
        ),
        ContrastStage(
          name: 'Cold shower',
          durationSeconds: 60,
          targetTempCelsius: 12.0,
          isCold: true,
        ),
      ],
    ),
  ];

  // Active States
  late ContrastProtocol _selectedProtocol;
  int _currentStageIndex = 0;
  bool _isSessionActive = false;
  bool _isPaused = true;
  Timer? _sessionTimer;

  // Real-time values
  int _secondsRemaining = 0;
  double _coreTemp = 37.0; // Core Temp (°C)
  double _skinTemp = 33.0; // Skin Temp (°C)
  double _vasoconstriction = 0.1; // 0.0 to 1.0
  double _brownFatKcal = 0.0;
  double _hsp70Level = 0.0; // Heat Shock Protein index (0 to 100)
  double _hrvRebound = 55.0; // ms

  // Breathing Coach States
  String _breathingPattern = 'Box'; // 'Box' (4-4-4-4) or 'Wim Hof'
  String _breathingPhase = 'Ready'; // Inhale, Hold, Exhale, Hold
  int _breathingSeconds = 4;
  final ValueNotifier<int> _sessionTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _breathingTick = ValueNotifier<int>(0);
  Timer? _breathingTimer;
  late AnimationController _breathingController;

  // Custom colors
  static const Color _neonIce = Color(0xFF5AC8FA);
  static const Color _neonFire = Color(0xFFFF5722);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _selectedProtocol = _protocols.first;

    // Visual breathing wave controller (must be initialized before _resetSessionState)
    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _resetSessionState();
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _breathingTimer?.cancel();
    _sessionTick.dispose();
    _breathingTick.dispose();
    _breathingController.dispose();
    super.dispose();
  }

  void _resetSessionState() {
    setState(() {
      _currentStageIndex = 0;
      _secondsRemaining =
          _selectedProtocol.stages[_currentStageIndex].durationSeconds;
      _coreTemp = 37.0;
      _skinTemp = 33.0;
      _vasoconstriction = 0.1;
      _brownFatKcal = 0.0;
      _hsp70Level = 0.0;
      _hrvRebound = 55.0;
      _isSessionActive = false;
      _isPaused = true;
    });
    _sessionTimer?.cancel();
    _stopBreathingCoach();
    _updateModelVisuals();
  }

  // Session timer controls
  void _startSession() {
    setState(() {
      _isSessionActive = true;
      _isPaused = false;
    });
    _updateModelVisuals();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (_isPaused) return;

      if (_secondsRemaining > 0) {
        _secondsRemaining--;
        _runPhysiologicalSimulation();
        _sessionTick.value++;
      } else {
        setState(() {
          // Progress to next stage
          if (_currentStageIndex < _selectedProtocol.stages.length - 1) {
            _currentStageIndex++;
            _secondsRemaining =
                _selectedProtocol.stages[_currentStageIndex].durationSeconds;
            HapticService.heavy();
            _showStageTransitionAlert();
          } else {
            // Protocol Finished!
            _isSessionActive = false;
            _isPaused = true;
            _sessionTimer?.cancel();
            _stopBreathingCoach();
            HapticService.heavy();
            _showFinishedDialog();
          }
        });
      }
    });

    _startBreathingCoach();
  }

  void _pauseSession() {
    setState(() {
      _isPaused = true;
    });
    HapticService.medium();
    _updateModelVisuals();
  }

  void _resumeSession() {
    setState(() {
      _isPaused = false;
    });
    HapticService.medium();
    _updateModelVisuals();
  }

  void _stopSession() {
    _resetSessionState();
    HapticService.heavy();
  }

  // Physiological engine simulations
  void _runPhysiologicalSimulation() {
    final stage = _selectedProtocol.stages[_currentStageIndex];

    if (stage.isCold) {
      // 1. Cold Plunge/Shower
      // Skin temp drops rapidly towards water temp
      _skinTemp = _skinTemp + (stage.targetTempCelsius - _skinTemp) * 0.035;
      // Core temp stays stable initially, might drop slightly (cold protection shunt)
      _coreTemp = _coreTemp - 0.0008;
      // Vasoconstriction spikes to maximum
      _vasoconstriction = _vasoconstriction + (1.0 - _vasoconstriction) * 0.05;

      // Calculate brown fat uncoupling calorie burn
      // Burn rates depend on cold severity: e.g. 5°C water burns ~12 kcal/min
      final double burnMultiplier = (20.0 - stage.targetTempCelsius).clamp(
        1.0,
        16.0,
      );
      _brownFatKcal += (burnMultiplier / 60.0);

      // HRV Rebound estimation after shock adaptation
      _hrvRebound = _hrvRebound + 0.05;
    } else {
      // 2. Hot Sauna or Rest
      if (stage.name.contains('Sauna')) {
        // Sauna: skin temperature rises rapidly
        _skinTemp = _skinTemp + (stage.targetTempCelsius - _skinTemp) * 0.02;
        // Core temp slowly rises as sweating fails to balance extreme heat
        _coreTemp = _coreTemp + 0.0018;
        // Vasodilation occurs (vasoconstriction drops to near 0)
        _vasoconstriction =
            _vasoconstriction + (0.01 - _vasoconstriction) * 0.08;

        // Calculate Heat Shock Proteins HSP70 accumulation
        // Accumulation starts once core temp exceeds 37.5°C
        if (_coreTemp > 37.5) {
          _hsp70Level = (_hsp70Level + (_coreTemp - 37.5) * 0.05).clamp(
            0.0,
            100.0,
          );
        }
      } else {
        // Rest: temperatures slowly normalize to baseline
        _skinTemp = _skinTemp + (33.0 - _skinTemp) * 0.01;
        _coreTemp = _coreTemp + (37.0 - _coreTemp) * 0.01;
        _vasoconstriction =
            _vasoconstriction + (0.1 - _vasoconstriction) * 0.02;
      }
    }
    _updateModelVisuals();
  }

  // Guided breathing coach engine
  void _startBreathingCoach() {
    _breathingTimer?.cancel();
    if (_breathingPattern == 'Box') {
      _runBoxBreathingCycle();
    } else {
      _runWimHofBreathingCycle();
    }
  }

  void _stopBreathingCoach() {
    _breathingTimer?.cancel();
    _breathingController.stop();
    setState(() {
      _breathingPhase = 'Inactive';
    });
  }

  void _runBoxBreathingCycle() {
    setState(() {
      _breathingPhase = 'Inhale';
      _breathingSeconds = 4;
    });
    _breathingController.duration = const Duration(seconds: 4);
    if (AppMotion.reduced(context)) {
      _breathingController.value = 1.0;
    } else {
      _breathingController.forward(from: 0.0);
    }

    _breathingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (_isPaused) return;

      if (_breathingSeconds > 1) {
        _breathingSeconds--;
      } else {
        // Switch phase
        switch (_breathingPhase) {
          case 'Inhale':
            _breathingPhase = 'Hold (Full lungs)';
            _breathingSeconds = 4;
            _breathingController.stop();
            HapticService.light();
            break;
          case 'Hold (Full lungs)':
            _breathingPhase = 'Exhale';
            _breathingSeconds = 4;
            if (AppMotion.reduced(context)) {
              _breathingController.value = 0.0;
            } else {
              _breathingController.reverse(from: 1.0);
            }
            HapticService.light();
            break;
          case 'Exhale':
            _breathingPhase = 'Hold (Empty lungs)';
            _breathingSeconds = 4;
            _breathingController.stop();
            HapticService.light();
            break;
          case 'Hold (Empty lungs)':
            _breathingPhase = 'Inhale';
            _breathingSeconds = 4;
            if (AppMotion.reduced(context)) {
              _breathingController.value = 1.0;
            } else {
              _breathingController.forward(from: 0.0);
            }
            HapticService.medium();
            break;
        }
      }
      _breathingTick.value++;
    });
  }

  void _runWimHofBreathingCycle() {
    setState(() {
      _breathingPhase = 'Deep inhale';
      _breathingSeconds = 3;
    });
    _breathingController.duration = const Duration(seconds: 3);
    if (AppMotion.reduced(context)) {
      _breathingController.value = 1.0;
    } else {
      _breathingController.forward(from: 0.0);
    }

    _breathingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (_isPaused) return;

      if (_breathingSeconds > 1) {
        _breathingSeconds--;
      } else {
        // Switch between fast inhale/exhale cycles
        if (_breathingPhase == 'Deep inhale') {
          _breathingPhase = 'Relaxed exhale';
          _breathingSeconds = 2;
          _breathingController.duration = const Duration(seconds: 2);
          if (AppMotion.reduced(context)) {
            _breathingController.value = 0.0;
          } else {
            _breathingController.reverse(from: 1.0);
          }
        } else {
          _breathingPhase = 'Deep inhale';
          _breathingSeconds = 3;
          _breathingController.duration = const Duration(seconds: 3);
          if (AppMotion.reduced(context)) {
            _breathingController.value = 1.0;
          } else {
            _breathingController.forward(from: 0.0);
          }
          HapticService.light();
        }
      }
      _breathingTick.value++;
    });
  }

  // Feedback alerts
  void _showStageTransitionAlert() {
    final stage = _selectedProtocol.stages[_currentStageIndex];
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: stage.isCold
            ? _neonIce.withValues(alpha: 0.9)
            : _neonFire.withValues(alpha: 0.9),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(
              stage.isCold
                  ? Icons.ac_unit_rounded
                  : Icons.local_fire_department_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'PHASE TRANSITION: {phase}'.trWith({
                      'phase': stage.name.tr().toUpperCase(),
                    }),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Target temperature: {temp} | Duration: {min} min'.trWith({
                      'temp': UnitPreferencesService.instance.formatTemperature(
                        stage.targetTempCelsius,
                      ),
                      'min': (stage.durationSeconds / 60).floor(),
                    }),
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFinishedDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.shellSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: AppTheme.shellBorder),
          ),
          title: Row(
            children: [
              const Icon(Icons.stars_rounded, color: _neonIce, size: 28),
              const SizedBox(width: 8),
              Text(
                'SESSION COMPLETE!'.tr(),
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You completed the contrast session: {title}. Your body received a strong hormonal and cellular recovery stimulus.'
                    .trWith({'title': _selectedProtocol.title.tr()}),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'ACHIEVED METRICS:'.tr(),
                style: TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 8),
              _buildDialogMetricRow(
                'Cold burn (BAT)'.tr(),
                '${_brownFatKcal.toStringAsFixed(1)} kcal',
                _neonIce,
              ),
              _buildDialogMetricRow(
                'HSP70 protein synthesis'.tr(),
                '${_hsp70Level.toStringAsFixed(1)} %',
                _neonFire,
              ),
              _buildDialogMetricRow(
                'Peak vasoconstriction'.tr(),
                '${(_vasoconstriction * 100).toStringAsFixed(0)} %',
                _neonIce,
              ),
              _buildDialogMetricRow(
                'Parasympathetic HRV rebound'.tr(),
                '+${(_hrvRebound - 55).toStringAsFixed(1)} ms',
                _neonIce,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _resetSessionState();
              },
              child: Text(
                'CLOSE & LOG TO JOURNAL'.tr(),
                style: TextStyle(color: _neonIce, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDialogMetricRow(String label, String val, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: _textMuted, fontSize: 11)),
          Text(
            val,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimer(int seconds) {
    final int min = seconds ~/ 60;
    final int sec = seconds % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final stage = _selectedProtocol.stages[_currentStageIndex];

    return AppSectionScaffold(
      variant: AppBackgroundVariant.recovery,
      hueShift: 0.57,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Custom app bar
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Back'.tr(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: AppTheme.shellText,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Semantics(
                    header: true,
                    headingLevel: 1,
                    child: Text(
                      'CHRONO-THERMAL CONTRAST'.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'More information'.tr(),
                    icon: const Icon(
                      Icons.info_outline,
                      color: AppTheme.shellText,
                      size: 22,
                    ),
                    onPressed: () {
                      // Open protocol selection/information sheet
                    },
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SimulatedLabBanner(),
                    const SizedBox(height: 12),
                    // 2. Selector card for pre-built protocols
                    _buildProtocolSelector(),
                    const SizedBox(height: 16),

                    // 3. Central Telemetry / Diagnostic display
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left side: dynamic 3D-like thermography painter
                        Expanded(flex: 5, child: _buildThermographyCard()),
                        const SizedBox(width: 12),
                        // Right side: Real-time thermodynamic numerical telemetry
                        Expanded(
                          flex: 6,
                          child: ValueListenableBuilder<int>(
                            valueListenable: _sessionTick,
                            builder: (context, _, _) => Column(
                              children: [
                                _buildMetricCard(
                                  'CORE TEMP'.tr(),
                                  UnitPreferencesService.instance
                                      .formatTemperature(
                                        _coreTemp,
                                        decimals: 2,
                                      ),
                                  'Organs and brain'.tr(),
                                  _coreTemp > 37.5 ? _neonFire : Colors.white,
                                ),
                                const SizedBox(height: 10),
                                _buildMetricCard(
                                  'SKIN TEMP'.tr(),
                                  UnitPreferencesService.instance
                                      .formatTemperature(
                                        _skinTemp,
                                        decimals: 1,
                                      ),
                                  'Peripheral skin layer'.tr(),
                                  _skinTemp < 18.0 ? _neonIce : Colors.white,
                                ),
                                const SizedBox(height: 10),
                                _buildMetricCard(
                                  'VAZOKONSTRIECE',
                                  '${(_vasoconstriction * 100).toStringAsFixed(0)} %',
                                  _vasoconstriction > 0.7
                                      ? 'Peripheral vasoconstriction'.tr()
                                      : 'Peripheral vasodilation'.tr(),
                                  _neonIce,
                                ),
                                const SizedBox(height: 10),
                                if (stage.isCold)
                                  _buildMetricCard(
                                    'BROWN FAT (BAT)'.tr(),
                                    '${_brownFatKcal.toStringAsFixed(1)} kcal',
                                    'UCP1 thermogenic output'.tr(),
                                    _neonIce,
                                  )
                                else
                                  _buildMetricCard(
                                    'HEAT SHOCK PROTEIN',
                                    '${_hsp70Level.toStringAsFixed(1)} %',
                                    'Cellular myofibril repair'.tr(),
                                    _neonFire,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 4. Main Timer Controls and active stage details
                    _buildTimerCard(),
                    const SizedBox(height: 16),

                    // 5. Breathing Coach Section
                    _buildBreathingCoachCard(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Protocol selection header dropdown
  Widget _buildProtocolSelector() {
    return CyraCard(
      radius: 24,
      glow: _neonIce.withValues(alpha: 0.1),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SELECTED CONTRAST PROTOCOL:'.tr(),
            style: TextStyle(
              color: _neonIce,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonHideUnderline(
            child: Semantics(
              label: 'Selected contrast protocol'.tr(),
              child: DropdownButton<ContrastProtocol>(
                dropdownColor: AppTheme.shellSurface,
                value: _selectedProtocol,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _neonIce,
                ),
                isExpanded: true,
                items: _protocols.map((protocol) {
                  return DropdownMenuItem<ContrastProtocol>(
                    value: protocol,
                    child: Text(
                      protocol.title.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedProtocol = val;
                      _resetSessionState();
                    });
                    HapticService.selection();
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedProtocol.description.tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const Divider(color: Colors.white10, height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TARGET PATHWAY / PHYSIOLOGY'.tr(),
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedProtocol.physiologicalFocus.tr(),
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'EXPECTED BENEFITS'.tr(),
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedProtocol.benefitSummary.tr(),
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Thermographic representation widget
  Widget _buildThermographyCard() {
    final stage = _selectedProtocol.stages[_currentStageIndex];
    return CyraCard(
      radius: 24,
      glow: (stage.isCold ? _neonIce : _neonFire).withValues(alpha: 0.12),
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        height: 240,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(child: _build3DThermographyViewer(stage: stage)),
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white10),
                ),
                child: Text(
                  'LIVE TERMOGRAFIE'.tr(),
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Single metric widget
  Widget _buildMetricCard(
    String title,
    String val,
    String subtitle,
    Color color,
  ) {
    return CyraCard(
      radius: 16,
      glow: color.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            val,
            style: TextStyle(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle.tr(),
            style: const TextStyle(color: _textMuted, fontSize: 8),
          ),
        ],
      ),
    );
  }

  // Active Timer Panel Card
  Widget _buildTimerCard() {
    final stage = _selectedProtocol.stages[_currentStageIndex];
    return CyraCard(
      radius: 24,
      glow: (stage.isCold ? _neonIce : _neonFire).withValues(alpha: 0.15),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ACTIVE PHASE ({index}/{total}):'.trWith({
                      'index': _currentStageIndex + 1,
                      'total': _selectedProtocol.stages.length,
                    }),
                    style: TextStyle(
                      color: stage.isCold ? _neonIce : _neonFire,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stage.name.tr().toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: stage.isCold
                      ? _neonIce.withValues(alpha: 0.1)
                      : _neonFire.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: stage.isCold
                        ? _neonIce.withValues(alpha: 0.25)
                        : _neonFire.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'TARGET: {temp}'.trWith({
                    'temp': UnitPreferencesService.instance.formatTemperature(
                      stage.targetTempCelsius,
                    ),
                  }),
                  style: TextStyle(
                    color: stage.isCold ? _neonIce : _neonFire,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Main Clock display
          ValueListenableBuilder<int>(
            valueListenable: _sessionTick,
            builder: (context, _, _) => Text(
              _formatTimer(_secondsRemaining),
              style: AppType.metricHero(
                color: Colors.white,
              ).copyWith(fontSize: 62),
            ),
          ),
          const SizedBox(height: 16),

          // Horizontal list of dots indicating stages progress
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_selectedProtocol.stages.length, (idx) {
              final isCurrent = idx == _currentStageIndex;
              final isPassed = idx < _currentStageIndex;
              final dotStage = _selectedProtocol.stages[idx];

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 5),
                width: isCurrent ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isCurrent
                      ? (dotStage.isCold ? _neonIce : _neonFire)
                      : (isPassed ? Colors.white30 : Colors.white12),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
          const SizedBox(height: 24),

          // Active buttons controls
          Row(
            children: [
              if (_isSessionActive) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _stopSession,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(
                        color: Colors.redAccent,
                        width: 1.5,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      'CANCEL'.tr(),
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isPaused ? _resumeSession : _pauseSession,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: stage.isCold ? _neonIce : _neonFire,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _isPaused ? 'RESUME'.tr() : 'PAUSE'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: ElevatedButton(
                    onPressed: _startSession,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _neonIce,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      'START CONTRAST PROGRAM'.tr(),
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // Guided breathing coach card widget
  Widget _buildBreathingCoachCard() {
    final stage = _selectedProtocol.stages[_currentStageIndex];

    return CyraCard(
      radius: 24,
      glow: (stage.isCold ? _neonIce : _neonFire).withValues(alpha: 0.12),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.air_rounded, color: _neonIce, size: 20),
                  const SizedBox(width: 8),
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'SOVEREIGN BREATH COACH'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              // Option switcher
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    _buildBreathingOptionChip('Box'),
                    _buildBreathingOptionChip('Wim Hof'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Guided breathing patterns to blunt initial cold shock, support the dive reflex, and steady your heart rate.'
                .tr(),
            style: TextStyle(color: _textMuted, fontSize: 11, height: 1.4),
          ),
          const Divider(color: Colors.white10, height: 24),

          // Central circular breathing wave visualizer
          if (_isSessionActive && !_isPaused) ...[
            Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _breathingController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _BreathingWavesPainter(
                          waveValue: _breathingController.value,
                          pulseColor: stage.isCold ? _neonIce : _neonFire,
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _breathingTick,
                          builder: (context, _, _) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _breathingPhase.tr().toUpperCase(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_breathingSeconds}s',
                                style: TextStyle(
                                  color: stage.isCold ? _neonIce : _neonFire,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  fontWeight: FontWeight.w900,
                                  fontSize: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ] else ...[
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24.0),
                child: Text(
                  'Breathing assistant starts automatically with the program'
                      .tr(),
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBreathingOptionChip(String type) {
    final isSelected = _breathingPattern == type;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        setState(() {
          _breathingPattern = type;
          if (_isSessionActive && !_isPaused) {
            _startBreathingCoach();
          }
        });
        HapticService.selection();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? _neonIce.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          type == 'Box' ? 'Box 4-4' : 'Wim Hof',
          style: TextStyle(
            color: isSelected ? _neonIce : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _build3DThermographyViewer({required ContrastStage stage}) {
    if (_isModelLoaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateModelVisuals();
      });
    }

    if (!_supportsEmbeddedModels) {
      // Fallback to custom painter on desktop or unsupported WebGL
      return RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: _sessionTick,
          builder: (context, _, _) => Semantics(
            image: true,
            label:
                'Thermography chart, core ${UnitPreferencesService.instance.formatTemperature(_coreTemp, decimals: 1)}, skin ${UnitPreferencesService.instance.formatTemperature(_skinTemp, decimals: 1)}',
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _ThermographyPainter(
                  coreTemp: _coreTemp,
                  skinTemp: _skinTemp,
                  vasoconstriction: _vasoconstriction,
                  isColdActive: stage.isCold && _isSessionActive,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: ModelViewer(
            key: const ValueKey('thermography_viewer'),
            src: 'assets/models/runner_anatomy.glb',
            alt: '3D Contrast Thermography Body',
            ar: false,
            autoRotate: false,
            cameraControls: true,
            backgroundColor: Colors.transparent,
            skyboxImage:
                'https://modelviewer.dev/shared-assets/environments/spruit_sunrise_1k_HDR.hdr',
            environmentImage:
                'https://modelviewer.dev/shared-assets/environments/spruit_sunrise_1k_HDR.hdr',
            shadowIntensity: 0.0,
            exposure: 1.5,
            cameraOrbit: '0deg 75deg 105%',
            cameraTarget: '0m 0m 0m',
            fieldOfView: '30deg',
            relatedJs: """
              (function() {
                window.coreTemp = 37.0;
                window.skinTemp = 33.0;
                window.vasoconstriction = 0.1;
                window.isColdActive = false;
                window.isSessionActive = false;

                const viewer = document.querySelector('model-viewer');
                let canvas = document.getElementById('thermal-overlay-canvas');
                if (!canvas) {
                  canvas = document.createElement('canvas');
                  canvas.id = 'thermal-overlay-canvas';
                  canvas.style.position = 'absolute';
                  canvas.style.top = '0';
                  canvas.style.left = '0';
                  canvas.style.width = '100%';
                  canvas.style.height = '100%';
                  canvas.style.zIndex = '10';
                  canvas.style.pointerEvents = 'none';
                  viewer.parentElement.appendChild(canvas);
                }

                const ctx = canvas.getContext('2d');
                function resize() {
                  canvas.width = canvas.clientWidth;
                  canvas.height = canvas.clientHeight;
                }
                window.addEventListener('resize', resize);
                resize();

                let rotationAngle = 0.0;
                let flowOffset = 0.0;

                function lerpColor(c1, c2, t) {
                  return [
                    c1[0] + (c2[0] - c1[0]) * t,
                    c1[1] + (c2[1] - c1[1]) * t,
                    c1[2] + (c2[2] - c1[2]) * t,
                    1.0
                  ];
                }

                const coldColor = [0.0, 0.9, 1.0];  // cyan
                const hotColor = [1.0, 0.34, 0.13]; // orange-red
                const mildColor = [0.74, 0.0, 1.0]; // purple/magenta

                function animate(time) {
                  requestAnimationFrame(animate);
                  if (!viewer.model) return;

                  let scene = null;
                  for (const sym of Object.getOwnPropertySymbols(viewer)) {
                    const val = viewer[sym];
                    if (val && (val.type === 'Scene' || val.isScene)) {
                      scene = val;
                      break;
                    }
                  }

                  const coreTemp = window.coreTemp;
                  const skinTemp = window.skinTemp;
                  const vasoconstriction = window.vasoconstriction;
                  const isColdActive = window.isColdActive;
                  const isSessionActive = window.isSessionActive;

                  // Auto-rotate the runner anatomy slowly
                  rotationAngle += 0.003 * 16.6;
                  if (scene) {
                    const model = scene.children[0];
                    if (model) {
                      model.rotation.y = rotationAngle * 0.05;
                    }

                    // Compute base colors based on current temperatures
                    const peripheralRatio = Math.max(0.0, Math.min(1.0, (skinTemp - 4.0) / (40.0 - 4.0)));
                    const coreRatio = Math.max(0.0, Math.min(1.0, (coreTemp - 35.0) / (40.0 - 35.0)));

                    const pColor = lerpColor(coldColor, hotColor, peripheralRatio);
                    const cColor = lerpColor(coldColor, hotColor, coreRatio);

                    // Apply mesh-level material shading
                    const materials = viewer.model.materials;
                    for (const mat of materials) {
                      const isCore = mat.name.includes('head') || mat.name.includes('chest') || mat.name.includes('back') || mat.name.includes('glutes') || mat.name.includes('shoulders');
                      const activeColor = isCore ? cColor : pColor;
                      
                      mat.pbrMetallicRoughness.setBaseColorFactor(activeColor);
                      if (mat.setEmissiveFactor) {
                        const glow = isCore ? (coreRatio * 1.5) : (peripheralRatio * 1.5);
                        mat.setEmissiveFactor([activeColor[0] * glow, activeColor[1] * glow, activeColor[2] * glow]);
                      }
                    }
                  }

                  ctx.clearRect(0, 0, canvas.width, canvas.height);
                  const cx = canvas.width / 2;
                  const cy = canvas.height / 2;
                  const scale = Math.min(canvas.width / 150, canvas.height / 150);

                  // Parallax extraction from camera orbit
                  let rotY = 0;
                  let rotX = 0;
                  const orbit = viewer.getCameraOrbit();
                  if (orbit) {
                    rotY = orbit.theta;
                    rotX = orbit.phi - Math.PI / 2;
                  }

                  function mapCoords(x, y, depth) {
                    const px = rotY * depth * 2.0;
                    const py = -rotX * depth * 2.0;
                    return {
                      x: cx + (x + px) * scale,
                      y: cy + (y + py) * scale
                    };
                  }

                  // Anchor points for callouts (Chest/Core and Calf/Skin)
                  const pCore = mapCoords(-10, -10, 5.0);
                  const pSkin = mapCoords(15, 30, 5.0);

                  const calloutCore = mapCoords(-55, -25, 10.0);
                  const calloutSkin = mapCoords(50, 15, 10.0);

                  // Draw Core callout
                  ctx.strokeStyle = 'rgba(255, 87, 34, 0.6)';
                  ctx.lineWidth = 1.0;
                  ctx.beginPath();
                  ctx.moveTo(pCore.x, pCore.y);
                  ctx.lineTo(calloutCore.x + 20 * scale, calloutCore.y + 5 * scale);
                  ctx.lineTo(calloutCore.x - 10 * scale, calloutCore.y + 5 * scale);
                  ctx.stroke();

                  ctx.fillStyle = '#FF5722';
                  ctx.beginPath();
                  ctx.arc(pCore.x, pCore.y, 3, 0, 2 * Math.PI);
                  ctx.fill();

                  ctx.fillStyle = 'rgba(15, 23, 42, 0.8)';
                  ctx.strokeStyle = '#FF572280';
                  ctx.beginPath();
                  if (ctx.roundRect) {
                    ctx.roundRect(calloutCore.x - 30 * scale, calloutCore.y - 12 * scale, 55 * scale, 15 * scale, 4);
                  } else {
                    ctx.rect(calloutCore.x - 30 * scale, calloutCore.y - 12 * scale, 55 * scale, 15 * scale);
                  }
                  ctx.fill();
                  ctx.stroke();

                  ctx.fillStyle = '#FFFFFF';
                  ctx.font = 'bold ' + 5 * scale + 'px sans-serif';
                  ctx.fillText('CORE: ' + coreTemp.toFixed(1) + ' °C', calloutCore.x - 26 * scale, calloutCore.y - 2 * scale);

                  // Draw Skin callout
                  ctx.strokeStyle = 'rgba(0, 229, 255, 0.6)';
                  ctx.lineWidth = 1.0;
                  ctx.beginPath();
                  ctx.moveTo(pSkin.x, pSkin.y);
                  ctx.lineTo(calloutSkin.x - 20 * scale, calloutSkin.y + 5 * scale);
                  ctx.lineTo(calloutSkin.x + 10 * scale, calloutSkin.y + 5 * scale);
                  ctx.stroke();

                  ctx.fillStyle = '#00E5FF';
                  ctx.beginPath();
                  ctx.arc(pSkin.x, pSkin.y, 3, 0, 2 * Math.PI);
                  ctx.fill();

                  ctx.fillStyle = 'rgba(15, 23, 42, 0.8)';
                  ctx.strokeStyle = '#00E5FF80';
                  ctx.beginPath();
                  if (ctx.roundRect) {
                    ctx.roundRect(calloutSkin.x - 10 * scale, calloutSkin.y - 12 * scale, 55 * scale, 15 * scale, 4);
                  } else {
                    ctx.rect(calloutSkin.x - 10 * scale, calloutSkin.y - 12 * scale, 55 * scale, 15 * scale);
                  }
                  ctx.fill();
                  ctx.stroke();

                  ctx.fillStyle = '#FFFFFF';
                  ctx.font = 'bold ' + 5 * scale + 'px sans-serif';
                  ctx.fillText('SKIN: ' + skinTemp.toFixed(1) + ' °C', calloutSkin.x - 6 * scale, calloutSkin.y - 2 * scale);

                  // Draw blood shunting flow arrows
                  if (isSessionActive) {
                    flowOffset += (vasoconstriction > 0.5 ? -1.0 : 1.0) * 0.8;
                    
                    ctx.strokeStyle = vasoconstriction > 0.5 ? 'rgba(0, 229, 255, 0.35)' : 'rgba(255, 87, 34, 0.35)';
                    ctx.lineWidth = 2 * scale;
                    ctx.setLineDash([4 * scale, 4 * scale]);
                    ctx.lineDashOffset = flowOffset;

                    // Draw lines along the arms/legs representing vascular flow
                    // Arm left path
                    const pShoulderL = mapCoords(-22, -15, 3.0);
                    const pHandL = mapCoords(-35, 10, 3.0);
                    ctx.beginPath();
                    ctx.moveTo(pShoulderL.x, pShoulderL.y);
                    ctx.lineTo(pHandL.x, pHandL.y);
                    ctx.stroke();

                    // Arm right path
                    const pShoulderR = mapCoords(22, -15, 3.0);
                    const pHandR = mapCoords(35, 10, 3.0);
                    ctx.beginPath();
                    ctx.moveTo(pShoulderR.x, pShoulderR.y);
                    ctx.lineTo(pHandR.x, pHandR.y);
                    ctx.stroke();

                    // Leg left path
                    const pHipL = mapCoords(-12, 15, 3.0);
                    const pFootL = mapCoords(-16, 65, 3.0);
                    ctx.beginPath();
                    ctx.moveTo(pHipL.x, pHipL.y);
                    ctx.lineTo(pFootL.x, pFootL.y);
                    ctx.stroke();

                    // Leg right path
                    const pHipR = mapCoords(12, 15, 3.0);
                    const pFootR = mapCoords(16, 65, 3.0);
                    ctx.beginPath();
                    ctx.moveTo(pHipR.x, pHipR.y);
                    ctx.lineTo(pFootR.x, pFootR.y);
                    ctx.stroke();

                    ctx.setLineDash([]); // Reset line dash
                  }
                }

                viewer.addEventListener('load', function() {
                  if (window.FlutterModelViewer) {
                    window.FlutterModelViewer.postMessage('loaded');
                  }
                });

                requestAnimationFrame(animate);
              })();
            """,
            javascriptChannels: {
              JavascriptChannel(
                'FlutterModelViewer',
                onMessageReceived: (message) {
                  if (message.message == 'loaded') {
                    setState(() {
                      _isModelLoaded = true;
                    });
                    _updateModelVisuals();
                  }
                },
              ),
            },
            onWebViewCreated: (controller) {
              _webViewController = controller;
            },
          ),
        ),
        if (_isModelLoaded)
          Positioned(
            top: 8,
            right: 8,
            child: InkWell(
              onTap: () {
                final controller = _webViewController;
                if (controller != null) {
                  controller.runJavaScript(
                    "document.querySelector('model-viewer').cameraOrbit = '0deg 75deg 105%'; document.querySelector('model-viewer').cameraTarget = '0m 0m 0m';",
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF5AC8FA).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.refresh,
                      color: Color(0xFF5AC8FA),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'RESET'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF5AC8FA),
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Paints dynamic body thermography (thermal map shifts)
class _ThermographyPainter extends CustomPainter {
  final double coreTemp;
  final double skinTemp;
  final double vasoconstriction;
  final bool isColdActive;

  _ThermographyPainter({
    required this.coreTemp,
    required this.skinTemp,
    required this.vasoconstriction,
    required this.isColdActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Outer body silhouette painter
    final bodyPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.white.withValues(alpha: 0.15);

    final fillPaint = Paint()..style = PaintingStyle.fill;

    // Silhouette outlines
    final center = width / 2;
    final headRadius = 24.0;
    final headCenter = Offset(center, height * 0.15);

    // Draw Head
    canvas.drawCircle(headCenter, headRadius, bodyPaint);

    // Draw Torso
    final torsoPath = Path()
      ..moveTo(center - 20, headCenter.dy + headRadius)
      ..lineTo(center + 20, headCenter.dy + headRadius) // neck
      ..quadraticBezierTo(
        center + 38,
        height * 0.35,
        center + 28,
        height * 0.65,
      ) // right arm/torso
      ..lineTo(center - 28, height * 0.65) // lower back
      ..quadraticBezierTo(
        center - 38,
        height * 0.35,
        center - 20,
        headCenter.dy + headRadius,
      ) // left arm/torso
      ..close();

    canvas.drawPath(torsoPath, bodyPaint);

    // Draw Legs
    final legsPath = Path()
      ..moveTo(center - 24, height * 0.65)
      ..lineTo(center + 24, height * 0.65)
      ..lineTo(center + 18, height * 0.95) // right leg
      ..lineTo(center + 2, height * 0.95)
      ..lineTo(center, height * 0.72) // crotch
      ..lineTo(center - 2, height * 0.95) // left leg
      ..lineTo(center - 18, height * 0.95)
      ..close();

    canvas.drawPath(legsPath, bodyPaint);

    // Shading based on current thermal state
    // Map cold/heat to body core vs periphery (shunt effect)
    final double peripheralRatio =
        (skinTemp - 4.0) / (40.0 - 4.0); // 0.0 (icy) to 1.0 (hot)
    final double coreRatio = (coreTemp - 35.0) / (40.0 - 35.0);

    // Base colors
    final Color coldColor = const Color(0xFF5AC8FA);
    final Color hotColor = const Color(0xFFFF5722);
    final Color mildColor = const Color(0xFFBD00FF);

    Color peripheralColor =
        Color.lerp(coldColor, hotColor, peripheralRatio) ?? mildColor;
    Color coreColor = Color.lerp(coldColor, hotColor, coreRatio) ?? mildColor;

    // Fill head and outer shell with peripheral color
    fillPaint.shader = _shellShaderFor(width, height, peripheralColor);
    canvas.drawCircle(headCenter, headRadius - 1.5, fillPaint);
    canvas.drawPath(torsoPath, fillPaint);
    canvas.drawPath(legsPath, fillPaint);

    // Core heat glow (layered translucent ovals, zero MaskFilter.blur)
    final coreCenter = Offset(center, height * 0.44);
    canvas.drawOval(
      Rect.fromCenter(center: coreCenter, width: 42, height: height * 0.36),
      Paint()..color = coreColor.withValues(alpha: 0.12),
    );
    canvas.drawOval(
      Rect.fromCenter(center: coreCenter, width: 30, height: height * 0.30),
      Paint()..color = coreColor.withValues(alpha: 0.22),
    );
    canvas.drawOval(
      Rect.fromCenter(center: coreCenter, width: 20, height: height * 0.24),
      Paint()..color = coreColor.withValues(alpha: 0.32),
    );

    // Hemodynamic directional shunt arrows (rising lines representing vasoconstriction backflow)
    if (isColdActive && vasoconstriction > 0.4) {
      final arrowPaint = Paint()
        ..color = coldColor.withValues(alpha: 0.4)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;

      final arrowPath = Path();
      // Draw flowing arrows up from limbs to core
      arrowPath.moveTo(center - 14, height * 0.85);
      arrowPath.lineTo(center - 10, height * 0.68);
      arrowPath.moveTo(center + 14, height * 0.85);
      arrowPath.lineTo(center + 10, height * 0.68);
      arrowPath.moveTo(center - 24, height * 0.5);
      arrowPath.lineTo(center - 12, height * 0.38);
      arrowPath.moveTo(center + 24, height * 0.5);
      arrowPath.lineTo(center + 12, height * 0.38);

      canvas.drawPath(arrowPath, arrowPaint);
    }
  }

  static Size? _cachedShellSize;
  static int? _cachedShellColorKey;
  static Shader? _cachedShellShader;

  static Shader _shellShaderFor(
    double width,
    double height,
    Color peripheralColor,
  ) {
    final size = Size(width, height);
    final key = peripheralColor.toARGB32();
    if (_cachedShellShader == null ||
        _cachedShellSize != size ||
        _cachedShellColorKey != key) {
      _cachedShellSize = size;
      _cachedShellColorKey = key;
      _cachedShellShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          peripheralColor.withValues(alpha: 0.15),
          peripheralColor.withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    }
    return _cachedShellShader!;
  }

  @override
  bool shouldRepaint(covariant _ThermographyPainter oldDelegate) {
    return oldDelegate.coreTemp != coreTemp ||
        oldDelegate.skinTemp != skinTemp ||
        oldDelegate.vasoconstriction != vasoconstriction ||
        oldDelegate.isColdActive != isColdActive;
  }
}

/// Circular breathing waves painter
class _BreathingWavesPainter extends CustomPainter {
  final double waveValue;
  final Color pulseColor;

  _BreathingWavesPainter({required this.waveValue, required this.pulseColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.32;

    // Draw multiple overlapping glowing circles
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Expanding outer wave
    wavePaint.color = pulseColor.withValues(alpha: 0.3 * (1.0 - waveValue));
    canvas.drawCircle(center, baseRadius + (waveValue * 28.0), wavePaint);

    // Medium wave
    wavePaint.color = pulseColor.withValues(
      alpha: 0.5 * (1.0 - (waveValue * 0.5)),
    );
    canvas.drawCircle(center, baseRadius + (waveValue * 14.0), wavePaint);

    // Main solid center circle
    final centerPaint = Paint()
      ..color = pulseColor.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, baseRadius, centerPaint);

    // Thin solid rim
    final rimPaint = Paint()
      ..color = pulseColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, baseRadius, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _BreathingWavesPainter oldDelegate) {
    return oldDelegate.waveValue != waveValue ||
        oldDelegate.pulseColor != pulseColor;
  }
}
