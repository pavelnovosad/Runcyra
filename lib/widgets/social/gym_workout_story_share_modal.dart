import 'dart:io';
import '../cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../common/accessible_visual_encoding.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../localization/app_strings.dart';
import '../../screens/wellness/gym_anatomy/realistic_muscle_model_painter.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/cyra_selector_group.dart';
import '../../theme/app_theme.dart';

/// Luxury Apple-style Instagram Story & Social Media sharing modal for Gym Workouts & Tonnage.
class GymWorkoutStoryShareModal extends StatefulWidget {
  final bool initialIsMale;
  final String workoutTitle;
  final double initialTonnage;
  final int totalSets;
  final int totalReps;
  final int durationMinutes;
  final int caloriesBurned;
  final Map<String, double>
  targetMuscles; // e.g. {'quadriceps': 1.0, 'glutes': 0.75}
  final bool isPlannedMode;
  final List<String> exercises;

  const GymWorkoutStoryShareModal({
    super.key,
    this.initialIsMale = true,
    this.workoutTitle = 'Leg strength & explosiveness',
    this.initialTonnage = 8450.0,
    this.totalSets = 14,
    this.totalReps = 98,
    this.durationMinutes = 48,
    this.caloriesBurned = 385,
    this.targetMuscles = const {
      'quadriceps': 1.0,
      'glutes': 0.75,
      'hamstrings': 0.50,
      'core': 0.40,
    },
    this.isPlannedMode = false,
    this.exercises = const [
      'Deep squats (4×10 • 60 kg)',
      'Bulgarian split squats (3×12 • 20 kg)',
      'Calf raises (4×15 • 40 kg)',
      'Romanian deadlift (3×10 • 50 kg)',
    ],
  });

  static Future<void> show(
    BuildContext context, {
    bool isMale = true,
    String workoutTitle = 'Leg strength & explosiveness',
    double tonnage = 8450.0,
    int sets = 14,
    int reps = 98,
    int durationMinutes = 48,
    int calories = 385,
    Map<String, double>? targetMuscles,
    bool isPlannedMode = false,
    List<String>? exercises,
  }) {
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Workout share card'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GymWorkoutStoryShareModal(
        initialIsMale: isMale,
        workoutTitle: workoutTitle,
        initialTonnage: tonnage,
        totalSets: sets,
        totalReps: reps,
        durationMinutes: durationMinutes,
        caloriesBurned: calories,
        targetMuscles:
            targetMuscles ??
            const {
              'quadriceps': 1.0,
              'glutes': 0.75,
              'hamstrings': 0.50,
              'core': 0.40,
            },
        isPlannedMode: isPlannedMode,
        exercises:
            exercises ??
            const [
              'Deep squats (4×10 • 60 kg)',
              'Bulgarian split squats (3×12 • 20 kg)',
              'Calf raises (4×15 • 40 kg)',
              'Romanian deadlift (3×10 • 50 kg)',
            ],
      ),
    );
  }

  @override
  State<GymWorkoutStoryShareModal> createState() =>
      _GymWorkoutStoryShareModalState();
}

class _GymWorkoutStoryShareModalState extends State<GymWorkoutStoryShareModal> {
  static const MethodChannel _galleryChannel = MethodChannel('runcyra/gallery');
  static final RegExp _setsMulRe = RegExp(r'(\d+)\s*[×xX]');
  static final RegExp _setsSeriesRe = RegExp(r'(\d+)\s*(?:sets?|s[e\u00e9]ri)');
  final GlobalKey _cardRepaintKey = GlobalKey();
  final GlobalKey _actionButtonKey = GlobalKey();
  late bool _isMale;
  late MuscleViewSide _viewSide;
  late double _tonnage;
  late String _currentTitle;
  late Map<String, double> _activeTargets;
  late bool _isPlannedMode;
  late List<String> _currentExercises;
  bool _isExporting = false;
  bool _isSavingImage = false;

