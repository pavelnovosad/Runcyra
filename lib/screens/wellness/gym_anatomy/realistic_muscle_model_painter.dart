import 'dart:math' as math;
import 'dart:ui' show PictureRecorder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../widgets/common/accessible_visual_encoding.dart';

enum MuscleViewSide {
  anterior, // Front
  posterior, // Back
}

enum AtlasVisualStyle { photorealisticFibers, fatigueHeatmap, workoutTarget }

/// A medical & athletic masterwork vector painter for human musculature.
/// Renders true anatomical multi-head muscle bodies with 3D volumetric depth,
/// biological tissue tinting, directional myofibril striations, and studio specular highlights.
/// Calibrated to align with sub-pixel precision over 768 x 1376 photorealistic écorché plates.
class RealisticMuscleModelPainter extends CustomPainter {
  final MuscleViewSide viewSide;
  final String selectedMuscleKey;
  final Map<String, double> muscleFatigue;
  final double animationValue;
  final bool isHighlightOnly;
  final bool isMale;
  final Map<String, double>?
  activeExerciseInfluence; // {muscleKey: weight 0.0..1.0}
  final Map<String, double>?
  workoutLoadLevels; // {muscleKey: fatigue/load 0.0..100.0}
  final bool
  isPlannedMode; // false = Odcvičeno (pump / volcanic glow), true = V plánu (laser target)
  final bool showMuscleDots; // whether to draw apex radar pins on sub-muscles
  final AtlasVisualStyle visualStyle;

  Path? _revealCollector;

