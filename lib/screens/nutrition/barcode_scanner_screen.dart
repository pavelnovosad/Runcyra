import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/nutrition_models.dart';
import '../../services/nutrition/food_api_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra.dart';

class BarcodeScannerScreen extends StatefulWidget {
  final NutritionCategory? category;

  const BarcodeScannerScreen({super.key, this.category});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Color _accent = Color(0xFF34D399);
  static const double _frame = 260;

  FoodApiService? _apiService;
  late final MobileScannerController _scannerController;
  late final AnimationController _scanController;
  bool _isScanning = true;
  bool _isProcessing = false;
  bool _torchEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scannerController = MobileScannerController(
      facing: CameraFacing.back,
      torchEnabled: false,
    );
    _initService();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_scanController.isAnimating) {
        _scanController.repeat(reverse: true);
      }
    } else {
      if (_scanController.isAnimating) {
        _scanController.stop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scannerController.dispose();
    _scanController.dispose();
    super.dispose();
  }

  Future<FoodApiService> _ensureApiService() async {
    if (_apiService != null) return _apiService!;
    final prefs = await SharedPreferences.getInstance();
    _apiService = FoodApiService(prefs);
    return _apiService!;
  }

  Future<void> _initService() async {
    await _ensureApiService();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (!_isScanning || _isProcessing) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null) return;

    // Reject non-numeric barcodes — prevents QR code injection attacks where
    // a malicious QR could encode a path traversal or injection payload.
    if (!FoodApiService.isValidBarcode(code)) {
      setState(() {
        _isScanning = true;
      });
      return;
    }

    await _lookupBarcode(code);
  }

  Future<void> _lookupBarcode(String code) async {
    setState(() {
      _isProcessing = true;
      _isScanning = false;
    });

    final apiService = await _ensureApiService();
    final food = await apiService.getFoodByBarcode(code);

    if (food != null) {
      if (mounted) Navigator.pop(context, food);
    } else {
      await _handleUnknownBarcode(code, apiService);
    }
  }

  Future<void> _promptManualBarcode() async {
    final controller = TextEditingController();
    String? errorText;

    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Zadat čárový kód ručně'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Např. 8594001234567',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Zrušit'),
            ),
            ElevatedButton(
              onPressed: () {
                final candidate = controller.text.trim();
                if (!FoodApiService.isValidBarcode(candidate)) {
                  setDialogState(() {
                    errorText = 'Zadej platný číselný EAN/UPC kód.';
                  });
                  return;
                }
                Navigator.of(ctx).pop(candidate);
              },
              child: const Text('Vyhledat'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();

    if (entered == null || !mounted) return;
    await _lookupBarcode(entered);
  }

  Future<void> _handleUnknownBarcode(
    String code,
    FoodApiService apiService,
  ) async {
    if (!mounted) return;

    final fallback = apiService.buildQuickEntryFromBarcode(
      code,
      category: widget.category,
    );

    final useFallback = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final categoryName = widget.category?.displayName ?? 'item';
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: CyraCard(
            glow: _accent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Barcode not found'.tr(),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  'This barcode is not in the nutrition database yet. You can still use it as a scanned {category} and log it immediately.'
                      .trWith({'category': categoryName.toLowerCase()}),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppTheme.shellMuted),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _accent.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.qr_code_2_rounded,
                        size: 18,
                        color: _accent,
                      ),
                      const SizedBox(width: 10),
                      Text(code, style: AppType.metricSmall(color: _accent)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: CyraButton(
                        label: 'Retry'.tr(),
                        variant: CyraButtonVariant.ghost,
                        accent: _accent,
                        expand: true,
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CyraButton(
                        label: 'Use scanned item'.tr(),
                        icon: Icons.check_rounded,
                        accent: _accent,
                        expand: true,
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;

    if (useFallback == true && fallback != null) {
      Navigator.pop(context, fallback);
      return;
    }

    setState(() {
      _isProcessing = false;
      _isScanning = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Scan Food Barcode'.tr()),
        actions: [
          IconButton(
            tooltip: _torchEnabled ? 'Vypnout svítilnu' : 'Zapnout svítilnu',
            icon: Icon(
              _torchEnabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            ),
            onPressed: () async {
              await _scannerController.toggleTorch();
              if (mounted) {
                setState(() => _torchEnabled = !_torchEnabled);
              }
            },
          ),
          IconButton(
            tooltip: 'Zadat kód ručně',
            icon: const Icon(Icons.keyboard_rounded),
            onPressed: _promptManualBarcode,
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: _onDetect,
            controller: _scannerController,
            errorBuilder: (context, error) => Container(
              color: const Color(0xFF0E131D),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      size: 48,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Fotoaparát není dostupný nebo nemá oprávnění.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _promptManualBarcode,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: const Text('Zadat kód ručně'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Dim vignette so the bright scan frame pops.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.9,
                  colors: <Color>[
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.55),
                  ],
                  stops: const <double>[0.55, 1.0],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          Center(
            child: SizedBox(
              width: _frame,
              height: _frame,
              child: AnimatedBuilder(
                animation: _scanController,
                builder: (context, _) => CustomPaint(
                  painter: _ScanFramePainter(
                    progress: _scanController.value,
                    accent: _accent,
                    active: _isScanning && !_isProcessing,
                  ),
                ),
              ),
            ),
          ),
          if (_isProcessing)
            Center(
              child: CyraCard(
                glow: _accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: _accent,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Fetching nutrition data...'.tr(),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            bottom: 48,
            left: 24,
            right: 24,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF131722).withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.40),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: _accent,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Naměř fotoaparát na čárový kód',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the glowing scan frame: four corner brackets plus a sweeping scan line.
class _ScanFramePainter extends CustomPainter {
  _ScanFramePainter({
    required this.progress,
    required this.accent,
    required this.active,
  });

  final double progress;
  final Color accent;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    const double corner = 34;
    const double r = 22;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(r));

    // Faint full outline.
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.18),
    );

    final bracket = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = accent
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    final double w = size.width;
    final double h = size.height;
    void line(Offset a, Offset b) => canvas.drawLine(a, b, bracket);

    // Top-left.
    line(Offset(r, 0), Offset(r + corner, 0));
    line(Offset(0, r), Offset(0, r + corner));
    // Top-right.
    line(Offset(w - r, 0), Offset(w - r - corner, 0));
    line(Offset(w, r), Offset(w, r + corner));
    // Bottom-left.
    line(Offset(r, h), Offset(r + corner, h));
    line(Offset(0, h - r), Offset(0, h - r - corner));
    // Bottom-right.
    line(Offset(w - r, h), Offset(w - r - corner, h));
    line(Offset(w, h - r), Offset(w, h - r - corner));

    if (!active) return;

    // Sweeping scan line with a soft glow gradient.
    final y = (size.height - 16) * progress + 8;
    final lineRect = Rect.fromLTWH(10, y - 14, size.width - 20, 28);
    canvas.drawRect(
      lineRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0.0),
          ],
        ).createShader(lineRect),
    );
    canvas.drawLine(
      Offset(10, y),
      Offset(size.width - 10, y),
      Paint()
        ..strokeWidth = 2
        ..color = accent
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter old) =>
      old.progress != progress || old.active != active || old.accent != accent;
}