  final List<Map<String, dynamic>> _presets = [
    {
      'title': 'Leg Day • Squats & Lunges',
      'tonnage': 8450.0,
      'targets': {
        'quadriceps': 1.0,
        'glutes': 0.75,
        'hamstrings': 0.50,
        'core': 0.40,
      },
      'exercises': [
        'Deep squats (4×10 • 60 kg)',
        'Bulgarian split squats (3×12 • 20 kg)',
        'Calf raises (4×15 • 40 kg)',
        'Romanian deadlift (3×10 • 50 kg)',
      ],
    },
    {
      'title': 'Posterior chain • Deadlift',
      'tonnage': 6800.0,
      'targets': {
        'hamstrings': 1.0,
        'glutes': 0.85,
        'back': 0.70,
        'core': 0.50,
      },
      'exercises': [
        'Conventional deadlift (5×5 • 100 kg)',
        'Back extensions (3×12 • 15 kg)',
        'Lying leg curls (4×10 • 35 kg)',
        'Farmer carry (3×40 m)',
      ],
    },
    {
      'title': 'Upper body • Strength & Stability',
      'tonnage': 5250.0,
      'targets': {'chest': 1.0, 'shoulders': 0.80, 'back': 0.75, 'core': 0.60},
      'exercises': [
        'Dips (4×10)',
        'Overhand pull-ups (4×8)',
        'Dumbbell presses (3×10 • 24 kg)',
        'Cable face pulls (4×15 • 20 kg)',
      ],
    },
    {
      'title': 'Full-Body Beast • 10k Club',
      'tonnage': 11400.0,
      'targets': {
        'quadriceps': 0.9,
        'glutes': 0.85,
        'chest': 0.85,
        'back': 0.80,
        'core': 0.60,
      },
      'exercises': [
        'Barbell squats (4×8 • 70 kg)',
        'Deadlift (4×6 • 90 kg)',
        'Bench press (4×8 • 65 kg)',
        'Bent-over rows (4×10 • 50 kg)',
        'Stability plank (3×60s)',
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _isMale = widget.initialIsMale;
    _viewSide = MuscleViewSide.anterior;
    _tonnage = widget.initialTonnage;
    _currentTitle = widget.workoutTitle;
    _activeTargets = Map.from(widget.targetMuscles);
    _isPlannedMode = widget.isPlannedMode;
    _currentExercises = List<String>.from(widget.exercises);
  }

  Rect? _sharePositionOrigin() {
    if (kIsWeb) return null;
    final box =
        _actionButtonKey.currentContext?.findRenderObject() as RenderBox? ??
        context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<Uint8List> _captureCardBytes() async {
    // Wait for any pending frames to finish rendering
    await WidgetsBinding.instance.endOfFrame;

    final boundary =
        _cardRepaintKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Workout preview is not ready yet.'.tr());
    }

    if (boundary.debugNeedsPaint) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await WidgetsBinding.instance.endOfFrame;
    }

    final width = boundary.size.width;
    final pixelRatio = (width > 0) ? (1080.0 / width).clamp(1.0, 4.0) : 3.0;
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (byteData == null) {
      throw Exception('Failed to generate PNG image.'.tr());
    }

    return byteData.buffer.asUint8List();
  }

  Future<bool> _saveToPhotos(Uint8List bytes, String fileName) async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        final result = await _galleryChannel.invokeMethod<String>(
          'saveImageToGallery',
          <String, Object>{
            'bytes': bytes,
            'fileName': '$fileName.png',
            'albumName': 'RUNCYRA',
          },
        );
        return result != null && result.isNotEmpty;
      } catch (e) {
        debugPrint('[GymShare] Gallery channel error: $e');
      }
    }
    return false;
  }

  Future<void> _saveCardToGallery() async {
    if (_isSavingImage || _isExporting) return;
    setState(() => _isSavingImage = true);
    HapticFeedback.mediumImpact();

    try {
      final pngBytes = await _captureCardBytes();
      final fileName = 'cyra_workout_${DateTime.now().millisecondsSinceEpoch}';

      final saved = await _saveToPhotos(pngBytes, fileName);
      if (saved) {
        HapticFeedback.heavyImpact();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              message: 'Workout card saved to Photos.'.tr(context),
              backgroundColor: const Color(0xFF34C759),
            ),
          );
        }
      } else {
        // Fallback to system share sheet if gallery channel is unsupported or desktop/web
        await _shareToInstagramStory();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Save error: {error}'.trWith({'error': '$e'}, context),
            backgroundColor: const Color(0xFFFF453A),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingImage = false);
    }
  }

  Future<void> _shareToInstagramStory() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    HapticFeedback.mediumImpact();

    try {
      final pngBytes = await _captureCardBytes();
      final fileName =
          'cyra_workout_${DateTime.now().millisecondsSinceEpoch}.png';

      XFile xFile;
      if (kIsWeb) {
        xFile = XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName);
      } else {
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/$fileName';
        final file = File(filePath);
        await file.writeAsBytes(pngBytes);
        xFile = XFile(file.path, mimeType: 'image/png', name: fileName);
      }

      HapticFeedback.heavyImpact();

      final exerciseSummary = _currentExercises
          .take(5)
          .map(_formatExerciseWeights)
          .join(', ');
      final moreCount = _currentExercises.length > 5
          ? ' ${'and {count} more'.trWith({'count': '${_currentExercises.length - 5}'})}'
          : '';
      final units = UnitPreferencesService.instance;
      final displayTonnage = units.weightInPreferredUnit(_tonnage);
      final shareText =
          '${'My Cyra workout: {title}'.trWith({'title': _currentTitle.tr()})}'
          '\n'
          '${'Exercises: {list}'.trWith({'list': '$exerciseSummary$moreCount'})}\n'
          '${'Total: {tonnage} {unit} • {sets} sets'.trWith({'tonnage': _formatKgExact(displayTonnage), 'unit': units.weightUnit, 'sets': '${_calculateTotalSets()}'})}\n'
          '#CyraAthlete #GymWorkout #Tonnage';

      final result = await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          text: shareText,
          subject: 'Cyra • $_currentTitle',
          sharePositionOrigin: _sharePositionOrigin(),
          fileNameOverrides: [fileName],
        ),
      );

      if (result.status == ShareResultStatus.success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              message: 'Workout shared successfully!'.tr(context),
              backgroundColor: const Color(0xFF34C759),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Export error: {error}'.trWith({'error': '$e'}, context),
            backgroundColor: const Color(0xFFFF453A),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _formatExerciseWeights(String raw) {
    if (!UnitPreferencesService.instance.isImperial) return raw;
    return raw.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*kg\b'), (m) {
      final kg = double.tryParse(m.group(1)!) ?? 0;
      return UnitPreferencesService.instance.formatWeight(kg, decimals: 0);
    });
  }

  String _formatKgExact(double kg) {
    final intVal = kg.round();
    return intVal.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
  }

  Map<String, String> _parseExercise(String raw) {
    final clean = raw.trim();
    final lastOpen = clean.lastIndexOf('(');
    final lastClose = clean.lastIndexOf(')');

    if (lastOpen != -1 && lastClose > lastOpen) {
      final name = clean.substring(0, lastOpen).trim();
      String details = clean.substring(lastOpen + 1, lastClose).trim();

      if (details.contains(' = ')) {
        details = details.split(' = ').first.trim();
      }
      details = details.replaceAll(' op.', '').trim();

      return {'name': name, 'details': details};
    }
    return {'name': clean, 'details': ''};
  }

  int _calculateTotalSets() {
    int sum = 0;
    for (final ex in _currentExercises) {
      final parsed = _parseExercise(ex);
      final details = parsed['details'] ?? '';
      final match = _setsMulRe.firstMatch(details);
      if (match != null) {
        sum += int.tryParse(match.group(1) ?? '') ?? 0;
      } else {
        final serieMatch = _setsSeriesRe.firstMatch(details);
        if (serieMatch != null) {
          sum += int.tryParse(serieMatch.group(1) ?? '') ?? 0;
        }
      }
    }
    if (sum > 0) return sum;
    return widget.totalSets > 0
        ? widget.totalSets
        : (_currentExercises.length * 3);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: Color(0xFF141416),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header with close button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.share_outlined,
                  color: Color(0xFFFF9F0A),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Share workout to Instagram'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Story Content & Controls
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 0, 18, 20 + bottomInset),
              child: Column(
                children: [
                  // Presets Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: CyraSelectorGroup.radio(
                      semanticLabel: 'Workout presets'.tr(context),
                      child: Row(
                        children: _presets.map((p) {
                          final isSel = _currentTitle == p['title'];
                          return Padding(
                            padding: const EdgeInsets.only(
                              right: 8.0,
                              bottom: 12,
                            ),
                            child: CyraFocusableTap(
                              selected: isSel,
                              onTap: () {
                                setState(() {
                                  _currentTitle = p['title'] as String;
                                  _tonnage = p['tonnage'] as double;
                                  _activeTargets = Map<String, double>.from(
                                    p['targets'] as Map,
                                  );
                                  if (p['exercises'] != null) {
                                    _currentExercises = List<String>.from(
                                      p['exercises'] as List,
                                    );
                                  }
                                });
                                HapticFeedback.selectionClick();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? const Color(0xFF222836)
                                      : Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSel
                                        ? Colors.white.withValues(alpha: 0.16)
                                        : Colors.white.withValues(alpha: 0.08),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  p['title'] as String,
                                  style: TextStyle(
                                    color: isSel
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.7),
                                    fontSize: 11,
                                    fontWeight: isSel
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  // Quick Controls Row (Mode, View Side & Gender)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Mode Toggle: Odcvičeno vs V plánu
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E22),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: CyraSelectorGroup.radio(
                          semanticLabel: 'Workout mode'.tr(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMiniToggle(
                                selected: !_isPlannedMode,
                                label: 'Completed'.tr(context),
                                onTap: () {
                                  setState(() => _isPlannedMode = false);
                                  HapticFeedback.selectionClick();
                                },
                              ),
                              _buildMiniToggle(
                                selected: _isPlannedMode,
                                label: 'Planned'.tr(context),
                                onTap: () {
                                  setState(() => _isPlannedMode = true);
                                  HapticFeedback.selectionClick();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Side Toggle
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E22),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: CyraSelectorGroup.radio(
                          semanticLabel: 'Anatomy view'.tr(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMiniToggle(
                                selected: _viewSide == MuscleViewSide.anterior,
                                label: 'Front'.tr(context),
                                onTap: () {
                                  setState(
                                    () => _viewSide = MuscleViewSide.anterior,
                                  );
                                  HapticFeedback.selectionClick();
                                },
                              ),
                              _buildMiniToggle(
                                selected: _viewSide == MuscleViewSide.posterior,
                                label: 'Back'.tr(context),
                                onTap: () {
                                  setState(
                                    () => _viewSide = MuscleViewSide.posterior,
                                  );
                                  HapticFeedback.selectionClick();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Gender Model Toggle
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E22),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: CyraSelectorGroup.radio(
                          semanticLabel: 'Body model'.tr(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMiniToggle(
                                selected: _isMale,
                                label: 'Male'.tr(context),
                                onTap: () {
                                  setState(() => _isMale = true);
                                  HapticFeedback.selectionClick();
                                },
                              ),
                              _buildMiniToggle(
                                selected: !_isMale,
                                label: 'Female'.tr(context),
                                onTap: () {
                                  setState(() => _isMale = false);
                                  HapticFeedback.selectionClick();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ════════════════════════════════════════════════════════════
                  // 📸 THE INSTAGRAM STORY CARD (9:16 HIGH-END RETINA PREVIEW)
                  // ════════════════════════════════════════════════════════════
                  RepaintBoundary(
                    key: _cardRepaintKey,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 315),
                      child: AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E14),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Background Clean Gradient
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        const Color(0xFF141722),
                                        const Color(0xFF0C0E14),
                                        const Color(0xFF000000),
                                      ],
                                      stops: const [0.0, 0.45, 1.0],
                                    ),
                                  ),
                                ),
                              ),

                              // Ambient Backlight Behind 3D Anatomical Body (Studio Torso Halo)
                              Positioned(
                                top: 40,
                                left: 30,
                                right: 30,
                                height: 250,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        center: const Alignment(0.0, -0.1),
                                        radius: 0.65,
                                        colors: [
                                          (_isPlannedMode
                                                  ? const Color(0xFF5AC8FA)
                                                  : const Color(0xFFFF9F0A))
                                              .withValues(alpha: 0.22),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Ambient Backlight Behind 3D Lower Body / Legs (Separates Silhouette from Pitch Black)
                              Positioned(
                                top: 220,
                                bottom: 135,
                                left: 50,
                                right: 50,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          (_isPlannedMode
                                                  ? const Color(0xFF5AC8FA)
                                                  : const Color(0xFFFF9F0A))
                                              .withValues(alpha: 0.10),
                                          Colors.white.withValues(alpha: 0.04),
                                          Colors.transparent,
                                        ],
                                        stops: const [0.0, 0.5, 1.0],
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Studio Stage Pedestal Light Directly Under Feet
                              Positioned(
                                bottom: 132,
                                left: 70,
                                right: 70,
                                height: 22,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.all(
                                        Radius.elliptical(80, 11),
                                      ),
                                      gradient: RadialGradient(
                                        colors: [
                                          (_isPlannedMode
                                                  ? const Color(0xFF5AC8FA)
                                                  : const Color(0xFFFF9F0A))
                                              .withValues(alpha: 0.28),
                                          Colors.transparent,
                                        ],
                                        radius: 0.75,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // 3D Anatomical Atlas Stack (Graphite Base -> Clipped Full-Color Reveal -> Biological Shader)
                              Positioned(
                                top: 38,
                                bottom: 136,
                                left: 0,
                                right: 0,
                                child: RepaintBoundary(
                                  child: Builder(
                                    builder: (context) {
                                      final String plateAsset = _isMale
                                          ? (_viewSide ==
                                                    MuscleViewSide.anterior
                                                ? 'assets/anatomy/muscle_atlas_anterior.png'
                                                : 'assets/anatomy/muscle_atlas_posterior.png')
                                          : (_viewSide ==
                                                    MuscleViewSide.anterior
                                                ? 'assets/anatomy/muscle_atlas_female_anterior.png'
                                                : 'assets/anatomy/muscle_atlas_female_posterior.png');
                                      final painter =
                                          RealisticMuscleModelPainter(
                                            viewSide: _viewSide,
                                            selectedMuscleKey: '',
                                            muscleFatigue: const {},
                                            isHighlightOnly: true,
                                            isMale: _isMale,
                                            activeExerciseInfluence:
                                                _activeTargets,
                                            isPlannedMode: _isPlannedMode,
                                            animationValue: 0.25,
                                          );
                                      return Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Positioned.fill(
                                            child: ColorFiltered(
                                              colorFilter:
                                                  const ColorFilter.matrix(
                                                    <double>[
                                                      0.29,
                                                      0.54,
                                                      0.12,
                                                      0,
                                                      -4,
                                                      0.24,
                                                      0.59,
                                                      0.14,
                                                      0,
                                                      -4,
                                                      0.24,
                                                      0.54,
                                                      0.24,
                                                      0,
                                                      2,
                                                      0,
                                                      0,
                                                      0,
                                                      1,
                                                      0,
                                                    ],
                                                  ),
                                              child: Image.asset(
                                                plateAsset,
                                                fit: BoxFit.contain,
                                                cacheWidth: 768,
                                                filterQuality:
                                                    FilterQuality.high,
                                                excludeFromSemantics: true,
                                                errorBuilder:
                                                    (ctx, err, trace) =>
                                                        const SizedBox.shrink(),
                                              ),
                                            ),
                                          ),
                                          if (!_isPlannedMode)
                                            Positioned.fill(
                                              child: ClipPath(
                                                clipper:
                                                    ActiveMuscleRevealClipper(
                                                      painter: painter,
                                                    ),
                                                child: ColorFiltered(
                                                  colorFilter:
                                                      const ColorFilter.matrix(
                                                        <double>[
                                                          1.24,
                                                          -0.06,
                                                          -0.06,
                                                          0,
                                                          6,
                                                          -0.04,
                                                          1.04,
                                                          -0.04,
                                                          0,
                                                          -4,
                                                          -0.04,
                                                          -0.04,
                                                          1.04,
                                                          0,
                                                          -4,
                                                          0,
                                                          0,
                                                          0,
                                                          1,
                                                          0,
                                                        ],
                                                      ),
                                                  child: Image.asset(
                                                    plateAsset,
                                                    fit: BoxFit.contain,
                                                    cacheWidth: 768,
                                                    filterQuality:
                                                        FilterQuality.high,
                                                    excludeFromSemantics: true,
                                                    errorBuilder:
                                                        (ctx, err, trace) =>
                                                            const SizedBox.shrink(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          Positioned.fill(
                                            child: Semantics(
                                              image: true,
                                              label:
                                                  'Workout muscle activation diagram',
                                              child: ExcludeSemantics(
                                                child: CustomPaint(
                                                  painter: painter,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: 8,
                                            right: 8,
                                            bottom: 8,
                                            child: Center(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.72),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: const Wrap(
                                                  spacing: 8,
                                                  runSpacing: 2,
                                                  alignment:
                                                      WrapAlignment.center,
                                                  children: [
                                                    AccessibleLegendItem(
                                                      swatch: VisualHatchSwatch(
                                                        color: Color(
                                                          0xFFE11D48,
                                                        ),
                                                        style: VisualHatchStyle
                                                            .crossHatch,
                                                        size: 10,
                                                      ),
                                                      label: 'P',
                                                      textStyle: TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    AccessibleLegendItem(
                                                      swatch: VisualHatchSwatch(
                                                        color: Color(
                                                          0xFFF97316,
                                                        ),
                                                        style: VisualHatchStyle
                                                            .diagonal,
                                                        size: 10,
                                                      ),
                                                      label: 'S',
                                                      textStyle: TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    AccessibleLegendItem(
                                                      swatch: VisualHatchSwatch(
                                                        color: Color(
                                                          0xFF14B8A6,
                                                        ),
                                                        style: VisualHatchStyle
                                                            .stipple,
                                                        size: 10,
                                                      ),
                                                      label: 'St',
                                                      textStyle: TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),

                              // CARD HEADER (Top)
                              Positioned(
                                top: 14,
                                left: 14,
                                right: 14,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: _isPlannedMode
                                            ? const Color(
                                                0xFF5AC8FA,
                                              ).withValues(alpha: 0.18)
                                            : const Color(
                                                0xFFFF9F0A,
                                              ).withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        _isPlannedMode
                                            ? Icons.assignment_turned_in_rounded
                                            : Icons.bolt_rounded,
                                        color: _isPlannedMode
                                            ? const Color(0xFF5AC8FA)
                                            : const Color(0xFFFF9F0A),
                                        size: 14,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _isPlannedMode
                                                ? 'CYRA • TRAINING PLAN'.tr(
                                                    context,
                                                  )
                                                : 'CYRA • ATHLETE LAB',
                                            style: TextStyle(
                                              color: _isPlannedMode
                                                  ? const Color(0xFF5AC8FA)
                                                  : const Color(0xFFFF9F0A),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.4,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            _currentTitle,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.2,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _isPlannedMode
                                            ? const Color(
                                                0xFF5AC8FA,
                                              ).withValues(alpha: 0.15)
                                            : Colors.white.withValues(
                                                alpha: 0.10,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: _isPlannedMode
                                            ? Border.all(
                                                color: const Color(
                                                  0xFF5AC8FA,
                                                ).withValues(alpha: 0.35),
                                              )
                                            : Border.all(
                                                color: Colors.white.withValues(
                                                  alpha: 0.12,
                                                ),
                                              ),
                                      ),
                                      child: Text(
                                        _isPlannedMode
                                            ? 'PLANNED'.tr(context)
                                            : 'COMPLETED'.tr(context),
                                        style: TextStyle(
                                          color: _isPlannedMode
                                              ? const Color(0xFF5AC8FA)
                                              : Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // BOTTOM COMPOSITION: UNIFIED MASTER WORKOUT CARD
                              Positioned(
                                bottom: 12,
                                left: 12,
                                right: 12,
                                child: _buildUnifiedSummaryCard(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Action Buttons: Share & Save
                  Row(
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 50),
                          child: ElevatedButton.icon(
                            key: _actionButtonKey,
                            onPressed: _isExporting
                                ? null
                                : _shareToInstagramStory,
                            icon: _isExporting
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: Semantics(
                                      liveRegion: true,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        semanticsLabel: 'Loading'.tr(),
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.ios_share_rounded, size: 18),
                            label: Text(
                              _isExporting
                                  ? 'Preparing...'.tr(context)
                                  : 'Share story'.tr(context),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF5E3A),
                              foregroundColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFFFF5E3A),
                              ),
                              iconColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFFFF5E3A),
                              ),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ).withDualContrastFocus(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 50),
                        child: OutlinedButton.icon(
                          onPressed: _isSavingImage ? null : _saveCardToGallery,
                          icon: _isSavingImage
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: Semantics(
                                    liveRegion: true,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      semanticsLabel: 'Loading'.tr(),
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.download_rounded, size: 18),
                          label: Text(
                            'Save'.tr(context),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style:
                              OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ).copyWith(
                                side: AppTheme.focusableBorderSide(
                                  AppTheme.controlBorder,
                                ),
                              ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedSummaryCard() {
    final accentColor = _isPlannedMode
        ? const Color(0xFF5AC8FA)
        : const Color(0xFFFF9F0A);
    final totalSets = _calculateTotalSets();
    final setsLabel = 'set|sets|sets'
        .trPlural(totalSets, context)
        .replaceFirst('$totalSets ', '');
    final count = _currentExercises.length;
    final exercisesLabel = '{n} exercise|{n} exercises|{n} exercises'.trPlural(
      count,
      context,
    );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF13151D).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.13),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── TOP METRICS ROW: CELKEM NAZVEDÁNO & SÉRIE CELKEM ──
          Row(
            children: [
              // 🏋️ Celkem nazvedáno
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isPlannedMode
                              ? Icons.track_changes_rounded
                              : Icons.fitness_center_rounded,
                          size: 10.5,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _isPlannedMode
                                ? 'TARGET VOLUME'.tr(context)
                                : 'TOTAL LIFTED'.tr(context),
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 7.8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _formatKgExact(
                              UnitPreferencesService.instance
                                  .weightInPreferredUnit(_tonnage),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            UnitPreferencesService.instance.weightUnit,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (!UnitPreferencesService.instance.isImperial &&
                              _tonnage >= 1000) ...[
                            const SizedBox(width: 4),
                            Text(
                              '(${(_tonnage / 1000.0).toStringAsFixed(1).replaceAll('.', ',')} t)',
                              style: TextStyle(
                                color: AppTheme.textTertiary,
                                fontSize: 8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Center Divider
              Container(
                height: 24,
                width: 0.8,
                color: Colors.white.withValues(alpha: 0.12),
                margin: const EdgeInsets.symmetric(horizontal: 8),
              ),

              // 🔄 Série & Cviky
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 10.5,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isPlannedMode
                              ? 'SET PLAN'.tr(context)
                              : 'COMPLETED'.tr(context),
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 7.8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$totalSets',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            setsLabel,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '• $exercisesLabel',
                            style: TextStyle(
                              color: AppTheme.textTertiary,
                              fontSize: 8,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── FINE SEPARATOR (if exercises present) ──
          if (_currentExercises.isNotEmpty) ...[
            Container(
              height: 0.7,
              margin: const EdgeInsets.symmetric(vertical: 5.5),
              color: Colors.white.withValues(alpha: 0.08),
            ),

            // ── EXERCISES LIST (Up to 3 items) ──
            ..._currentExercises.take(3).map((rawEx) {
              final parsed = _parseExercise(rawEx);
              final name = parsed['name'] ?? rawEx;
              final details = _formatExerciseWeights(parsed['details'] ?? '');

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Row(
                  children: [
                    Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isPlannedMode
                            ? const Color(0xFF5AC8FA)
                            : const Color(0xFF34C759),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4.5),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.35),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          details,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 7.8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),

            if (_currentExercises.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 9.5),
                child: Text(
                  '+ {count} more exercises in workout'.trWith({
                    'count': '${_currentExercises.length - 3}',
                  }, context),
                  style: TextStyle(
                    color: AppTheme.textTertiary,
                    fontSize: 7.5,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniToggle({
    required bool selected,
    required String label,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: selected,
      onTap: () {
        onTap();
        HapticFeedback.selectionClick();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textSecondary,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
