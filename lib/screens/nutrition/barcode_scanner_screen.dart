import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/nutrition_models.dart';
import '../../models/user_profile.dart';
import '../../services/app_refresh_service.dart';
import '../../services/nutrition/food_api_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/training/training_service.dart';
import '../../services/xp_service.dart';
import '../../localization/app_strings.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/cyra/cyra.dart';

/// Parses user-entered name and macros for an unknown scanned barcode.
/// Returns `null` when any numeric input is invalid/negative or when all
/// calories and macros are zero (preventing accidental 0-kcal stubs).
Food? buildBarcodeFoodFromInput({
  required Food base,
  required String name,
  required String caloriesText,
  required String proteinText,
  required String carbsText,
  required String fatText,
}) {
  double? parseNonNegative(String raw) {
    final trimmed = raw.trim().replaceAll(',', '.');
    if (trimmed.isEmpty) return 0;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      return null;
    }
    return parsed;
  }

  final kcal = parseNonNegative(caloriesText);
  final protein = parseNonNegative(proteinText);
  final carbs = parseNonNegative(carbsText);
  final fat = parseNonNegative(fatText);
  if (kcal == null || protein == null || carbs == null || fat == null) {
    return null;
  }
  if (kcal == 0 && protein == 0 && carbs == 0 && fat == 0) {
    return null;
  }
  final resolvedName = name.trim().isEmpty ? base.name : name.trim();
  return Food(
    id: base.id,
    name: resolvedName,
    brand: base.brand,
    calories: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    servingUnit: base.servingUnit,
    servingSize: base.servingSize,
    barcode: base.barcode,
    isSupplement: base.isSupplement,
    isCustom: true,
  );
}

class BarcodeScannerScreen extends StatefulWidget {
  final NutritionCategory? category;
  final bool enableInlineLog;

