import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../models/neuro_biometrics.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

class StroopTestScreen extends StatefulWidget {
  final Function(NeuroBiometrics) onTestComplete;

  const StroopTestScreen({super.key, required this.onTestComplete});

  @override
  State<StroopTestScreen> createState() => _StroopTestScreenState();
}

class _StroopTestScreenState extends State<StroopTestScreen> {
  // Test states: 'welcome' | 'playing' | 'results'
  String _gameState = 'welcome';
  int _currentTrial = 0;
  static const int _totalTrials = 12;

  late DateTime _trialStartTime;
  final List<int> _reactionTimes = [];
  int _correctAnswers = 0;

  // Question parameters
  late String _wordText;
  late Color _textColor;
  late String _correctColorName;
  late List<String> _options;

  // Dynamic colors mapping
  static const Map<String, Color> _colorsMap = {
    'ČERVENÁ': Color(0xFFFF073A),
    'MODRÁ': Color(0xFF5AC8FA),
    'ZELENÁ': Color(0xFF39FF14),
    'ŽLUTÁ': Color(0xFFFFB300),
  };

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  void _startTest() {
    setState(() {
      _gameState = 'playing';
      _currentTrial = 0;
      _correctAnswers = 0;
      _reactionTimes.clear();
    });
    _nextTrial();
  }

  void _nextTrial() {
    if (_currentTrial >= _totalTrials) {
      _finishTest();
      return;
    }

    final random = math.Random();
    final keys = _colorsMap.keys.toList();

    // Choose word text
    _wordText = keys[random.nextInt(keys.length)];
    // Choose text color (different from word text 80% of the time to trigger Stroop conflict)
    String colorKey = _wordText;
    if (random.nextDouble() < 0.8) {
      final alternateKeys = keys.where((k) => k != _wordText).toList();
      colorKey = alternateKeys[random.nextInt(alternateKeys.length)];
    }

    _textColor = _colorsMap[colorKey]!;
    _correctColorName = colorKey;

    // Options (always include the correct color)
    _options = List<String>.from(keys)..shuffle();

    setState(() {
      _currentTrial++;
      _trialStartTime = DateTime.now();
    });
  }

  void _handleAnswer(String chosenColorName) {
    final reactionTime = DateTime.now()
        .difference(_trialStartTime)
        .inMilliseconds;
    _reactionTimes.add(reactionTime);

    if (chosenColorName == _correctColorName) {
      _correctAnswers++;
    }

    _nextTrial();
  }

