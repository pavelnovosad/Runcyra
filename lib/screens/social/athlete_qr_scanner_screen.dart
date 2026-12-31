import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models/social/athlete_connection_models.dart';
import '../../services/haptic_service.dart';
import '../../services/social/athlete_connection_service.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';

/// Minimalist Apple-style QR scanner for instant trackside athlete connection.
class AthleteQrScannerScreen extends StatefulWidget {
  final String currentUserId;

  const AthleteQrScannerScreen({super.key, required this.currentUserId});

  @override
  State<AthleteQrScannerScreen> createState() => _AthleteQrScannerScreenState();
}

class _AthleteQrScannerScreenState extends State<AthleteQrScannerScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _scannerController;
  late final AnimationController _laserController;

  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      returnImage: false,
    );
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context) || _isProcessing) {
      _laserController.stop();
    } else if (!_laserController.isAnimating) {
      _laserController.repeat(reverse: true);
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
    _laserController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _handleBarcodeDetected(BarcodeCapture capture) async {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;
      if (rawValue != null && rawValue.isNotEmpty) {
        setState(() => _isProcessing = true);
        _laserController.stop();
        HapticFeedback.mediumImpact();

        final connected = await AthleteConnectionService.instance.connectViaQr(
          widget.currentUserId,
          rawValue,
        );

        if (!mounted) return;

        if (connected != null) {
          _showConnectedSheet(connected);
        } else {
          // Invalid or own QR code
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Invalid or own athlete code.'.tr(context)),
              duration: const Duration(days: 1),
              showCloseIcon: true,
            ),
          );
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              setState(() => _isProcessing = false);
              if (!AppMotion.shouldPauseContinuous(context)) {
                _laserController.repeat(reverse: true);
              }
            }
          });
        }
        break;
      }
    }
  }

  void _showConnectedSheet(AthleteProfileSummary athlete) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: athlete.name.trim().isNotEmpty
          ? '${'Athlete connected'.tr(context)}: ${athlete.name}'
          : 'Athlete connected'.tr(context),
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
            decoration: BoxDecoration(
              color: const Color(0xFA0C0D10),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF34D399).withValues(alpha: 0.15),
                      border: Border.all(
                        color: const Color(0xFF34D399),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 32,
                      color: Color(0xFF34D399),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Spojeno s: ${athlete.name} ✓',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    athlete.club != null
                        ? '${athlete.handle} • ${athlete.club}'
                        : athlete.handle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You can now follow each other\'s live workouts on track and road.'
                        .tr(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 48,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop(athlete);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5A36),
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFFF5A36),
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(
                          const Color(0xFFFF5A36),
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ).withDualContrastFocus(),
                      child: const Text(
                        'Hotovo',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanBoxSize = size.width * 0.72;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Fullscreen Camera Preview
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcodeDetected,
          ),

          // 2. Translucent Cutout Overlay
          ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: size,
                painter: _ScannerOverlayPainter(scanBoxSize: scanBoxSize),
              ),
            ),
          ),

          // 3. Animated Scanning Laser Line (GPU-composited via Transform)
          Center(
            child: RepaintBoundary(
              child: SizedBox(
                width: scanBoxSize - 16,
                height: scanBoxSize - 16,
                child: AnimatedBuilder(
                  animation: _laserController,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      height: 2.0,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5A36),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFFF5A36,
                            ).withValues(alpha: 0.8),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(
                        0,
                        _laserController.value * (scanBoxSize - 20),
                      ),
                      child: child,
                    );
                  },
                ),
              ),
            ),
          ),

          // 4. Top Action Bar: Close & Flash Toggle
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircleButton(
                  icon: Icons.close_rounded,
                  semanticLabel: 'Back'.tr(context),
                  onTap: () => Navigator.of(context).pop(),
                ),
                Semantics(
                  header: true,
                  headingLevel: 1,
                  child: Text(
                    'Scan athlete code'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _scannerController,
                  builder: (context, state, _) {
                    final isTorchOn = state.torchState == TorchState.on;
                    return _buildCircleButton(
                      icon: isTorchOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      iconColor: isTorchOn
                          ? const Color(0xFFFFD60A)
                          : Colors.white,
                      semanticLabel: 'Toggle flashlight'.tr(context),
                      toggled: isTorchOn,
                      onTap: () => _scannerController.toggleTorch(),
                    );
                  },
                ),
              ],
            ),
          ),

          // 5. Bottom Instructions Pill
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 36,
            left: 40,
            right: 40,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE80C0D10),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Point the camera at a QR code in the Runcyra app'.tr(
                      context,
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    Color iconColor = Colors.white,
    String? semanticLabel,
    bool? toggled,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      semanticLabel: semanticLabel,
      toggled: toggled,
      onTap: () {
        HapticService.selection();
        onTap();
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xE80C0D10),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1,
            ),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  final double scanBoxSize;

  _ScannerOverlayPainter({required this.scanBoxSize});

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCenter(
      center: center,
      width: scanBoxSize,
      height: scanBoxSize,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(24));

    // Draw dark background with cut-out hole
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, backgroundPaint);

    // Draw frosted border around reticle
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rrect, borderPaint);

    // Draw prominent neon corner brackets
    final cornerPaint = Paint()
      ..color = const Color(0xFFFF5A36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    const cornerLength = 28.0;

    // Top-Left
    canvas.drawLine(
      Offset(rect.left, rect.top + cornerLength),
      Offset(rect.left, rect.top + 16),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left + 16, rect.top),
      Offset(rect.left + cornerLength, rect.top),
      cornerPaint,
    );

    // Top-Right
    canvas.drawLine(
      Offset(rect.right - cornerLength, rect.top),
      Offset(rect.right - 16, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top + 16),
      Offset(rect.right, rect.top + cornerLength),
      cornerPaint,
    );

    // Bottom-Left
    canvas.drawLine(
      Offset(rect.left, rect.bottom - cornerLength),
      Offset(rect.left, rect.bottom - 16),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left + 16, rect.bottom),
      Offset(rect.left + cornerLength, rect.bottom),
      cornerPaint,
    );

    // Bottom-Right
    canvas.drawLine(
      Offset(rect.right - cornerLength, rect.bottom),
      Offset(rect.right - 16, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom - 16),
      Offset(rect.right, rect.bottom - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.scanBoxSize != scanBoxSize;
}
