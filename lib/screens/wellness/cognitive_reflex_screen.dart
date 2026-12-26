import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';

class CognitiveReflexScreen extends StatefulWidget {
  const CognitiveReflexScreen({super.key});

  @override
  State<CognitiveReflexScreen> createState() => _CognitiveReflexScreenState();
}

class _CognitiveReflexScreenState extends State<CognitiveReflexScreen>
    with SingleTickerProviderStateMixin {
  // Game states
  bool _isPlaying = false;
  int _currentRound = 0;
  final int _totalRounds = 5;
  int _activeTileIndex = -1; // 0 to 8
  bool _gridFocused = false;

  // Timing metrics
  DateTime? _tileSpawnTime;
  final List<int> _reactionTimes = [];
  double _averageReactionTime = 0.0;
  String _cnsStatus = 'NEAKTIVNÍ';

  // Animation controller for pulsing tiles
  late AnimationController _pulseController;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _pulseController.stop();
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _startTest() {
    setState(() {
      _isPlaying = true;
      _currentRound = 0;
      _reactionTimes.clear();
      _averageReactionTime = 0.0;
      _cnsStatus = 'MĚŘÍM CNS...';
    });

    _spawnNextTile();
  }

  void _spawnNextTile() {
    if (_currentRound >= _totalRounds) {
      _finishTest();
      return;
    }

    // Wait a random delay between 600ms and 1500ms before showing next target
    final int delayMs = 600 + math.Random().nextInt(900);
    Timer(Duration(milliseconds: delayMs), () {
      if (!mounted || !_isPlaying) return;
      setState(() {
        _activeTileIndex = math.Random().nextInt(9);
        _tileSpawnTime = DateTime.now();
      });
    });
  }

  void _onTileTapped(int index) {
    if (!_isPlaying || _activeTileIndex == -1 || index != _activeTileIndex) {
      return;
    }

    final tapTime = DateTime.now();
    final reactionMs = tapTime.difference(_tileSpawnTime!).inMilliseconds;

    setState(() {
      _reactionTimes.add(reactionMs);
      _activeTileIndex = -1;
      _currentRound++;
    });

    _spawnNextTile();
  }

  void _finishTest() {
    setState(() {
      _isPlaying = false;
      _activeTileIndex = -1;
      if (_reactionTimes.isNotEmpty) {
        _averageReactionTime =
            _reactionTimes.reduce((a, b) => a + b) / _reactionTimes.length;
        if (_averageReactionTime < 260) {
          _cnsStatus = 'CNS REAKTIVITA DOKONALÁ';
        } else if (_averageReactionTime < 350) {
          _cnsStatus = 'CNS REAKTIVITA STABILNÍ';
        } else {
          _cnsStatus = 'CNS ÚNAVA DETEKOVÁNA';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.neural,
      hueShift: 0.11,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Kognitivní Reflex CNS',
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header title
              const Text(
                'NEUROLOGICKÉ DIAGNOSTICKÉ CENTRUM',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Změřte svou kognitivní odezvu klikáním na rozsvícené neonové terče. Výsledný reakční čas slouží k přímé detekci únavy centrální nervové soustavy (CNS).',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Matice reflexů Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'MŘÍŽKA REAKČNÍHO TESTU',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                _averageReactionTime > 0 &&
                                    _averageReactionTime < 350
                                ? _neonCyan.withValues(alpha: 0.1)
                                : (_averageReactionTime >= 350
                                      ? _neonPink.withValues(alpha: 0.1)
                                      : Colors.white.withValues(alpha: 0.02)),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color:
                                  _averageReactionTime > 0 &&
                                      _averageReactionTime < 350
                                  ? _neonCyan.withValues(alpha: 0.3)
                                  : (_averageReactionTime >= 350
                                        ? _neonPink.withValues(alpha: 0.3)
                                        : Colors.white10),
                            ),
                          ),
                          child: Text(
                            _cnsStatus,
                            style: TextStyle(
                              color:
                                  _averageReactionTime > 0 &&
                                      _averageReactionTime < 350
                                  ? _neonCyan
                                  : (_averageReactionTime >= 350
                                        ? _neonPink
                                        : _textMuted),
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Reflex Grid CustomPainter and interactive taps
                    FocusableActionDetector(
                      onShowFocusHighlight: (focused) {
                        if (_gridFocused != focused && mounted) {
                          setState(() => _gridFocused = focused);
                        }
                      },
                      shortcuts: const <ShortcutActivator, Intent>{
                        SingleActivator(LogicalKeyboardKey.enter):
                            ActivateIntent(),
                        SingleActivator(LogicalKeyboardKey.space):
                            ActivateIntent(),
                      },
                      actions: <Type, Action<Intent>>{
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            if (_isPlaying && _activeTileIndex >= 0) {
                              _onTileTapped(_activeTileIndex);
                            }
                            return null;
                          },
                        ),
                      },
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: _gridFocused
                              ? Border.all(
                                  color: const Color(0xFF0055CC),
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) {
                            if (!_isPlaying || _activeTileIndex == -1) return;
                            final dx = details.localPosition.dx;
                            final dy = details.localPosition.dy;

                            // Map coordinates to 3x3 index
                            final int col = (dx / 80).toInt().clamp(0, 2);
                            final int row = (dy / 80).toInt().clamp(0, 2);
                            final int index = row * 3 + col;
                            _onTileTapped(index);
                          },
                          child: Center(
                            child: SizedBox(
                              height: 240,
                              width: 240,
                              child: Semantics(
                                image: true,
                                label:
                                    'Cognitive reflex 3 by 3 target grid, round ${_currentRound + 1} of $_totalRounds',
                                child: ExcludeSemantics(
                                  child: AnimatedBuilder(
                                    animation: _pulseController,
                                    builder: (context, child) {
                                      return RepaintBoundary(
                                        child: CustomPaint(
                                          painter: _ReflexGridPainter(
                                            activeTileIndex: _activeTileIndex,
                                            pulseValue: _pulseController.value,
                                            colorCyan: _neonCyan,
                                            colorPink: _neonPink,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isPlaying
                          ? 'KOLO ${_currentRound + 1} / $_totalRounds: KLIKNI NA NEONOVÝ TERČ!'
                          : 'KLIKNĚTE NA TLAČÍTKO DOLE PRO SPUŠTĚNÍ TESTU',
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Metrics indicators
              Row(
                children: [
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PRŮMĚRNÝ REFLEX',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _averageReactionTime > 0
                                ? '${_averageReactionTime.toStringAsFixed(0)} ms'
                                : '-- ms',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Ideální pod 260ms',
                            style: TextStyle(color: _neonCyan, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ODCHYLKA REFLEXŮ',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _reactionTimes.length >= 2
                                ? '${(_reactionTimes[1] - _reactionTimes[0]).abs()} ms'
                                : '-- ms',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Stabilita nervů',
                            style: TextStyle(color: _neonGold, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 3. AI CNS Diagnostic recommendations
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.psychology_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'CNS DIAGNOSTIKA NEUROLOGA (CZ)'.tr(),
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Biometrický posudek a doporučení k tréninku:',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _averageReactionTime == 0.0
                          ? 'Spusťte test k analýze odezvy centrálního nervového systému.'
                          : (_averageReactionTime < 260
                                ? 'Vynikající stav CNS! Tvá reakční doba ${_averageReactionTime.toStringAsFixed(0)} ms ukazuje na dokonalou neurotransmiterovou aktivitu a nulovou únavu mozkového kmene. Dnešní den je naprosto ideální pro vysoce intenzivní intervalový trénink (HIIT), sprinty nebo technicky náročný trailový běh. Nervosvalová koordinace je na svém maximu.'
                                : (_averageReactionTime < 350
                                      ? 'Nervová soustava je v rovnováze. Hodnota ${_averageReactionTime.toStringAsFixed(0)} ms odpovídá zdravému běžnému stavu bez závažné únavy. Můžete zařadit standardní aerobní trénink, tempový běh či tempovou vytrvalost. Dbejte na dostatečné předtréninkové rozcvičení.'
                                      : 'Pozor! Detekovali jsme zvýšenou únavu centrální nervové soustavy (průměrná odezva ${_averageReactionTime.toStringAsFixed(0)} ms). Odezva synapsí je zpomalena. Důrazně doporučujeme vyhnout se anaerobnímu a intervalovému tréninku. Raději zařaďte lehký regenerační klus v zóně 1 nebo trénink zcela vynechejte k zamezení syndromu vyhoření CNS.')),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Game Trigger Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isPlaying ? _neonPink : _neonCyan,
                  foregroundColor: const Color(0xFF05070B),
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                ),
                onPressed: _isPlaying ? null : _startTest,
                icon: Icon(
                  _isPlaying ? Icons.sync_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(
                  _isPlaying ? 'MĚŘÍM REAKCE...' : 'SPUSTIT CNS REFLEX TEST',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

class _ReflexGridPainter extends CustomPainter {
  final int activeTileIndex;
  final double pulseValue;
  final Color colorCyan;
  final Color colorPink;

  _ReflexGridPainter({
    required this.activeTileIndex,
    required this.pulseValue,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double step = size.width / 3;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw grid bounds and dividers
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), gridPaint);
    canvas.drawLine(Offset(step, 0), Offset(step, size.height), gridPaint);
    canvas.drawLine(
      Offset(step * 2, 0),
      Offset(step * 2, size.height),
      gridPaint,
    );
    canvas.drawLine(Offset(0, step), Offset(size.width, step), gridPaint);
    canvas.drawLine(
      Offset(0, step * 2),
      Offset(size.width, step * 2),
      gridPaint,
    );

    // Draw standard tiles
    final tilePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.fill;

    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 3; c++) {
        final int index = r * 3 + c;
        if (index != activeTileIndex) {
          canvas.drawRect(
            Rect.fromLTWH(
              c * step + 4.0,
              r * step + 4.0,
              step - 8.0,
              step - 8.0,
            ),
            tilePaint,
          );
        }
      }
    }

    // Draw active targets with pulsing glow
    if (activeTileIndex != -1) {
      final int activeRow = activeTileIndex ~/ 3;
      final int activeCol = activeTileIndex % 3;

      final double x = activeCol * step + 4.0;
      final double y = activeRow * step + 4.0;
      final rect = Rect.fromLTWH(x, y, step - 8.0, step - 8.0);

      final double glowScale = 1.0 + (pulseValue * 0.12);
      final double centerOffset = (step - 8.0) * (glowScale - 1.0) / 2;
      final glowRect = Rect.fromLTWH(
        x - centerOffset,
        y - centerOffset,
        (step - 8.0) * glowScale,
        (step - 8.0) * glowScale,
      );

      final targetPaint = Paint()
        ..color = colorCyan
        ..style = PaintingStyle.fill;

      final double glowAlpha = (0.25 - (pulseValue * 0.1)).clamp(0.0, 1.0);
      final glowOuterPaint = Paint()
        ..color = colorCyan.withValues(alpha: glowAlpha * 0.45)
        ..style = PaintingStyle.fill;
      final glowPaint = Paint()
        ..color = colorCyan.withValues(alpha: glowAlpha)
        ..style = PaintingStyle.fill;

      canvas.drawRect(glowRect.inflate(4.0), glowOuterPaint);
      canvas.drawRect(glowRect, glowPaint);
      canvas.drawRect(rect, targetPaint);

      // White core blip
      final corePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(x + (step - 8.0) / 2, y + (step - 8.0) / 2),
        6.0,
        corePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ReflexGridPainter oldDelegate) {
    return oldDelegate.activeTileIndex != activeTileIndex ||
        (activeTileIndex >= 0 && oldDelegate.pulseValue != pulseValue) ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink;
  }
}