  void _finishTest() {
    // Math indicators
    final meanReactionTime = _reactionTimes.isEmpty
        ? 300
        : (_reactionTimes.reduce((a, b) => a + b) / _reactionTimes.length)
              .round();
    final accuracyPercent = (_correctAnswers / _totalTrials * 100).round();

    // Calculating recovery multiplier based on cognitive speed/accuracy
    double cognitiveMultiplier = 1.0;
    if (meanReactionTime > 420 || accuracyPercent < 75) {
      cognitiveMultiplier = 0.82; // Highly fatigued brain
    } else if (meanReactionTime < 280 && accuracyPercent >= 90) {
      cognitiveMultiplier = 1.15; // Elite focus/freshness
    } else if (meanReactionTime < 340 && accuracyPercent >= 80) {
      cognitiveMultiplier = 1.05; // Balanced
    } else {
      cognitiveMultiplier = 0.95; // Moderate fatigue
    }

    final biometrics = NeuroBiometrics(
      alphaWavePower: 0.65,
      betaWavePower: 0.42,
      thetaWavePower: 0.55,
      flowStateIndex: 78.5,
      cognitiveReactionTimeMs: meanReactionTime,
      cognitiveFatigueMultiplier: cognitiveMultiplier,
    );

    setState(() {
      _gameState = 'results';
    });

    widget.onTestComplete(biometrics);
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.neural,
      hueShift: 0.67,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Kognitivní Stroop Test',
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: _buildStateView(),
        ),
      ),
    );
  }

  Widget _buildStateView() {
    switch (_gameState) {
      case 'welcome':
        return _buildWelcomeView();
      case 'playing':
        return _buildPlayingView();
      case 'results':
        return _buildResultsView();
      default:
        return _buildWelcomeView();
    }
  }

  Widget _buildWelcomeView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.psychology, color: _neonCyan, size: 80),
        const SizedBox(height: 24),
        const Text(
          'KOGNITIVNÍ STROOP TEST',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tento 30sekundový test měří úroveň únavy centrální nervové soustavy (CNS) pomocí Stroopova efektu. Výsledky přizpůsobí doporučenou tréninkovou zátěž (Strain Budget) tvému aktuálnímu mentálnímu vyčerpání.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _textMuted, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 36),
        _buildInfoBullet('⚠️ Rychlé rozhodování pod kognitivním tlakem.'),
        _buildInfoBullet('🎨 Vybírej BARVU TEXTU, nikoli význam slova.'),
        _buildInfoBullet('⚡ Snaž se reagovat co nejrychleji a bez chyb.'),
        const SizedBox(height: 48),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _neonCyan,
            foregroundColor: const Color(0xFF070A0F),
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          onPressed: _startTest,
          child: const Text(
            'SPUSTIT KOGNITIVNÍ SKEN',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: _neonCyan, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: _textWhite,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayingView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Progress Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'SKEN CNS V PRŮBĚHU',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
            Text(
              'Otázka $_currentTrial / $_totalTrials',
              style: const TextStyle(
                color: _textWhite,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: _currentTrial / _totalTrials,
          backgroundColor: Colors.white.withValues(alpha: 0.06),
          color: _neonCyan,
          minHeight: 6,
          semanticsLabel: 'Stroop test progress',
        ),
        const Spacer(),

        // Stroop Word Box
        CyraCard(
          radius: 32,
          glow: _textColor.withValues(alpha: 0.15),
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
          child: Center(
            child: Text(
              _wordText,
              style: TextStyle(
                color: _textColor,
                fontSize: 48,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.0,
                shadows: [
                  Shadow(
                    color: _textColor.withValues(alpha: 0.25),
                    blurRadius: 15,
                  ),
                ],
              ),
            ),
          ),
        ),
        const Spacer(),

        // Action Options Buttons
        const Text(
          'ZVOL SPRÁVNOU BARVU TEXTU',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _options.map((opt) {
            return SizedBox(
              width: (MediaQuery.of(context).size.width - 52) / 2,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () => _handleAnswer(opt),
                child: Text(
                  opt,
                  style: const TextStyle(
                    color: _textWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildResultsView() {
    final meanReactionTime = _reactionTimes.isEmpty
        ? 300
        : (_reactionTimes.reduce((a, b) => a + b) / _reactionTimes.length)
              .round();
    final accuracyPercent = (_correctAnswers / _totalTrials * 100).round();

    // Mult evaluation message in Czech
    late final String messageTitle;
    late final String messageBody;
    late final Color scoreColor;

    if (meanReactionTime > 420 || accuracyPercent < 75) {
      scoreColor = const Color(0xFFFF073A);
      messageTitle = '⚠️ Detekována vysoká únava CNS';
      messageBody =
          'Tvoje reakční rychlost a chybovost indikují vysoké duševní vyčerpání a únavu nervového systému. Doporučujeme dnes snížit Strain Budget a omezit intenzivní anaerobní zátěž.';
    } else if (meanReactionTime < 280 && accuracyPercent >= 90) {
      scoreColor = const Color(0xFF39FF14);
      messageTitle = '⚡ Vynikající mentální reaktivita';
      messageBody =
          'Vynikající soustředění a rychlost reflexů! Tvůj nervový systém je dokonale regenerován a připraven na náročný rychlostní nebo intervalový trénink.';
    } else {
      scoreColor = const Color(0xFFFFB300);
      messageTitle = '✅ CNS v optimálním stavu';
      messageBody =
          'Tvoje kognitivní rychlost a stabilita jsou v normě. Můžeš pokračovat v tréninkovém plánu dle zavedené intenzity.';
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.verified_user_outlined, color: _neonCyan, size: 64),
        const SizedBox(height: 18),
        const Text(
          'KOGNITIVNÍ DIAGNOSTIKA DOKONČENA',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _textWhite,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 24),

        // Results Grid
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                messageTitle.toUpperCase(),
                style: TextStyle(
                  color: scoreColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                messageBody,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildResultsMetric('Reakční doba', '$meanReactionTime ms'),
                  _buildResultsMetric('Přesnost', '$accuracyPercent %'),
                  _buildResultsMetric(
                    'CNS Index',
                    accuracyPercent >= 90
                        ? 'Fresh'
                        : (accuracyPercent >= 75 ? 'Optimal' : 'Fatigued'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 48),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _neonCyan,
            foregroundColor: const Color(0xFF070A0F),
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'APLIKOVAT CNS MULTIPLIKÁTOR',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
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

  Widget _buildResultsMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: _textWhite,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
