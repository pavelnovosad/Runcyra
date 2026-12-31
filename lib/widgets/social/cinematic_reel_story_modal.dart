import '../../theme/app_theme.dart';
import 'dart:io';
import '../cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_selector_group.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../theme/app_motion.dart';

class CinematicReelStoryModal extends StatefulWidget {
  const CinematicReelStoryModal({
    super.key,
    required this.athleteName,
    required this.activityTitle,
    required this.distanceKm,
    required this.paceFormatted,
    required this.durationFormatted,
    this.powerWatts = 285,
    this.bpm = 162,
    this.accentColor = const Color(0xFF00D1FA),
  });

  final String athleteName;
  final String activityTitle;
  final double distanceKm;
  final String paceFormatted;
  final String durationFormatted;
  final int powerWatts;
  final int bpm;
  final Color accentColor;

  static void show(
    BuildContext context, {
    required String athleteName,
    required String activityTitle,
    required double distanceKm,
    required String paceFormatted,
    required String durationFormatted,
    int powerWatts = 285,
    int bpm = 162,
    Color accentColor = const Color(0xFF00D1FA),
  }) {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Reel story export'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CinematicReelStoryModal(
        athleteName: athleteName,
        activityTitle: activityTitle,
        distanceKm: distanceKm,
        paceFormatted: paceFormatted,
        durationFormatted: durationFormatted,
        powerWatts: powerWatts,
        bpm: bpm,
        accentColor: accentColor,
      ),
    );
  }

  @override
  State<CinematicReelStoryModal> createState() =>
      _CinematicReelStoryModalState();
}

class _CinematicReelStoryModalState extends State<CinematicReelStoryModal>
    with SingleTickerProviderStateMixin, PausableAnimationMixin {
  late final AnimationController _pulseController;
  final GlobalKey _storyCardKey = GlobalKey();
  final ImagePicker _imagePicker = ImagePicker();

  File? _customPhoto;
  late Color _activeColor = widget.accentColor;
  bool _isExporting = false;

  static const List<Color> _presetColors = [
    Color(0xFF00D1FA), // Cyber Cyan
    Color(0xFFFFD700), // Gold Champion
    Color(0xFFFF3366), // Electric Pink
    Color(0xFF00FF88), // Matrix Emerald
    Color(0xFF9D4EDD), // Deep Purple
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    registerPausableAnimation(
      _pulseController,
      mode: PausableAnimationMode.repeatReverse,
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    HapticService.selection();
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
      );
      if (picked != null) {
        setState(() {
          _customPhoto = File(picked.path);
        });
        HapticService.light();
      }
    } catch (e) {
      debugPrint('Error picking photo: $e');
    }
  }

  Future<void> _exportStory() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    HapticService.medium();

    try {
      final boundary =
          _storyCardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('RenderRepaintBoundary not ready');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw Exception('Failed to generate PNG byte data');
      }

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/runcyra_story_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      HapticService.success();

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'Runcyra Athletic Story • ${widget.activityTitle}',
        ),
      );
    } catch (e) {
      debugPrint('Export error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Export failed: {error}'.trWith({'error': '$e'}),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.94,
      decoration: const BoxDecoration(
        color: Color(0xFF060913),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '9:16 AI REEL / STORY STUDIO'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                IconButton(
                  tooltip: 'Close'.tr(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // 9:16 Story Frame Preview
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: RepaintBoundary(
                  key: _storyCardKey,
                  child: Container(
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        colors: [
                          _activeColor.withValues(alpha: 0.35),
                          const Color(0xFF0D121F),
                          const Color(0xFF04060A),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      border: Border.all(
                        color: _activeColor.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(
                        children: [
                          // 1. Background Layer: Custom Photo OR Cyber Grid
                          if (_customPhoto != null)
                            Positioned.fill(
                              child: Image.file(
                                _customPhoto!,
                                fit: BoxFit.cover,
                                cacheWidth: 1080,
                                excludeFromSemantics: true,
                              ),
                            )
                          else
                            Positioned.fill(
                              child: ColoredBox(
                                color: const Color(0xFFF2F2F7),
                                child: const SizedBox.expand(),
                              ),
                            ),

                          // 2. High-Contrast Gradient Readability Scrim
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(
                                      alpha: _customPhoto != null ? 0.40 : 0.15,
                                    ),
                                    Colors.transparent,
                                    Colors.black.withValues(
                                      alpha: _customPhoto != null ? 0.85 : 0.65,
                                    ),
                                  ],
                                  stops: const [0.0, 0.4, 1.0],
                                ),
                              ),
                            ),
                          ),

                          // 3. Telemetry Content Overlay
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top Brand Banner
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _activeColor.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _activeColor.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.bolt,
                                            size: 14,
                                            color: _activeColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'RUNCYRA PRO'.tr(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      widget.athleteName.toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),

                                // Hero Title
                                Semantics(
                                  header: true,
                                  headingLevel: 2,
                                  child: Text(
                                    widget.activityTitle,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Big Distance Hero
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      UnitPreferencesService.instance
                                          .distanceInPreferredUnit(
                                            widget.distanceKm,
                                          )
                                          .toStringAsFixed(2),
                                      style: TextStyle(
                                        color: _activeColor,
                                        fontSize: 46,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -1.0,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      UnitPreferencesService.instance.isImperial
                                          ? 'MI'
                                          : 'KM',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Stats Grid
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF101726,
                                    ).withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _StatItem(
                                        label: 'AVG PACE',
                                        value: widget.paceFormatted,
                                        accent: _activeColor,
                                      ),
                                      _StatItem(
                                        label: 'TIME',
                                        value: widget.durationFormatted,
                                        accent: Colors.white,
                                      ),
                                      _StatItem(
                                        label: 'POWER',
                                        value: '${widget.powerWatts} W',
                                        accent: const Color(0xFFFFD122),
                                      ),
                                      _StatItem(
                                        label: 'HR',
                                        value: '${widget.bpm} BPM',
                                        accent: const Color(0xFFFF4466),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Customization Toolstrip: Color Palette & Photo Actions
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Preset Color Chips
                CyraSelectorGroup.radio(
                  child: Row(
                    children: _presetColors.map((color) {
                      final isSelected = _activeColor == color;
                      return CyraFocusableTap(
                        semanticLabel:
                            'Overlay color #${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                        selected: isSelected,
                        excludeSemantics: true,
                        onTap: () {
                          HapticService.selection();
                          setState(() => _activeColor = color);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? Colors.white : Colors.white24,
                              width: isSelected ? 2.5 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.6),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Photo Action Button
                if (_customPhoto == null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: _activeColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: Text(
                      'Foto'.tr(),
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                  )
                else
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: Text(
                      'Odebrat'.tr(),
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () {
                      HapticService.light();
                      setState(() => _customPhoto = null);
                    },
                  ),
              ],
            ),
          ),

          // Export Bottom Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _activeColor,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ).withDualContrastFocus(),
                icon: _isExporting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: Semantics(
                          liveRegion: true,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Loading'.tr(),
                            color: Colors.black,
                          ),
                        ),
                      )
                    : const Icon(Icons.share_rounded, size: 20),
                label: Text(
                  _isExporting
                      ? 'RENDERING ULTRA HD...'.tr()
                      : 'EXPORT TO REELS / STORIES'.tr(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                  ),
                ),
                onPressed: _isExporting ? null : _exportStory,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: accent,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
