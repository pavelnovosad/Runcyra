import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/gene_locus.dart';

/// The lab's 3D chromatid deck.
///
/// Owns the embedded model viewer and the JavaScript bridge that drives it, so
/// the lab screen only has to say whether a splice is running. Where no webview
/// implementation is registered — desktop, tests — it falls back to a painted
/// helix instead of throwing during build.
class DnaHelixDeck extends StatefulWidget {
  const DnaHelixDeck({
    super.key,
    required this.height,
    required this.isSplicing,
    required this.progress,
    required this.spin,
    required this.accent,
  });

  final double height;
  final bool isSplicing;

  /// 0..1 splice progress, mirrored into the 3D scene.
  final ValueListenable<double> progress;

  /// Continuous rotation driver for the painted fallback.
  final Animation<double> spin;
  final Color accent;

  @override
  State<DnaHelixDeck> createState() => _DnaHelixDeckState();
}

class _DnaHelixDeckState extends State<DnaHelixDeck> {
  WebViewController? _webViewController;
  bool _isModelLoaded = false;

  bool get _supportsEmbeddedModels {
    if (WebViewPlatform.instance == null) return false;
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_pushProgress);
  }

  @override
  void didUpdateWidget(covariant DnaHelixDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      oldWidget.progress.removeListener(_pushProgress);
      widget.progress.addListener(_pushProgress);
    }
    if (oldWidget.isSplicing != widget.isSplicing) _pushState();
  }

  @override
  void dispose() {
    widget.progress.removeListener(_pushProgress);
    _webViewController = null;
    super.dispose();
  }

  void _pushProgress() {
    final WebViewController? controller = _webViewController;
    if (controller == null || !_isModelLoaded) return;
    controller.runJavaScript(
      'window.spliceProgress = ${widget.progress.value};',
    );
  }

  void _pushState() {
    final WebViewController? controller = _webViewController;
    if (controller == null || !_isModelLoaded) return;
    controller.runJavaScript(
      'window.isSplicing = ${widget.isSplicing}; '
      'window.spliceProgress = ${widget.progress.value};',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.biotech_outlined,
                size: 13,
                color: GeneLocusData.cyan,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'CHROMATIDOVÝ DECK',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.isSplicing ? 'MUTACE PROBÍHÁ' : 'DATA STABILNÍ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: widget.isSplicing
                        ? widget.accent
                        : const Color(0xFF8A9BB5),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: widget.height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: _buildViewer(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewer() {
    if (_isModelLoaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pushState());
    }

    if (!_supportsEmbeddedModels) {
      return ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: widget.spin,
            builder: (BuildContext context, Widget? child) => CustomPaint(
              size: Size.infinite,
              painter: HelixPainter(
                animation: widget.spin.value,
                isSplicing: widget.isSplicing,
                c1: GeneLocusData.cyan,
                c2: GeneLocusData.purple,
                c3: GeneLocusData.pink,
              ),
            ),
          ),
        ),
      );
    }

    return ModelViewer(
      key: const ValueKey<String>('dna_helix_3d_viewer'),
      src: 'assets/models/dna_helix.glb',
      alt: '3D DNA helix',
      ar: false,
      autoRotate: false,
      cameraControls: true,
      backgroundColor: Colors.transparent,
      shadowIntensity: 0,
      exposure: 1.1,
      cameraOrbit: '0deg 78deg 120%',
      fieldOfView: '32deg',
      relatedJs: """
        (function() {
          window.isSplicing = false;
          window.spliceProgress = 0.0;

          const viewer = document.querySelector('model-viewer');

          function animate(time) {
            requestAnimationFrame(animate);
            if (!viewer || !viewer.model) return;

            let scene = null;
            for (const sym of Object.getOwnPropertySymbols(viewer)) {
              const val = viewer[sym];
              if (val && (val.type === 'Scene' || val.isScene)) {
                scene = val;
                break;
              }
            }

            if (scene) {
              const model = scene.children[0];
              if (model) {
                // The helix winds up while a splice runs, then settles back.
                const speed = window.isSplicing ? 0.0018 : 0.0004;
                model.rotation.y = time * speed;
              }
            }

            if (viewer.model.materials) {
              const pulse = (Math.sin(time * 0.006) + 1.0) * 0.5;
              const heat = window.isSplicing ? (0.35 + 0.65 * pulse) : 0.12;
              for (const mat of viewer.model.materials) {
                if (mat.setEmissiveFactor) {
                  mat.setEmissiveFactor([heat * 0.0, heat * 1.0, heat * 0.8]);
                }
              }
            }
          }

          viewer.addEventListener('load', () => {
            if (window.FlutterModelViewer) {
              window.FlutterModelViewer.postMessage('loaded');
            }
          });

          requestAnimationFrame(animate);
        })();
      """,
      javascriptChannels: <JavascriptChannel>{
        JavascriptChannel(
          'FlutterModelViewer',
          onMessageReceived: (JavaScriptMessage message) {
            if (message.message != 'loaded' || !mounted) return;
            setState(() => _isModelLoaded = true);
            _pushState();
          },
        ),
      },
      onWebViewCreated: (WebViewController controller) {
        _webViewController = controller;
      },
    );
  }
}