  RealisticMuscleModelPainter({
    required this.viewSide,
    required this.selectedMuscleKey,
    required this.muscleFatigue,
    this.animationValue = 1.0,
    this.isHighlightOnly = false,
    this.isMale = true,
    this.activeExerciseInfluence,
    this.workoutLoadLevels,
    this.isPlannedMode = false,
    this.showMuscleDots = false,
    this.visualStyle = AtlasVisualStyle.photorealisticFibers,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double plateWidth = 768.0;
    const double plateHeight = 1376.0;
    const double imgAspect = plateWidth / plateHeight;

    final double imgHeight = size.height;
    final double imgWidth = imgHeight * imgAspect;
    final double imgLeft = (size.width - imgWidth) / 2.0;

    canvas.save();
    canvas.translate(imgLeft, 0.0);
    canvas.scale(imgWidth / plateWidth, imgHeight / plateHeight);

    if (viewSide == MuscleViewSide.anterior) {
      _paintAnterior(canvas);
    } else {
      _paintPosterior(canvas);
    }

    canvas.restore();
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🫁 ANTERIOR VIEW
  // ════════════════════════════════════════════════════════════════════════════

  void _paintAnterior(Canvas canvas) {
    _drawAnteriorNeckSCM(canvas);
    _drawAnteriorDeltoids(canvas);
    _drawAnteriorPectorals(canvas);
    _drawAnteriorArms(canvas);
    _drawAnteriorCoreAndObliques(canvas);
    _drawAnteriorGroinAndAdductors(canvas);
    _drawAnteriorQuadriceps(canvas);
    _drawAnteriorLowerLegs(canvas);
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🏃 POSTERIOR VIEW
  // ════════════════════════════════════════════════════════════════════════════

  void _paintPosterior(Canvas canvas) {
    _drawPosteriorTrapezius(canvas);
    _drawPosteriorShouldersAndScapula(canvas);
    _drawPosteriorTriceps(canvas);
    _drawPosteriorLatsAndSpine(canvas);
    _drawPosteriorGluteals(canvas);
    _drawPosteriorHamstrings(canvas);
    _drawPosteriorCalves(canvas);
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🎨 CINEMATIC VOLUMETRIC MUSCLE RENDERING PIPELINE
  // ════════════════════════════════════════════════════════════════════════════

  void _renderAnatomicalMuscle({
    required Canvas canvas,
    required String muscleKey,
    required Path path,
    required Offset lightCenter,
    List<Path>? headPaths,
    List<Path>? apexPaths,
    double relativeIntensity = 1.0,
  }) {
    // 1. Female anatomical adaptation when !isMale (proportional hip/shoulder curvature)
    Path renderPath = path;
    List<Path>? renderHeads = headPaths;
    List<Path>? renderApexes = apexPaths;

    if (!isMale) {
      final bounds = path.getBounds();
      final double cy = bounds.center.dy;
      double sx = 1.0;
      if (cy < 420) {
        sx = 0.88; // Slightly narrower shoulders and chest
      } else if (cy < 640) {
        sx = 0.84; // Sculpted feminine waistline
      } else if (cy < 980) {
        sx = 1.03; // Naturally wider athletic pelvis
      } else {
        sx = 0.92; // Tapered calves
      }
      final matrix = Matrix4.identity()
        ..translateByDouble(384.0 * (1.0 - sx), 0.0, 0.0, 1.0)
        ..scaleByDouble(sx, 1.0, 1.0, 1.0);
      final matStorage = matrix.storage;

      renderPath = path.transform(matStorage);
      if (headPaths != null) {
        renderHeads = headPaths.map((h) => h.transform(matStorage)).toList();
      }
      if (apexPaths != null) {
        renderApexes = apexPaths.map((a) => a.transform(matStorage)).toList();
      }
    }

    final String key = muscleKey.toLowerCase();
    double exerciseWeight = activeExerciseInfluence?[key] ?? 0.0;
    if (exerciseWeight == 0.0 && activeExerciseInfluence != null) {
      if (key == 'shoulders') {
        exerciseWeight = activeExerciseInfluence?['deltoids'] ?? 0.0;
      } else if (key == 'arms') {
        exerciseWeight = math.max(
          activeExerciseInfluence?['biceps'] ?? 0.0,
          activeExerciseInfluence?['triceps'] ?? 0.0,
        );
      }
    }

    final bool hasActiveInfluence =
        activeExerciseInfluence != null && activeExerciseInfluence!.isNotEmpty;
    final bool isSelected =
        !hasActiveInfluence && selectedMuscleKey.toLowerCase() == key;
    final double fatigue =
        (workoutLoadLevels?[key] ?? (muscleFatigue[muscleKey] ?? 0.0)).clamp(
          0.0,
          100.0,
        );

    // Multi-tier activation for workout planning & execution
    final bool isPrimaryTarget =
        (hasActiveInfluence && exerciseWeight >= 0.68) ||
        (!hasActiveInfluence && isSelected);
    final bool isSecondaryTarget =
        hasActiveInfluence && !isPrimaryTarget && exerciseWeight >= 0.35;
    final bool isStabilizer =
        hasActiveInfluence &&
        !isPrimaryTarget &&
        !isSecondaryTarget &&
        exerciseWeight > 0.0;

    if (_revealCollector != null) {
      if (isPrimaryTarget ||
          isSecondaryTarget ||
          isStabilizer ||
          fatigue > 12.0) {
        _revealCollector!.addPath(renderPath, Offset.zero);
      }
      return;
    }

    if (visualStyle != AtlasVisualStyle.workoutTarget) {
      // Biological multi-pass tissue shading that preserves underlying photographic striations
      _renderPhotorealisticBiologicalTissue(
        canvas: canvas,
        renderPath: renderPath,
        renderHeads: renderHeads ?? [renderPath],
        renderApexes: renderApexes,
        lightCenter: lightCenter,
        fatigue: fatigue,
        isPrimaryTarget: isPrimaryTarget,
        isSecondaryTarget: isSecondaryTarget,
        isStabilizer: isStabilizer,
        exerciseWeight: exerciseWeight,
        pulse: 0.94 + (0.06 * math.sin(animationValue * 2 * math.pi)),
        relativeIntensity: relativeIntensity,
      );
      return;
    }

    if (isHighlightOnly &&
        !isPrimaryTarget &&
        !isSecondaryTarget &&
        !isStabilizer &&
        fatigue <= 5.0) {
      return;
    }

    final double pulse = 0.92 + (0.08 * math.sin(animationValue * 2 * math.pi));

    if (isPrimaryTarget) {
      // ════════════════════════════════════════════════════════════════════════
      // TIER 1: PRIMARY TARGET (100% Load / Peak Contraction)
      // ════════════════════════════════════════════════════════════════════════
      // Fluid biological color transition from golden amber (fresh) to fiery crimson (DOMS)
      final Color baseAccent;
      final Color deepSubsurface;
      if (fatigue < 35.0) {
        final double t = (fatigue / 35.0).clamp(0.0, 1.0);
        baseAccent = Color.lerp(
          const Color(0xFFFFB300),
          const Color(0xFFFF8C00),
          t,
        )!;
        deepSubsurface = Color.lerp(
          const Color(0xFFFF5722),
          const Color(0xFFFF3D00),
          t,
        )!;
      } else {
        final double t = ((fatigue - 35.0) / 65.0).clamp(0.0, 1.0);
        baseAccent = Color.lerp(
          const Color(0xFFFF8C00),
          const Color(0xFFFF2D55),
          t,
        )!;
        deepSubsurface = Color.lerp(
          const Color(0xFFFF3D00),
          const Color(0xFFD50000),
          t,
        )!;
      }

      const Color apexGleamColor = Color(
        0xFFFFFDE7,
      ); // Specular white-gold core

      if (!isPlannedMode) {
        // ── MODE: ODCVIČENO (Rich Volumetric Muscular Pump & Energy) ─────────
        // 1. Broad atmospheric bioluminescent aura (soft, non-bleeding halo)
        final auraPaint = Paint()
          ..color = baseAccent.withValues(
            alpha: 0.16 * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, auraPaint);

        // 2. Subcutaneous Arterial Scattering (warm internal red undertone)
        final sssPaint = Paint()
          ..color = deepSubsurface.withValues(
            alpha: 0.18 * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, sssPaint);

        // 3. Volumetric 3D Muscle Bellies (individual head definition with radial falloff)
        final List<Path> targetHeads = renderHeads ?? [renderPath];
        for (final head in targetHeads) {
          final headRect = _safeRect(head.getBounds());

          // Stage 3A: Soft subcutaneous arterial fill (isotropic, streak-free)
          final coreFill = Paint()
            ..color = baseAccent.withValues(
              alpha: 0.22 * pulse * relativeIntensity,
            )
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, coreFill);

          // Stage 3B: Volumetric bulb swelling with radial light curvature
          final double headRelX =
              ((lightCenter.dx - headRect.center.dx) / (headRect.width / 2.0))
                  .clamp(-0.40, 0.40);
          final double headRelY =
              ((lightCenter.dy - headRect.center.dy) / (headRect.height / 2.0))
                  .clamp(-0.35, 0.35);
          final bellyAlignment = Alignment(headRelX, (headRelY * 0.4) - 0.12);

          final bellyPaint = Paint()
            ..shader = RadialGradient(
              center: bellyAlignment,
              radius: 0.82,
              colors: [
                apexGleamColor.withValues(
                  alpha: 0.78 * pulse * relativeIntensity,
                ),
                baseAccent.withValues(alpha: 0.58 * pulse * relativeIntensity),
                baseAccent.withValues(alpha: 0.24 * pulse * relativeIntensity),
                deepSubsurface.withValues(
                  alpha: 0.08 * pulse * relativeIntensity,
                ),
                Colors.transparent,
              ],
              stops: const [0.0, 0.22, 0.52, 0.78, 1.0],
            ).createShader(headRect)
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, bellyPaint);
        }

        // 4. Specular Apex Ridge Gleams (dual-pass wet fascial sheen with tapered rounded caps)
        if (renderApexes != null) {
          for (final apex in renderApexes) {
            // Pass 4A: Soft luminous bloom halo (solid color + rounded cap naturally feathers)
            final gleamBloomPaint = Paint()
              ..color = apexGleamColor.withValues(
                alpha: 0.58 * pulse * relativeIntensity,
              )
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            // Pass 4B: Razor-fine specular spine crest
            final gleamSpinePaint = Paint()
              ..color = const Color(
                0xFFFFFFFF,
              ).withValues(alpha: 0.86 * pulse * relativeIntensity)
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.3
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            canvas.drawPath(apex, gleamBloomPaint);
            canvas.drawPath(apex, gleamSpinePaint);
          }
        }
      } else {
        // ── MODE: V PLÁNU (Laser Target / Futuristic Blueprint Hologram) ─────
        const Color planColor = Color(0xFFFFD60A);

        final laserAura = Paint()
          ..color = planColor.withValues(
            alpha: 0.18 * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, laserAura);

        final List<Path> targetHeads = renderHeads ?? [renderPath];
        for (final head in targetHeads) {
          final targetFill = Paint()
            ..color = planColor.withValues(
              alpha: 0.20 * pulse * relativeIntensity,
            )
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, targetFill);
        }

        if (renderApexes != null) {
          for (final apex in renderApexes) {
            final laserApex = Paint()
              ..color = const Color(
                0xFFFFFFFF,
              ).withValues(alpha: 0.82 * pulse * relativeIntensity)
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;
            canvas.drawPath(apex, laserApex);
          }
        }
      }
    } else if (isSecondaryTarget) {
      // ════════════════════════════════════════════════════════════════════════
      // TIER 2: SECONDARY / SYNERGIST TARGET (50-79% Supportive Load)
      // ════════════════════════════════════════════════════════════════════════
      const Color synergistColor = Color(0xFFFF9500); // Radiant Tangerine
      const Color deepSubsurface = Color(0xFFFF3D00);
      const Color apexColor = Color(0xFFFFE082);
      final double weightAlpha = (exerciseWeight / 1.0).clamp(0.45, 0.88);

      if (!isPlannedMode) {
        final aura = Paint()
          ..color = synergistColor.withValues(
            alpha: 0.14 * weightAlpha * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, aura);

        final sssPaint = Paint()
          ..color = deepSubsurface.withValues(
            alpha: 0.15 * weightAlpha * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, sssPaint);

        final List<Path> targetHeads = renderHeads ?? [renderPath];
        for (final head in targetHeads) {
          final headRect = _safeRect(head.getBounds());

          final innerFill = Paint()
            ..color = synergistColor.withValues(
              alpha: 0.18 * weightAlpha * pulse * relativeIntensity,
            )
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, innerFill);

          final double headRelX =
              ((lightCenter.dx - headRect.center.dx) / (headRect.width / 2.0))
                  .clamp(-0.40, 0.40);
          final double headRelY =
              ((lightCenter.dy - headRect.center.dy) / (headRect.height / 2.0))
                  .clamp(-0.35, 0.35);
          final bellyAlignment = Alignment(headRelX, (headRelY * 0.4) - 0.12);

          final bellyPaint = Paint()
            ..shader = RadialGradient(
              center: bellyAlignment,
              radius: 0.82,
              colors: [
                apexColor.withValues(
                  alpha: 0.68 * weightAlpha * pulse * relativeIntensity,
                ),
                synergistColor.withValues(
                  alpha: 0.48 * weightAlpha * pulse * relativeIntensity,
                ),
                synergistColor.withValues(
                  alpha: 0.20 * weightAlpha * pulse * relativeIntensity,
                ),
                deepSubsurface.withValues(
                  alpha: 0.06 * weightAlpha * pulse * relativeIntensity,
                ),
                Colors.transparent,
              ],
              stops: const [0.0, 0.24, 0.54, 0.80, 1.0],
            ).createShader(headRect)
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, bellyPaint);
        }

        if (renderApexes != null) {
          for (final apex in renderApexes) {
            final gleamBloom = Paint()
              ..color = apexColor.withValues(
                alpha: 0.50 * weightAlpha * pulse * relativeIntensity,
              )
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            final gleamSpine = Paint()
              ..color = const Color(0xFFFFFFFF).withValues(
                alpha: 0.75 * weightAlpha * pulse * relativeIntensity,
              )
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            canvas.drawPath(apex, gleamBloom);
            canvas.drawPath(apex, gleamSpine);
          }
        }
      } else {
        final targetFill = Paint()
          ..color = synergistColor.withValues(
            alpha: 0.16 * weightAlpha * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen
          ..style = PaintingStyle.fill;
        canvas.drawPath(renderPath, targetFill);
      }
    } else if (isStabilizer) {
      // ════════════════════════════════════════════════════════════════════════
      // TIER 3: STABILIZER & KINETIC CHAIN (1-34% Postural Balance)
      // ════════════════════════════════════════════════════════════════════════
      const Color stabilizerColor = Color(0xFF00C7BE); // Electric Teal
      const Color apexColor = Color(0xFFB2EBF2); // Pale ice cyan
      const Color deepCyan = Color(0xFF00838F);

      if (!isPlannedMode) {
        final aura = Paint()
          ..color = stabilizerColor.withValues(
            alpha: 0.14 * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, aura);

        final sssPaint = Paint()
          ..color = deepCyan.withValues(alpha: 0.14 * pulse * relativeIntensity)
          ..blendMode = BlendMode.screen;
        canvas.drawPath(renderPath, sssPaint);

        final List<Path> targetHeads = renderHeads ?? [renderPath];
        for (final head in targetHeads) {
          final headRect = _safeRect(head.getBounds());

          final innerFill = Paint()
            ..color = stabilizerColor.withValues(
              alpha: 0.16 * pulse * relativeIntensity,
            )
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, innerFill);

          final double headRelX =
              ((lightCenter.dx - headRect.center.dx) / (headRect.width / 2.0))
                  .clamp(-0.40, 0.40);
          final double headRelY =
              ((lightCenter.dy - headRect.center.dy) / (headRect.height / 2.0))
                  .clamp(-0.35, 0.35);
          final bellyAlignment = Alignment(headRelX, (headRelY * 0.4) - 0.12);

          final bellyPaint = Paint()
            ..shader = RadialGradient(
              center: bellyAlignment,
              radius: 0.82,
              colors: [
                apexColor.withValues(alpha: 0.65 * pulse * relativeIntensity),
                const Color(
                  0xFF00E5D8,
                ).withValues(alpha: 0.45 * pulse * relativeIntensity),
                stabilizerColor.withValues(
                  alpha: 0.18 * pulse * relativeIntensity,
                ),
                deepCyan.withValues(alpha: 0.05 * pulse * relativeIntensity),
                Colors.transparent,
              ],
              stops: const [0.0, 0.24, 0.54, 0.80, 1.0],
            ).createShader(headRect)
            ..blendMode = BlendMode.screen
            ..style = PaintingStyle.fill;
          canvas.drawPath(head, bellyPaint);
        }

        if (renderApexes != null) {
          for (final apex in renderApexes) {
            final gleamBloom = Paint()
              ..color = apexColor.withValues(
                alpha: 0.48 * pulse * relativeIntensity,
              )
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.0
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            final gleamSpine = Paint()
              ..color = const Color(
                0xFFFFFFFF,
              ).withValues(alpha: 0.70 * pulse * relativeIntensity)
              ..blendMode = BlendMode.screen
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round;

            canvas.drawPath(apex, gleamBloom);
            canvas.drawPath(apex, gleamSpine);
          }
        }
      } else {
        final targetFill = Paint()
          ..color = stabilizerColor.withValues(
            alpha: 0.14 * pulse * relativeIntensity,
          )
          ..blendMode = BlendMode.screen
          ..style = PaintingStyle.fill;
        canvas.drawPath(renderPath, targetFill);
      }
    } else if (fatigue > 5.0) {
      final double fatigueFactor = (fatigue / 100.0).clamp(0.0, 1.0);
      final Color heatColor = fatigue >= 65.0
          ? const Color(0xFFFF453A)
          : const Color(0xFFFF9F0A);
      final heatPaint = Paint()
        ..color = heatColor.withValues(alpha: 0.15 * fatigueFactor)
        ..blendMode = BlendMode.screen;
      canvas.drawPath(renderPath, heatPaint);
    }
  }

  /// Renders photorealistic biological tissue shading:
  /// 1) Preserves écorché muscle fibers via `BlendMode.color` + soft `BlendMode.modulate` tinting
  /// 2) Draws clipped directional myofibril striations aligned to each muscle belly
  /// 3) Applies tendon insertion falloff + studio key/rim specular sheen.
  void _renderPhotorealisticBiologicalTissue({
    required Canvas canvas,
    required Path renderPath,
    required List<Path> renderHeads,
    required List<Path>? renderApexes,
    required Offset lightCenter,
    required double fatigue,
    required bool isPrimaryTarget,
    required bool isSecondaryTarget,
    required bool isStabilizer,
    required double exerciseWeight,
    required double pulse,
    required double relativeIntensity,
  }) {
    final bool isHeatmapMode = visualStyle == AtlasVisualStyle.fatigueHeatmap;
    final double fatigueNorm = (fatigue / 100.0).clamp(0.0, 1.0);
    final bool hasHighlight =
        isPrimaryTarget || isSecondaryTarget || isStabilizer;

    if (isHeatmapMode && fatigue <= 4.0 && !hasHighlight) {
      // Subtle cool rested biological graphite sheen
      final restedTint = Paint()
        ..color = const Color(0xFF475569).withValues(alpha: 0.14)
        ..blendMode = BlendMode.color;
      canvas.drawPath(renderPath, restedTint);
      return;
    }

    if (!isHeatmapMode && !hasHighlight && fatigue <= 4.0) {
      // Preserve true photorealistic crimson fibers and pearlescent tendons on the plate
      return;
    }

    // Determine realistic biological tissue color (rose-oxygenated -> arterial crimson -> deep DOMS ruby)
    final Color tissueHue;
    final double strength;
    if (isPlannedMode && hasHighlight) {
      tissueHue = isPrimaryTarget
          ? const Color(0xFF38BDF8)
          : const Color(0xFF818CF8);
      strength = isPrimaryTarget ? 0.65 : 0.42;
    } else if (fatigue > 10.0 && (isHeatmapMode || !hasHighlight)) {
      if (fatigue < 45.0) {
        tissueHue = Color.lerp(
          const Color(0xFFFB923C),
          const Color(0xFFEF4444),
          ((fatigue - 10.0) / 35.0).clamp(0.0, 1.0),
        )!;
      } else {
        tissueHue = Color.lerp(
          const Color(0xFFEF4444),
          const Color(0xFFDC2626),
          ((fatigue - 45.0) / 55.0).clamp(0.0, 1.0),
        )!;
      }
      strength = (0.32 + fatigueNorm * 0.56) * relativeIntensity;
    } else if (isPrimaryTarget) {
      tissueHue = Color.lerp(
        const Color(0xFFE11D48),
        const Color(0xFFF97316),
        fatigueNorm,
      )!;
      strength = 0.72 * pulse * relativeIntensity;
    } else if (isSecondaryTarget) {
      tissueHue = const Color(0xFFF97316);
      strength =
          (0.45 * exerciseWeight.clamp(0.4, 1.0)) * pulse * relativeIntensity;
    } else {
      tissueHue = const Color(0xFF14B8A6);
      strength = 0.34 * pulse * relativeIntensity;
    }

    // Pass 1: Tissue chroma shift preserving photographic texture underneath
    final chromaPaint = Paint()
      ..color = tissueHue.withValues(alpha: (0.90 * strength).clamp(0.28, 0.96))
      ..blendMode = BlendMode.color;
    canvas.drawPath(renderPath, chromaPaint);

    // Pass 2: Subsurface oxygenated vascular warmth (soft glow inside muscle contour)
    final subsurfacePaint = Paint()
      ..color = tissueHue.withValues(alpha: (0.34 * strength).clamp(0.10, 0.48))
      ..blendMode = BlendMode.screen;
    canvas.drawPath(renderPath, subsurfacePaint);

    // Pass 3: Volumetric muscle head shading + clipped myofibril striations
    for (final head in renderHeads) {
      final headRect = _safeRect(head.getBounds());
      final double headRelX =
          ((lightCenter.dx - headRect.center.dx) / (headRect.width / 2.0))
              .clamp(-0.45, 0.45);
      final double headRelY =
          ((lightCenter.dy - headRect.center.dy) / (headRect.height / 2.0))
              .clamp(-0.4, 0.4);

      final bellyVolume = Paint()
        ..shader = RadialGradient(
          center: Alignment(headRelX * 0.65 - 0.12, headRelY * 0.4 - 0.18),
          radius: 0.85,
          colors: [
            const Color(0xFFFFF1F2).withValues(alpha: 0.28 * strength),
            tissueHue.withValues(alpha: 0.32 * strength),
            const Color(0xFF450A0A).withValues(alpha: 0.16 * strength),
            Colors.transparent,
          ],
          stops: const [0.0, 0.35, 0.78, 1.0],
        ).createShader(headRect)
        ..blendMode = BlendMode.screen;
      canvas.drawPath(head, bellyVolume);

      // Directional myofibril striations clipped strictly inside the muscle belly
      if (headRect.width > 12 &&
          headRect.height > 14 &&
          (isPrimaryTarget || fatigue >= 35.0)) {
        canvas.save();
        canvas.clipPath(head);
        final fiberPaint = Paint()
          ..color = const Color(0xFFFFE4E6).withValues(alpha: 0.16 * strength)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..blendMode = BlendMode.screen;
        final bool isVertical = headRect.height >= headRect.width * 1.15;
        const int lineCount = 6;
        for (int i = 1; i <= lineCount; i++) {
          final double t = i / (lineCount + 1);
          final fiber = Path();
          if (isVertical) {
            final double x = headRect.left + headRect.width * t;
            final double bow = (t - 0.5) * headRect.width * 0.28;
            fiber.moveTo(x, headRect.top + 3);
            fiber.quadraticBezierTo(
              x + bow,
              headRect.center.dy,
              x,
              headRect.bottom - 3,
            );
          } else {
            final double y = headRect.top + headRect.height * t;
            final double bow = (t - 0.5) * headRect.height * 0.25;
            fiber.moveTo(headRect.left + 3, y);
            fiber.quadraticBezierTo(
              headRect.center.dx,
              y + bow,
              headRect.right - 3,
              y,
            );
          }
          canvas.drawPath(fiber, fiberPaint);
        }
        canvas.restore();
      }
    }

    // Pass 4: Studio fascial ridge specular & cool rim edge
    if (renderApexes != null &&
        (isPrimaryTarget || isSecondaryTarget || fatigue >= 45.0)) {
      for (final apex in renderApexes) {
        final fascialSheen = Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.42 * strength)
          ..blendMode = BlendMode.screen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(apex, fascialSheen);
      }
    }

    if (isPrimaryTarget) {
      final rimOutline = Paint()
        ..color = tissueHue.withValues(alpha: 0.65 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35;
      canvas.drawPath(renderPath, rimOutline);
    }

    // Pass 5: Non-color hatch/stipple pattern + compact tier badge (SC 1.4.1)
    final Rect muscleBounds = renderPath.getBounds();
    if (!muscleBounds.isEmpty) {
      final VisualHatchStyle? hatchStyle;
      final double hatchSpacing;
      final String? tierSymbol;
      if (isPlannedMode && hasHighlight) {
        hatchStyle = VisualHatchStyle.diagonal;
        hatchSpacing = isPrimaryTarget ? 5.5 : 8.0;
        tierSymbol = isPrimaryTarget ? 'P' : 'S';
        drawPatternedPath(
          canvas,
          renderPath,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
          VisualStrokePattern.dashed,
          dashLength: 4.0,
          gapLength: 3.0,
        );
      } else if (isHeatmapMode && fatigue > 10.0) {
        hatchStyle = fatigue >= 60.0
            ? VisualHatchStyle.crossHatch
            : (fatigue >= 35.0
                  ? VisualHatchStyle.diagonal
                  : VisualHatchStyle.stipple);
        hatchSpacing = fatigue >= 60.0 ? 5.5 : 7.0;
        tierSymbol = null;
      } else if (isPrimaryTarget) {
        hatchStyle = VisualHatchStyle.crossHatch;
        hatchSpacing = 6.0;
        tierSymbol = 'P';
      } else if (isSecondaryTarget) {
        hatchStyle = VisualHatchStyle.diagonal;
        hatchSpacing = 6.5;
        tierSymbol = 'S';
      } else if (isStabilizer) {
        hatchStyle = VisualHatchStyle.stipple;
        hatchSpacing = 6.0;
        tierSymbol = 'St';
      } else {
        hatchStyle = null;
        hatchSpacing = 6.0;
        tierSymbol = null;
      }

      if (hatchStyle != null) {
        drawHatchPattern(
          canvas,
          muscleBounds,
          Colors.white.withValues(alpha: 0.34),
          hatchStyle,
          spacing: hatchSpacing,
          strokeWidth: 0.85,
          clipPath: renderPath,
        );
      }
      if (tierSymbol != null &&
          muscleBounds.width >= 22 &&
          muscleBounds.height >= 22) {
        drawLabelPill(
          canvas,
          muscleBounds.center,
          tierSymbol,
          backgroundColor: Colors.black.withValues(alpha: 0.65),
          textColor: Colors.white,
          fontSize: 7.5,
        );
      }
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📐 GEOMETRIC & SYMMETRIC HELPERS
  // ════════════════════════════════════════════════════════════════════════════

  Rect _safeRect(Rect r) {
    return Rect.fromCenter(
      center: r.center,
      width: math.max(6.0, r.width),
      height: math.max(6.0, r.height),
    );
  }

  Path _polygonPath(List<Offset> points) {
    final path = Path();
    if (points.isEmpty) return path;
    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    return path;
  }

  Path _mirrorPath(List<Offset> points, {double axisX = 384.0}) {
    final mirrored = points
        .map((p) => Offset((2 * axisX) - p.dx, p.dy))
        .toList();
    return _polygonPath(mirrored);
  }

  /// High-order spline interpolation for biological fluid fascial reflections
  Path _smoothSplinePath(List<Offset> points) {
    final path = Path();
    if (points.isEmpty) return path;
    if (points.length < 3) {
      path.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      return path;
    }
    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2.0;
      final midY = (p0.dy + p1.dy) / 2.0;
      path.quadraticBezierTo(p0.dx, p0.dy, midX, midY);
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  Path _mirrorSmoothSplinePath(List<Offset> points, {double axisX = 384.0}) {
    final mirrored = points
        .map((p) => Offset((2 * axisX) - p.dx, p.dy))
        .toList();
    return _smoothSplinePath(mirrored);
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🫁 ANTERIOR MUSCLE HEAD IMPLEMENTATIONS
  // ════════════════════════════════════════════════════════════════════════════

  void _drawAnteriorQuadriceps(Canvas canvas) {
    // 1. Overall Left Quad Silhouette
    const leftQuadPoints = [
      Offset(274, 654),
      Offset(266, 694),
      Offset(262, 752),
      Offset(262, 810),
      Offset(266, 864),
      Offset(272, 914),
      Offset(282, 948),
      Offset(288, 960),
      Offset(312, 960), // Above patella
      Offset(338, 954),
      Offset(352, 930), // VMO teardrop
      Offset(360, 895),
      Offset(356, 820),
      Offset(362, 760),
      Offset(372, 720),
      Offset(358, 675),
      Offset(335, 652),
      Offset(302, 648),
    ];
    final leftQuad = _polygonPath(leftQuadPoints);
    final rightQuad = _mirrorPath(leftQuadPoints);

    // 2. Head Bellies: Vastus Lateralis, Rectus Femoris, Vastus Medialis (VMO)
    const leftVLPoints = [
      Offset(274, 654),
      Offset(266, 694),
      Offset(262, 752),
      Offset(262, 810),
      Offset(266, 864),
      Offset(272, 914),
      Offset(282, 948),
      Offset(288, 960),
      Offset(290, 926),
      Offset(292, 860),
      Offset(289, 790),
      Offset(292, 720),
      Offset(298, 662),
      Offset(284, 652),
    ];
    const leftRFPoints = [
      Offset(295, 645),
      Offset(288, 720),
      Offset(285, 790),
      Offset(288, 860),
      Offset(285, 930),
      Offset(312, 960),
      Offset(328, 930),
      Offset(330, 860),
      Offset(326, 790),
      Offset(328, 720),
      Offset(335, 650),
      Offset(315, 645),
    ];
    const leftVMOPoints = [
      Offset(312, 960),
      Offset(328, 930),
      Offset(330, 875),
      Offset(345, 870),
      Offset(364, 895),
      Offset(355, 935),
      Offset(340, 955),
      Offset(312, 960),
    ];
    const leftUpperMedPoints = [
      Offset(335, 650),
      Offset(328, 720),
      Offset(326, 790),
      Offset(330, 875),
      Offset(356, 820),
      Offset(362, 760),
      Offset(375, 720),
      Offset(360, 675),
    ];

    final leftHeads = [
      _polygonPath(leftVLPoints),
      _polygonPath(leftRFPoints),
      _polygonPath(leftVMOPoints),
      _polygonPath(leftUpperMedPoints),
    ];
    final rightHeads = [
      _mirrorPath(leftVLPoints),
      _mirrorPath(leftRFPoints),
      _mirrorPath(leftVMOPoints),
      _mirrorPath(leftUpperMedPoints),
    ];

    // 3. Specular Apex Ridge Crests
    const leftVLApex = [
      Offset(262, 730),
      Offset(260, 800),
      Offset(264, 865),
      Offset(272, 915),
    ];
    const leftRFApex = [
      Offset(305, 690),
      Offset(302, 770),
      Offset(304, 840),
      Offset(302, 910),
    ];
    const leftVMOApex = [Offset(340, 905), Offset(348, 925), Offset(338, 940)];

    final leftApexes = [
      _smoothSplinePath(leftVLApex),
      _smoothSplinePath(leftRFApex),
      _smoothSplinePath(leftVMOApex),
    ];
    final rightApexes = [
      _mirrorSmoothSplinePath(leftVLApex),
      _mirrorSmoothSplinePath(leftRFApex),
      _mirrorSmoothSplinePath(leftVMOApex),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'quadriceps',
      path: leftQuad,
      headPaths: leftHeads,
      apexPaths: leftApexes,
      lightCenter: const Offset(305, 800),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'quadriceps',
      path: rightQuad,
      headPaths: rightHeads,
      apexPaths: rightApexes,
      lightCenter: const Offset(463, 800),
    );
  }

  void _drawAnteriorCoreAndObliques(Canvas canvas) {
    // 1. Overall Rectus Abdominis Boundary
    const absPoints = [
      Offset(384, 435), // Xiphoid process
      Offset(350, 438),
      Offset(325, 460),
      Offset(318, 510),
      Offset(315, 560), // Navel waist level
      Offset(320, 610),
      Offset(340, 660),
      Offset(365, 710), // Pubic crest V-taper
      Offset(384, 715),
    ];
    final fullAbsPoints = <Offset>[
      ...absPoints,
      ...absPoints.reversed.skip(1).map((p) => Offset(768.0 - p.dx, p.dy)),
    ];
    final absPath = _polygonPath(fullAbsPoints);

    // 2. Individual Chiseled Ab Packs (Left & Right 4 pairs)
    const p1Left = [
      Offset(330, 440),
      Offset(378, 440),
      Offset(378, 485),
      Offset(324, 485),
    ];
    const p2Left = [
      Offset(322, 496),
      Offset(378, 496),
      Offset(378, 545),
      Offset(320, 545),
    ];
    const p3Left = [
      Offset(324, 556),
      Offset(378, 556),
      Offset(378, 615),
      Offset(325, 615),
    ];
    const p4Left = [
      Offset(330, 626),
      Offset(378, 626),
      Offset(376, 705),
      Offset(355, 700),
      Offset(338, 650),
    ];

    final abPackHeads = [
      _polygonPath(p1Left),
      _polygonPath(p2Left),
      _polygonPath(p3Left),
      _polygonPath(p4Left),
      _mirrorPath(p1Left),
      _mirrorPath(p2Left),
      _mirrorPath(p3Left),
      _mirrorPath(p4Left),
    ];

    // Ab Apex Gleams
    const p1Apex = [Offset(342, 462), Offset(366, 462)];
    const p2Apex = [Offset(338, 520), Offset(364, 520)];
    const p3Apex = [Offset(340, 585), Offset(364, 585)];
    const p4Apex = [Offset(348, 660), Offset(366, 675)];

    final abApexes = [
      _smoothSplinePath(p1Apex),
      _smoothSplinePath(p2Apex),
      _smoothSplinePath(p3Apex),
      _smoothSplinePath(p4Apex),
      _mirrorSmoothSplinePath(p1Apex),
      _mirrorSmoothSplinePath(p2Apex),
      _mirrorSmoothSplinePath(p3Apex),
      _mirrorSmoothSplinePath(p4Apex),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'core',
      path: absPath,
      headPaths: abPackHeads,
      apexPaths: abApexes,
      lightCenter: const Offset(384, 560),
    );

    // 3. External Obliques & Serratus Anterior
    const leftObliquePoints = [
      Offset(318, 462),
      Offset(292, 468),
      Offset(286, 512),
      Offset(288, 560),
      Offset(292, 608),
      Offset(300, 642),
      Offset(320, 645),
      Offset(320, 600),
      Offset(318, 540),
      Offset(320, 490),
    ];
    final leftOblique = _polygonPath(leftObliquePoints);
    final rightOblique = _mirrorPath(leftObliquePoints);

    const leftObliqueApex = [
      Offset(285, 490),
      Offset(275, 550),
      Offset(285, 610),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'core',
      path: leftOblique,
      apexPaths: [_smoothSplinePath(leftObliqueApex)],
      lightCenter: const Offset(285, 550),
      relativeIntensity: 0.75,
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'core',
      path: rightOblique,
      apexPaths: [_mirrorSmoothSplinePath(leftObliqueApex)],
      lightCenter: const Offset(483, 550),
      relativeIntensity: 0.75,
    );
  }

  void _drawAnteriorPectorals(Canvas canvas) {
    // Left Pectoralis Major
    const leftPecPoints = [
      Offset(384, 275), // Jugular notch
      Offset(345, 275),
      Offset(290, 288), // Clavicular lateral apex
      Offset(280, 335), // Axillary fold insertion into humerus
      Offset(295, 385),
      Offset(335, 420), // Lower sternocostal sweep
      Offset(375, 435), // Xiphoid meeting
      Offset(384, 435), // Sternal midline
    ];
    final leftPec = _polygonPath(leftPecPoints);
    final rightPec = _mirrorPath(leftPecPoints);

    // Clavicular & Sternocostal Heads
    const leftPecClav = [
      Offset(384, 275),
      Offset(345, 275),
      Offset(290, 288),
      Offset(285, 335),
      Offset(345, 340),
      Offset(384, 335),
    ];
    const leftPecStern = [
      Offset(384, 335),
      Offset(345, 340),
      Offset(285, 335),
      Offset(295, 385),
      Offset(335, 420),
      Offset(375, 435),
      Offset(384, 435),
    ];
    final leftPecHeads = [
      _polygonPath(leftPecClav),
      _polygonPath(leftPecStern),
    ];
    final rightPecHeads = [_mirrorPath(leftPecClav), _mirrorPath(leftPecStern)];

    const leftPecApex = [Offset(310, 340), Offset(355, 360), Offset(375, 375)];
    final leftApexes = [_smoothSplinePath(leftPecApex)];
    final rightApexes = [_mirrorSmoothSplinePath(leftPecApex)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'chest',
      path: leftPec,
      headPaths: leftPecHeads,
      apexPaths: leftApexes,
      lightCenter: const Offset(335, 350),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'chest',
      path: rightPec,
      headPaths: rightPecHeads,
      apexPaths: rightApexes,
      lightCenter: const Offset(433, 350),
    );
  }

  void _drawAnteriorDeltoids(Canvas canvas) {
    // Left Anterior & Lateral Deltoid
    const leftDeltoidPoints = [
      Offset(286, 282),
      Offset(246, 276), // Acromial apex
      Offset(216, 304), // Lateral deltoid sweep
      Offset(214, 352),
      Offset(246, 392), // Deltoid tuberosity insertion into humerus
      Offset(274, 358), // Deltopectoral groove
      Offset(284, 308),
    ];
    final leftDeltoid = _polygonPath(leftDeltoidPoints);
    final rightDeltoid = _mirrorPath(leftDeltoidPoints);

    const leftDeltoidApex = [
      Offset(240, 280),
      Offset(228, 320),
      Offset(235, 360),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'shoulders',
      path: leftDeltoid,
      apexPaths: [_smoothSplinePath(leftDeltoidApex)],
      lightCenter: const Offset(245, 320),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'shoulders',
      path: rightDeltoid,
      apexPaths: [_mirrorSmoothSplinePath(leftDeltoidApex)],
      lightCenter: const Offset(523, 320),
    );
  }

  void _drawAnteriorArms(Canvas canvas) {
    // 1. Left Biceps Brachii
    const leftBicepsPoints = [
      Offset(245, 390),
      Offset(205, 395),
      Offset(195, 435),
      Offset(205, 490),
      Offset(230, 515), // Cubital fossa
      Offset(250, 480),
      Offset(255, 420),
    ];
    final leftBiceps = _polygonPath(leftBicepsPoints);
    final rightBiceps = _mirrorPath(leftBicepsPoints);

    const leftBicepsApex = [Offset(222, 420), Offset(218, 465)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: leftBiceps,
      apexPaths: [_smoothSplinePath(leftBicepsApex)],
      lightCenter: const Offset(225, 450),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: rightBiceps,
      apexPaths: [_mirrorSmoothSplinePath(leftBicepsApex)],
      lightCenter: const Offset(543, 450),
    );

    // 2. Left Forearm Flexors & Brachioradialis
    const leftForearmPoints = [
      Offset(230, 515),
      Offset(188, 520),
      Offset(168, 560),
      Offset(155, 615),
      Offset(158, 655),
      Offset(178, 665),
      Offset(198, 635),
      Offset(222, 580),
      Offset(235, 535),
    ];
    final leftForearm = _polygonPath(leftForearmPoints);
    final rightForearm = _mirrorPath(leftForearmPoints);

    const leftForearmApex = [Offset(185, 550), Offset(175, 610)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: leftForearm,
      apexPaths: [_smoothSplinePath(leftForearmApex)],
      lightCenter: const Offset(190, 590),
      relativeIntensity: 0.85,
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: rightForearm,
      apexPaths: [_mirrorSmoothSplinePath(leftForearmApex)],
      lightCenter: const Offset(578, 590),
      relativeIntensity: 0.85,
    );
  }

  void _drawAnteriorLowerLegs(Canvas canvas) {
    // Left Shin (Tibialis Anterior & lateral calf flare)
    const leftShinPoints = [
      Offset(275, 1025), // Below patella
      Offset(264, 1060), // Tibialis anterior lateral sweep
      Offset(270, 1120),
      Offset(280, 1180),
      Offset(295, 1240),
      Offset(320, 1245),
      Offset(325, 1180),
      Offset(335, 1120),
      Offset(338, 1060),
      Offset(320, 1025),
    ];
    final leftShin = _polygonPath(leftShinPoints);
    final rightShin = _mirrorPath(leftShinPoints);

    const leftShinApex = [
      Offset(285, 1065),
      Offset(290, 1140),
      Offset(305, 1210),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'calves',
      path: leftShin,
      apexPaths: [_smoothSplinePath(leftShinApex)],
      lightCenter: const Offset(295, 1120),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'calves',
      path: rightShin,
      apexPaths: [_mirrorSmoothSplinePath(leftShinApex)],
      lightCenter: const Offset(473, 1120),
    );
  }

  void _drawAnteriorNeckSCM(Canvas canvas) {
    // SCM & Anterior Trapezius Collar
    const neckPoints = [
      Offset(384, 195),
      Offset(355, 195),
      Offset(340, 220),
      Offset(335, 260),
      Offset(384, 275),
    ];
    final fullNeckPoints = <Offset>[
      ...neckPoints,
      ...neckPoints.reversed.skip(1).map((p) => Offset(768.0 - p.dx, p.dy)),
    ];
    final neck = _polygonPath(fullNeckPoints);

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'neck',
      path: neck,
      lightCenter: const Offset(384, 235),
    );
  }

  void _drawAnteriorGroinAndAdductors(Canvas canvas) {
    // Left Adductor Group (Adductor Longus, Gracilis)
    const leftAdductorPoints = [
      Offset(360, 680),
      Offset(375, 720),
      Offset(362, 760),
      Offset(356, 820),
      Offset(365, 840),
      Offset(375, 800),
      Offset(380, 740),
      Offset(384, 720),
    ];
    final leftAdductor = _polygonPath(leftAdductorPoints);
    final rightAdductor = _mirrorPath(leftAdductorPoints);

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'adductors',
      path: leftAdductor,
      lightCenter: const Offset(370, 760),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'adductors',
      path: rightAdductor,
      lightCenter: const Offset(398, 760),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🏃 POSTERIOR MUSCLE HEAD IMPLEMENTATIONS
  // ════════════════════════════════════════════════════════════════════════════

  void _drawPosteriorTrapezius(Canvas canvas) {
    // Trapezius Diamond (Pars Descendens, Transversa, Ascendens)
    const trapsPoints = [
      Offset(384, 145), // Occiput
      Offset(360, 180),
      Offset(330, 230), // Shoulder collar ridge
      Offset(290, 255), // Acromial insertion
      Offset(320, 275), // Scapular spine
      Offset(360, 340), // Thoracic spine convergence
      Offset(384, 380), // T12 apex
    ];
    final fullTrapsPoints = <Offset>[
      ...trapsPoints,
      ...trapsPoints.reversed.skip(1).map((p) => Offset(768.0 - p.dx, p.dy)),
    ];
    final traps = _polygonPath(fullTrapsPoints);

    const trapsApex = [Offset(345, 230), Offset(365, 280), Offset(378, 330)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'neck',
      path: traps,
      apexPaths: [
        _smoothSplinePath(trapsApex),
        _mirrorSmoothSplinePath(trapsApex),
      ],
      lightCenter: const Offset(384, 250),
    );
  }

  void _drawPosteriorShouldersAndScapula(Canvas canvas) {
    // Left Posterior Deltoid & Infraspinatus
    const leftPostDeltoidPoints = [
      Offset(288, 268),
      Offset(248, 266),
      Offset(218, 294),
      Offset(216, 342),
      Offset(248, 378),
      Offset(276, 348),
      Offset(286, 304),
    ];
    final leftDeltoid = _polygonPath(leftPostDeltoidPoints);
    final rightDeltoid = _mirrorPath(leftPostDeltoidPoints);

    const leftDeltoidApex = [
      Offset(250, 290),
      Offset(235, 330),
      Offset(245, 365),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'shoulders',
      path: leftDeltoid,
      apexPaths: [_smoothSplinePath(leftDeltoidApex)],
      lightCenter: const Offset(245, 310),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'shoulders',
      path: rightDeltoid,
      apexPaths: [_mirrorSmoothSplinePath(leftDeltoidApex)],
      lightCenter: const Offset(523, 310),
    );
  }

  void _drawPosteriorTriceps(Canvas canvas) {
    // 1. Left Triceps Brachii (Long & Lateral Heads, Horseshoe aponeurosis)
    const leftTricepsPoints = [
      Offset(245, 375),
      Offset(205, 385),
      Offset(192, 430),
      Offset(205, 485),
      Offset(228, 510), // Olecranon (elbow)
      Offset(250, 475),
      Offset(258, 415),
    ];
    final leftTriceps = _polygonPath(leftTricepsPoints);
    final rightTriceps = _mirrorPath(leftTricepsPoints);

    // Lateral & Long heads
    const leftTricepsApex = [Offset(215, 420), Offset(230, 470)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: leftTriceps,
      apexPaths: [_smoothSplinePath(leftTricepsApex)],
      lightCenter: const Offset(225, 440),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: rightTriceps,
      apexPaths: [_mirrorSmoothSplinePath(leftTricepsApex)],
      lightCenter: const Offset(543, 440),
    );

    // 2. Left Forearm Extensors
    const leftPostForearmPoints = [
      Offset(228, 510),
      Offset(185, 520),
      Offset(165, 565),
      Offset(155, 620),
      Offset(160, 660),
      Offset(180, 665),
      Offset(200, 630),
      Offset(225, 575),
    ];
    final leftForearm = _polygonPath(leftPostForearmPoints);
    final rightForearm = _mirrorPath(leftPostForearmPoints);

    const leftForearmApex = [Offset(185, 560), Offset(175, 620)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: leftForearm,
      apexPaths: [_smoothSplinePath(leftForearmApex)],
      lightCenter: const Offset(190, 590),
      relativeIntensity: 0.85,
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'arms',
      path: rightForearm,
      apexPaths: [_mirrorSmoothSplinePath(leftForearmApex)],
      lightCenter: const Offset(578, 590),
      relativeIntensity: 0.85,
    );
  }

  void _drawPosteriorLatsAndSpine(Canvas canvas) {
    // Left Latissimus Dorsi & Rhomboid sweeps
    const leftLatPoints = [
      Offset(384, 380),
      Offset(355, 360),
      Offset(315, 365), // Below scapula
      Offset(270, 395), // Posterior axillary fold
      Offset(265, 460), // Lat wing flank
      Offset(272, 530),
      Offset(290, 590),
      Offset(320, 630), // Meeting iliac crest
      Offset(384, 635), // Thoracolumbar aponeurosis
    ];
    final leftLat = _polygonPath(leftLatPoints);
    final rightLat = _mirrorPath(leftLatPoints);

    const leftLatApex = [Offset(300, 430), Offset(285, 490), Offset(310, 560)];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'back',
      path: leftLat,
      apexPaths: [_smoothSplinePath(leftLatApex)],
      lightCenter: const Offset(325, 480),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'back',
      path: rightLat,
      apexPaths: [_mirrorSmoothSplinePath(leftLatApex)],
      lightCenter: const Offset(443, 480),
    );
  }

  void _drawPosteriorGluteals(Canvas canvas) {
    // Left Gluteus Maximus & Medius (Iliac crest to gluteal fold)
    const leftGlutePoints = [
      Offset(384, 635),
      Offset(320, 630), // Iliac crest
      Offset(275, 645),
      Offset(255, 680), // Gluteus medius sweep
      Offset(255, 730), // Greater trochanter flare
      Offset(275, 770), // Gluteal fold outer
      Offset(320, 785), // Gluteal fold mid
      Offset(365, 780), // Infragluteal crease
      Offset(384, 765), // Intergluteal cleft
    ];
    final leftGlute = _polygonPath(leftGlutePoints);
    final rightGlute = _mirrorPath(leftGlutePoints);

    // Gluteus Maximus lower & Medius upper bellies
    const leftGluteMax = [
      Offset(384, 680),
      Offset(330, 660),
      Offset(275, 680),
      Offset(255, 730),
      Offset(275, 770),
      Offset(320, 785),
      Offset(365, 780),
      Offset(384, 765),
    ];
    const leftGluteMed = [
      Offset(384, 635),
      Offset(320, 630),
      Offset(275, 645),
      Offset(255, 680),
      Offset(330, 660),
      Offset(384, 680),
    ];
    final leftGluteHeads = [
      _polygonPath(leftGluteMax),
      _polygonPath(leftGluteMed),
    ];
    final rightGluteHeads = [
      _mirrorPath(leftGluteMax),
      _mirrorPath(leftGluteMed),
    ];

    // Biological fiber crests radiating obliquely down and laterally
    const leftGluteMaxApex = [
      Offset(362, 680),
      Offset(332, 720),
      Offset(290, 750),
    ];
    const leftGluteMedApex = [
      Offset(335, 645),
      Offset(298, 665),
      Offset(270, 700),
    ];
    final leftApexes = [
      _smoothSplinePath(leftGluteMaxApex),
      _smoothSplinePath(leftGluteMedApex),
    ];
    final rightApexes = [
      _mirrorSmoothSplinePath(leftGluteMaxApex),
      _mirrorSmoothSplinePath(leftGluteMedApex),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'glutes',
      path: leftGlute,
      headPaths: leftGluteHeads,
      apexPaths: leftApexes,
      lightCenter: const Offset(315, 710),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'glutes',
      path: rightGlute,
      headPaths: rightGluteHeads,
      apexPaths: rightApexes,
      lightCenter: const Offset(453, 710),
    );
  }

  void _drawPosteriorHamstrings(Canvas canvas) {
    // Left Hamstrings (Biceps Femoris lateral, Semitendinosus medial)
    const leftHamstringPoints = [
      Offset(275, 770), // Gluteal fold
      Offset(260, 810), // Lateral sweep (biceps femoris)
      Offset(254, 865),
      Offset(260, 920),
      Offset(274, 965), // Lateral popliteal tendon
      Offset(305, 985), // Popliteal fossa upper border
      Offset(340, 970), // Medial semitendinosus tendon
      Offset(355, 930),
      Offset(365, 870),
      Offset(368, 815),
      Offset(365, 780),
      Offset(320, 785),
    ];
    final leftHamstring = _polygonPath(leftHamstringPoints);
    final rightHamstring = _mirrorPath(leftHamstringPoints);

    // Lateral & Medial Cords
    const leftLateralCord = [
      Offset(275, 770),
      Offset(260, 810),
      Offset(254, 865),
      Offset(260, 920),
      Offset(274, 965),
      Offset(300, 965),
      Offset(305, 890),
      Offset(310, 810),
      Offset(305, 785),
    ];
    const leftMedialCord = [
      Offset(305, 785),
      Offset(310, 810),
      Offset(305, 890),
      Offset(300, 965),
      Offset(340, 970),
      Offset(355, 930),
      Offset(365, 870),
      Offset(368, 815),
      Offset(365, 780),
      Offset(320, 785),
    ];
    final leftHamHeads = [
      _polygonPath(leftLateralCord),
      _polygonPath(leftMedialCord),
    ];
    final rightHamHeads = [
      _mirrorPath(leftLateralCord),
      _mirrorPath(leftMedialCord),
    ];

    // Twin cords: lateral (biceps femoris) & medial (semitendinosus)
    const leftLateralHamApex = [
      Offset(280, 825),
      Offset(272, 885),
      Offset(282, 935),
    ];
    const leftMedialHamApex = [
      Offset(336, 825),
      Offset(340, 885),
      Offset(332, 940),
    ];
    final leftApexes = [
      _smoothSplinePath(leftLateralHamApex),
      _smoothSplinePath(leftMedialHamApex),
    ];
    final rightApexes = [
      _mirrorSmoothSplinePath(leftLateralHamApex),
      _mirrorSmoothSplinePath(leftMedialHamApex),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'hamstrings',
      path: leftHamstring,
      headPaths: leftHamHeads,
      apexPaths: leftApexes,
      lightCenter: const Offset(310, 875),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'hamstrings',
      path: rightHamstring,
      headPaths: rightHamHeads,
      apexPaths: rightApexes,
      lightCenter: const Offset(458, 875),
    );
  }

  void _drawPosteriorCalves(Canvas canvas) {
    // Left Calves (Gastrocnemius medial & lateral heads, soleus to Achilles)
    const leftPostCalfPoints = [
      Offset(278, 1018), // Lateral condyle
      Offset(270, 1058), // Lateral gastrocnemius belly flare
      Offset(272, 1115),
      Offset(284, 1165), // Gastrocnemius lower border
      Offset(292, 1220), // Soleus / Achilles lateral border
      Offset(312, 1255),
      Offset(322, 1218), // Achilles medial border
      Offset(330, 1165), // Medial gastrocnemius lower border
      Offset(338, 1115), // Medial gastrocnemius belly flare
      Offset(336, 1058),
      Offset(324, 1018), // Medial condyle
      Offset(300, 1026), // Popliteal fossa lower
    ];
    final leftCalf = _polygonPath(leftPostCalfPoints);
    final rightCalf = _mirrorPath(leftPostCalfPoints);

    // Medial & Lateral Teardrops
    const leftLatTeardrop = [
      Offset(300, 1026),
      Offset(278, 1018),
      Offset(270, 1058),
      Offset(272, 1115),
      Offset(284, 1150),
      Offset(305, 1150),
    ];
    const leftMedTeardrop = [
      Offset(305, 1026),
      Offset(324, 1018),
      Offset(336, 1058),
      Offset(338, 1115),
      Offset(330, 1165),
      Offset(310, 1170),
    ];
    final leftCalfHeads = [
      _polygonPath(leftLatTeardrop),
      _polygonPath(leftMedTeardrop),
    ];
    final rightCalfHeads = [
      _mirrorPath(leftLatTeardrop),
      _mirrorPath(leftMedTeardrop),
    ];

    // Dual apex crests for both lateral & medial gastrocnemius teardrops
    const leftLatCalfApex = [Offset(278, 1065), Offset(280, 1110)];
    const leftMedCalfApex = [Offset(336, 1065), Offset(338, 1120)];
    final leftApexes = [
      _smoothSplinePath(leftLatCalfApex),
      _smoothSplinePath(leftMedCalfApex),
    ];
    final rightApexes = [
      _mirrorSmoothSplinePath(leftLatCalfApex),
      _mirrorSmoothSplinePath(leftMedCalfApex),
    ];

    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'calves',
      path: leftCalf,
      headPaths: leftCalfHeads,
      apexPaths: leftApexes,
      lightCenter: const Offset(308, 1110),
    );
    _renderAnatomicalMuscle(
      canvas: canvas,
      muscleKey: 'calves',
      path: rightCalf,
      headPaths: rightCalfHeads,
      apexPaths: rightApexes,
      lightCenter: const Offset(460, 1110),
    );
  }

  bool shouldReclipReveal(RealisticMuscleModelPainter oldDelegate) {
    return oldDelegate.viewSide != viewSide ||
        oldDelegate.selectedMuscleKey != selectedMuscleKey ||
        !mapEquals(oldDelegate.muscleFatigue, muscleFatigue) ||
        oldDelegate.isMale != isMale ||
        !mapEquals(
          oldDelegate.activeExerciseInfluence,
          activeExerciseInfluence,
        ) ||
        !mapEquals(oldDelegate.workoutLoadLevels, workoutLoadLevels) ||
        oldDelegate.isPlannedMode != isPlannedMode ||
        oldDelegate.visualStyle != visualStyle;
  }

  @override
  bool shouldRepaint(covariant RealisticMuscleModelPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.isHighlightOnly != isHighlightOnly ||
        oldDelegate.showMuscleDots != showMuscleDots ||
        shouldReclipReveal(oldDelegate);
  }

  /// Returns the union path of all currently active/used/selected/fatigued muscles
  /// scaled to [size] identically to [paint], for clipping the full-color écorché reveal.
  Path buildActiveRevealPath(Size size) {
    const double plateWidth = 768.0;
    const double plateHeight = 1376.0;
    const double imgAspect = plateWidth / plateHeight;

    final double imgHeight = size.height;
    final double imgWidth = imgHeight * imgAspect;
    final double imgLeft = (size.width - imgWidth) / 2.0;

    final collected = Path();
    final recorder = PictureRecorder();
    final dummyCanvas = Canvas(recorder);
    _revealCollector = collected;
    try {
      if (viewSide == MuscleViewSide.anterior) {
        _paintAnterior(dummyCanvas);
      } else {
        _paintPosterior(dummyCanvas);
      }
    } finally {
      _revealCollector = null;
      recorder.endRecording().dispose();
    }

    final matrix = Matrix4.identity()
      ..translateByDouble(imgLeft, 0.0, 0.0, 1.0)
      ..scaleByDouble(imgWidth / plateWidth, imgHeight / plateHeight, 1.0, 1.0);
    return collected.transform(matrix.storage);
  }

  /// Calculates which muscle zone was tapped based on image-relative coordinates.
  static String? detectTappedMuscle(
    Offset localPos,
    Size widgetSize,
    MuscleViewSide side,
  ) {
    const double plateWidth = 768.0;
    const double plateHeight = 1376.0;
    final double imgAspect = plateWidth / plateHeight;

    final double imgHeight = widgetSize.height;
    final double imgWidth = imgHeight * imgAspect;
    final double imgLeft = (widgetSize.width - imgWidth) / 2.0;

    if (localPos.dx < imgLeft || localPos.dx > imgLeft + imgWidth) {
      return null;
    }

    final double normX = (localPos.dx - imgLeft) / imgWidth;
    final double normY = localPos.dy / imgHeight;
    final double absCenterX = (normX - 0.5).abs();

    if (side == MuscleViewSide.anterior) {
      if (normY < 0.19) {
        return 'neck';
      } else if (normY >= 0.19 && normY < 0.30 && absCenterX > 0.14) {
        return 'shoulders';
      } else if (normY >= 0.19 && normY < 0.32 && absCenterX <= 0.14) {
        return 'chest';
      } else if (normY >= 0.30 && normY < 0.50 && absCenterX > 0.18) {
        return 'arms';
      } else if (normY >= 0.31 && normY < 0.48 && absCenterX <= 0.18) {
        return 'core';
      } else if (normY >= 0.48 && normY < 0.72) {
        return 'quadriceps';
      } else if (normY >= 0.72) {
        return 'calves';
      }
    } else {
      if (normY < 0.18) {
        return 'neck';
      } else if (normY >= 0.18 && normY < 0.28 && absCenterX > 0.14) {
        return 'shoulders';
      } else if (normY >= 0.28 && normY < 0.50 && absCenterX > 0.18) {
        return 'arms';
      } else if (normY >= 0.18 && normY < 0.47 && absCenterX <= 0.18) {
        return 'back';
      } else if (normY >= 0.46 && normY < 0.58) {
        return 'glutes';
      } else if (normY >= 0.56 && normY < 0.73) {
        return 'hamstrings';
      } else if (normY >= 0.73) {
        return 'calves';
      }
    }
    return null;
  }
}

/// Clips the full-color photorealistic écorché layer strictly to active/used muscle paths.
class ActiveMuscleRevealClipper extends CustomClipper<Path> {
  final RealisticMuscleModelPainter painter;

  const ActiveMuscleRevealClipper({required this.painter});

  @override
  Path getClip(Size size) => painter.buildActiveRevealPath(size);

  @override
  bool shouldReclip(covariant ActiveMuscleRevealClipper oldClipper) {
    return painter.shouldReclipReveal(oldClipper.painter);
  }
}