  const BarcodeScannerScreen({
    super.key,
    this.category,
    this.enableInlineLog = false,
  });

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
    );
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _scanController.stop();
    } else if (!_scanController.isAnimating) {
      _scanController.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncContinuousMotion();
    } else {
      if (_scanController.isAnimating) {
        _scanController.stop();
      }
    }
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.removeListener(_syncContinuousMotion);
    WidgetsBinding.instance.removeObserver(this);
    _scannerController.dispose();
    _scanController.dispose();
    super.dispose();
  }

  Future<FoodApiService> _ensureApiService() async {
    if (_apiService != null) return _apiService!;
    _apiService = await FoodApiService.init();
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
      if (!mounted) return;
      if (widget.enableInlineLog) {
        final logged = await _showInlineLogConfirmSheet(food);
        if (!mounted) return;
        if (logged == true) {
          Navigator.pop(context, true);
        } else {
          setState(() {
            _isProcessing = false;
            _isScanning = true;
          });
        }
        return;
      }
      Navigator.pop(context, food);
    } else {
      await _handleUnknownBarcode(code, apiService);
    }
  }

  Future<bool?> _showInlineLogConfirmSheet(Food food) {
    return showCyraModalBottomSheet<bool>(
      context: context,
      semanticLabel: food.name,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => InlineBarcodeLogConfirmSheet(food: food),
    );
  }

  Future<void> _promptManualBarcode() async {
    final controller = TextEditingController();
    String? errorText;

    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text('Enter barcode manually'.tr(ctx)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Enter barcode manually'.tr(ctx),
              hintText: 'e.g. 8594001234567'.tr(ctx),
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel'.tr(ctx)),
            ),
            ElevatedButton(
              onPressed: () {
                final candidate = controller.text.trim();
                if (!FoodApiService.isValidBarcode(candidate)) {
                  setDialogState(() {
                    errorText = 'Enter a valid numeric EAN/UPC code.'.tr(ctx);
                  });
                  return;
                }
                Navigator.of(ctx).pop(candidate);
              },
              child: Text('Lookup'.tr(ctx)),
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

    if (fallback == null) {
      setState(() {
        _isProcessing = false;
        _isScanning = true;
      });
      return;
    }

    final nameController = TextEditingController(text: fallback.name);
    final kcalController = TextEditingController();
    final proteinController = TextEditingController();
    final carbsController = TextEditingController();
    final fatController = TextEditingController();
    String? errorText;

    final savedFood = await showCyraModalBottomSheet<Food>(
      context: context,
      semanticLabel: 'Add food'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
            const sheetEmerald = Color(0xFF047857);
            const sheetError = Color(0xFFB91C1C);
            const sheetBorder = Color(0xFF6E6E73);
            InputDecoration fieldDecoration(String label) => InputDecoration(
              labelText: label,
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF2F2F7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: sheetBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: sheetBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: sheetEmerald, width: 1.5),
              ),
            );

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + viewInsets),
              child: CyraCard(
                glow: sheetEmerald,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8E8E93),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Barcode not found'.tr(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This barcode is not in the nutrition database yet. Enter its name and macros before saving.'
                          .tr(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.shellMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: sheetEmerald.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sheetEmerald.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.qr_code_2_rounded,
                            size: 18,
                            color: sheetEmerald,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            code,
                            style: AppType.metricSmall(color: sheetEmerald),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameController,
                      textInputAction: TextInputAction.next,
                      decoration: fieldDecoration('Product name'.tr()),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: kcalController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: fieldDecoration('Calories (kcal)'.tr()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: proteinController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: fieldDecoration('Protein (g)'.tr()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: carbsController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: fieldDecoration('Carbs (g)'.tr()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: fatController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.done,
                            decoration: fieldDecoration('Fat (g)'.tr()),
                          ),
                        ),
                      ],
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          errorText!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: sheetError,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CyraButton(
                            label: 'Retry'.tr(),
                            variant: CyraButtonVariant.ghost,
                            accent: sheetEmerald,
                            expand: true,
                            onPressed: () => Navigator.pop(sheetContext),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CyraButton(
                            label: 'Save item'.tr(),
                            icon: Icons.check_rounded,
                            accent: _accent,
                            expand: true,
                            onPressed: () {
                              double? parseNum(String raw) {
                                final t = raw.trim().replaceAll(',', '.');
                                if (t.isEmpty) return 0;
                                final v = double.tryParse(t);
                                if (v == null ||
                                    v.isNaN ||
                                    v.isInfinite ||
                                    v < 0) {
                                  return null;
                                }
                                return v;
                              }

                              final kcal = parseNum(kcalController.text);
                              final prot = parseNum(proteinController.text);
                              final carb = parseNum(carbsController.text);
                              final fat = parseNum(fatController.text);
                              if (kcal == null ||
                                  prot == null ||
                                  carb == null ||
                                  fat == null) {
                                setSheetState(() {
                                  errorText =
                                      'Enter valid non-negative numbers.'.tr();
                                });
                                return;
                              }
                              final built = buildBarcodeFoodFromInput(
                                base: fallback,
                                name: nameController.text,
                                caloriesText: kcalController.text,
                                proteinText: proteinController.text,
                                carbsText: carbsController.text,
                                fatText: fatController.text,
                              );
                              if (built == null) {
                                setSheetState(() {
                                  errorText =
                                      'Enter calories or macros before saving.'
                                          .tr();
                                });
                                return;
                              }
                              Navigator.pop(sheetContext, built);
                            },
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
      },
    );

    nameController.dispose();
    kcalController.dispose();
    proteinController.dispose();
    carbsController.dispose();
    fatController.dispose();

    if (!mounted) return;

    if (savedFood != null) {
      Navigator.pop(context, savedFood);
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
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text('Scan Food Barcode'.tr()),
        ),
        actions: [
          Semantics(
            toggled: _torchEnabled,
            child: IconButton(
              tooltip: _torchEnabled
                  ? 'Turn off flashlight'.tr(context)
                  : 'Turn on flashlight'.tr(context),
              icon: Icon(
                _torchEnabled
                    ? Icons.flash_on_rounded
                    : Icons.flash_off_rounded,
              ),
              onPressed: () async {
                await _scannerController.toggleTorch();
                if (mounted) {
                  setState(() => _torchEnabled = !_torchEnabled);
                }
              },
            ),
          ),
          IconButton(
            tooltip: 'Enter barcode manually'.tr(context),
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
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Camera is unavailable or missing permission.'.tr(
                          context,
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _promptManualBarcode,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: Text('Enter barcode manually'.tr(context)),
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
            child: ExcludeSemantics(
              child: RepaintBoundary(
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
            ),
          ),
          if (_isProcessing)
            Center(
              child: Semantics(
                liveRegion: true,
                container: true,
                child: CyraCard(
                  glow: _accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: _accent,
                          semanticsLabel: 'Fetching nutrition data...'.tr(),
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
                      'Point the camera at a barcode'.tr(context),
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

  static final Paint _outlinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = Colors.white.withValues(alpha: 0.18);

  @override
  void paint(Canvas canvas, Size size) {
    const double corner = 34;
    const double r = 22;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(r));

    // Faint full outline.
    canvas.drawRRect(rrect, _outlinePaint);

    // Layered non-blurred strokes replace per-frame MaskFilter.blur passes.
    final bracketHalo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: 0.22);
    final bracket = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = accent;

    final double w = size.width;
    final double h = size.height;
    void line(Offset a, Offset b) {
      canvas.drawLine(a, b, bracketHalo);
      canvas.drawLine(a, b, bracket);
    }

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

    // Sweeping scan line with a cached vertical glow shader (no MaskFilter.blur).
    final y = (size.height - 16) * progress + 8;
    final double bandW = size.width - 20;
    final Paint bandPaint = _scanBandPaintFor(bandW, accent);
    canvas.save();
    canvas.translate(10, y - 14);
    canvas.drawRect(Rect.fromLTWH(0, 0, bandW, 28), bandPaint);
    canvas.restore();
    canvas.drawLine(
      Offset(10, y),
      Offset(size.width - 10, y),
      Paint()
        ..strokeWidth = 6
        ..color = accent.withValues(alpha: 0.22),
    );
    canvas.drawLine(
      Offset(10, y),
      Offset(size.width - 10, y),
      Paint()
        ..strokeWidth = 2
        ..color = accent,
    );
  }

  static double? _cachedBandWidth;
  static Color? _cachedBandAccent;
  static Paint? _cachedBandPaint;

  static Paint _scanBandPaintFor(double width, Color accent) {
    if (_cachedBandPaint != null &&
        _cachedBandWidth == width &&
        _cachedBandAccent == accent) {
      return _cachedBandPaint!;
    }
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          accent.withValues(alpha: 0.0),
          accent.withValues(alpha: 0.28),
          accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, 28));
    _cachedBandWidth = width;
    _cachedBandAccent = accent;
    _cachedBandPaint = paint;
    return paint;
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter old) =>
      old.progress != progress || old.active != active || old.accent != accent;
}

/// Accessible inline confirmation sheet for logging a barcode-scanned [Food].
class InlineBarcodeLogConfirmSheet extends StatefulWidget {
  const InlineBarcodeLogConfirmSheet({super.key, required this.food});

  final Food food;

  @override
  State<InlineBarcodeLogConfirmSheet> createState() =>
      _InlineBarcodeLogConfirmSheetState();
}

class _InlineBarcodeLogConfirmSheetState
    extends State<InlineBarcodeLogConfirmSheet> {
  late final TextEditingController _amountController;
  final FocusNode _amountFocusNode = FocusNode();
  String? _amountError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final defaultAmount =
        (widget.food.servingSize != null && widget.food.servingSize! > 0)
        ? widget.food.servingSize!
        : 100.0;
    _amountController = TextEditingController(
      text: defaultAmount.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _amountFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final err = NumericFormValidators.positiveDecimal(
      _amountController.text,
      fieldLabel: 'Amount'.tr(context),
      unit: widget.food.servingUnit,
      context: context,
    );
    if (err != null) {
      setState(() => _amountError = err);
      NumericFormValidators.reportError(
        context,
        err,
        focusNode: _amountFocusNode,
      );
      return;
    }
    final amount = NumericFormValidators.parseDecimal(_amountController.text)!;
    setState(() {
      _amountError = null;
      _saving = true;
    });
    final prefs = await SharedPreferences.getInstance();
    final nutrition = NutritionService(prefs);
    final entry = FoodEntry(
      id: 'scan_${DateTime.now().microsecondsSinceEpoch}',
      food: widget.food,
      amount: amount,
      timestamp: DateTime.now(),
      mealType: MealType.snack,
    );
    await nutrition.saveMealEntry(entry);
    AppRefreshService.instance.bump(domains: const {RefreshDomain.nutrition});
    unawaited(
      XpService(
        UserProfileService(),
        TrainingService(),
      ).updateGlobalChallenges(includeNutrition: true),
    );
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SemanticHeading(
                  level: 2,
                  child: Text(
                    food.name,
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${food.calories.round()} kcal / 100 ${food.servingUnit}',
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amountController,
                  focusNode: _amountFocusNode,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    if (_amountError != null) {
                      setState(() => _amountError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: '${'Amount'.tr(context)} (${food.servingUnit})',
                    helperText: 'Enter a positive number'.tr(context),
                    errorText: _amountError,
                    errorMaxLines: 2,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text('Log food'.tr(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