/// Painted DNA helix used wherever the embedded 3D viewer is unavailable.
class HelixPainter extends CustomPainter {
  HelixPainter({
    required this.animation,
    required this.isSplicing,
    required this.c1,
    required this.c2,
    required this.c3,
  });

  final double animation;
  final bool isSplicing;
  final Color c1;
  final Color c2;
  final Color c3;

  @override
  void paint(Canvas canvas, Size size) {
    final double centreX = size.width / 2;
    final double amplitude = size.width * 0.22;
    const int rungs = 26;
    final double phase = animation * 2 * math.pi;
    final double heat = isSplicing ? 1.0 : 0.45;

    final List<Offset> left = <Offset>[];
    final List<Offset> right = <Offset>[];

    for (int i = 0; i <= rungs; i++) {
      final double t = i / rungs;
      final double y = t * size.height;
      final double angle = phase + t * 4 * math.pi;
      left.add(Offset(centreX + math.sin(angle) * amplitude, y));
      right.add(Offset(centreX + math.sin(angle + math.pi) * amplitude, y));
    }

    // Base pairs first so the backbones read on top of them.
    for (int i = 0; i <= rungs; i++) {
      final double depth = (math.cos(phase + i / rungs * 4 * math.pi) + 1) / 2;
      final Color rung = Color.lerp(c2, c3, depth)!;
      canvas.drawLine(
        left[i],
        right[i],
        Paint()
          ..strokeWidth = 1.4 + 1.6 * depth
          ..strokeCap = StrokeCap.round
          ..color = rung.withValues(alpha: (0.18 + 0.55 * depth) * heat),
      );
    }

    void backbone(List<Offset> points, Color color) {
      final Path path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final Offset p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.16 * heat),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }

    backbone(left, c1);
    backbone(right, c2);

    // Nucleotide nodes riding the backbones.
    for (int i = 0; i <= rungs; i += 2) {
      final double depth = (math.cos(phase + i / rungs * 4 * math.pi) + 1) / 2;
      canvas.drawCircle(
        left[i],
        2 + 2 * depth,
        Paint()..color = c1.withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        right[i],
        2 + 2 * (1 - depth),
        Paint()..color = c2.withValues(alpha: 0.85),
      );
    }

    if (isSplicing) {
      // A polymerase head travelling down the strand during a splice.
      final double headY = (animation % 1.0) * size.height;
      canvas.drawCircle(
        Offset(centreX, headY),
        18,
        Paint()..color = c3.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        Offset(centreX, headY),
        11,
        Paint()..color = c3.withValues(alpha: 0.30),
      );
      canvas.drawCircle(
        Offset(centreX, headY),
        4,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant HelixPainter old) =>
      old.animation != animation || old.isSplicing != isSplicing;
}
