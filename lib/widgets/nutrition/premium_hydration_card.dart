import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

class PremiumHydrationCard extends StatefulWidget {
  final double currentMl;
  final double targetMl;
  final Function(double) onAddWater;

  const PremiumHydrationCard({
    super.key,
    required this.currentMl,
    required this.targetMl,
    required this.onAddWater,
  });

  @override
  State<PremiumHydrationCard> createState() => _PremiumHydrationCardState();
}

class _PremiumHydrationCardState extends State<PremiumHydrationCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;
  bool _isAppActive = true;
  bool _reducedMotion = false;

  bool get _shouldAnimate =>
      _isAppActive &&
      !_reducedMotion &&
      widget.currentMl > 0 &&
      widget.currentMl < widget.targetMl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncAnimationState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = AppMotion.reduced(context);
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant PremiumHydrationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentMl != widget.currentMl ||
        oldWidget.targetMl != widget.targetMl) {
      _syncAnimationState();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    _syncAnimationState();
  }

  void _syncAnimationState() {
    if (!mounted) return;
    if (_shouldAnimate && !AppMotion.pauseLiveUpdates.value) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
      return;
    }
    _controller.stop(canceled: false);
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncAnimationState);
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.targetMl > 0
        ? (widget.currentMl / widget.targetMl).clamp(0.0, 1.0)
        : 0.0;
    final percentage = (progress * 100).toInt();
    final remaining = (widget.targetMl - widget.currentMl).clamp(
      0.0,
      widget.targetMl,
    );

    return Container(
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
              const Expanded(
                child: Text(
                  'Hydratace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${widget.currentMl.toInt()} / ${widget.targetMl.toInt()} ml',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6C6C70),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                height: 96,
                width: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    RepaintBoundary(
                      child: Semantics(
                        image: true,
                        label: 'Hydration progress: $percentage%',
                        child: CustomPaint(
                          size: const Size(96, 96),
                          painter: _WavePainter(
                            animation: _controller,
                            progress: progress,
                            color: const Color(0xFF007AFF),
                          ),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percentage%',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1C1C1E),
                            letterSpacing: -0.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          'GOAL'.tr(context),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: Color(0xFF6C6C70),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      remaining <= 0
                          ? 'Goal reached for today! 🎉'.tr(context)
                          : '{ml} ml left for daily goal'
                                .tr(context)
                                .replaceAll('{ml}', '${remaining.toInt()}'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value: progress,
                        backgroundColor: AppTheme.progressTrackColor,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF007AFF),
                        ),
                        semanticsLabel: 'Hydration progress',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Optimal hydration supports muscle tone and recovery.'.tr(
                        context,
                      ),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF6C6C70),
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _buildQuickWaterPill(250, '+250 ml')),
              const SizedBox(width: 8),
              Expanded(child: _buildQuickWaterPill(500, '+500 ml')),
              const SizedBox(width: 8),
              Expanded(child: _buildQuickWaterPill(750, '+750 ml')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickWaterPill(double amount, String label) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () {
        HapticService.selection();
        widget.onAddWater(amount);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF007AFF).withValues(alpha: 0.20),
            width: 0.6,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 2,
          children: [
            const Icon(Icons.add_rounded, size: 14, color: Color(0xFF007AFF)),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1C1C1E),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final Animation<double> animation;
  final double progress;
  final Color color;

  _WavePainter({
    required this.animation,
    required this.progress,
    required this.color,
  }) : super(repaint: animation);

  static final Paint _wavePaint = Paint();
  static final Paint _bgPaint = Paint();
  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final Path _clipPath = Path();
  static final Path _wavePath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    _clipPath
      ..reset()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.clipPath(_clipPath);

    _bgPaint.color = color.withValues(alpha: 0.08);
    canvas.drawCircle(center, radius, _bgPaint);

    const double waveHeight = 5.0;
    final double waveY = size.height * (1.0 - progress);
    final double animPhase = animation.value * 2 * math.pi;

    _wavePath.reset();
    _wavePath.moveTo(0, waveY);
    for (double i = 0; i <= size.width; i += 2.0) {
      _wavePath.lineTo(
        i,
        waveY +
            math.sin((i / size.width * 2 * math.pi) + animPhase) * waveHeight,
      );
    }
    _wavePath.lineTo(size.width, size.height);
    _wavePath.lineTo(0, size.height);
    _wavePath.close();

    _wavePaint.color = color.withValues(alpha: 0.35);
    canvas.drawPath(_wavePath, _wavePaint);

    _borderPaint.color = color.withValues(alpha: 0.30);
    canvas.drawCircle(center, radius - 1, _borderPaint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
